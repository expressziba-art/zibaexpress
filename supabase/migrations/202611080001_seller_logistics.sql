begin;
create table public.seller_pickups (
 order_id uuid not null, seller_id uuid not null, parcels integer not null check(parcels between 1 and 50), weight_kg numeric(8,2) check(weight_kg>0 and weight_kg<=10000),
 pickup_address text not null check(length(trim(pickup_address)) between 5 and 500), seller_note text not null default '' check(length(seller_note)<=500),
 requested_at timestamptz not null default now(), scheduled_at timestamptz, collected_at timestamptz,
 driver_id uuid references public.delivery_drivers(id), admin_note text not null default '' check(length(admin_note)<=500),
 resolution_request text check(resolution_request in ('retry','return')), resolution_note text not null default '' check(length(resolution_note)<=500), resolution_requested_at timestamptz, resolution_decision text,
 primary key(order_id,seller_id),foreign key(order_id,seller_id) references public.seller_order_management(order_id,seller_id)
);
alter table public.seller_pickups enable row level security;
revoke all on public.seller_pickups from public,anon,authenticated;
grant select on public.seller_pickups to authenticated;
create policy pickup_read on public.seller_pickups for select to authenticated using(seller_id=auth.uid() or public.is_admin());
create function public.seller_request_pickup(p_order uuid,p_parcels integer,p_weight numeric,p_address text,p_note text default '') returns void language plpgsql security definer set search_path='' as $$
declare o public.orders; s public.seller_order_management;
begin
 if not exists(select 1 from public.seller_applications where user_id=auth.uid() and status='approved') then raise exception 'Approved seller required'; end if;
 select * into o from public.orders where id=p_order for update;
 select * into s from public.seller_order_management where order_id=p_order and seller_id=auth.uid() for update;
 if not found then raise exception 'Order unavailable'; end if;
 if o.status not in ('confirmed','preparing') or s.preparing_at is null or s.cancellation_decision='requested' then raise exception 'Order must be confirmed, accepted and preparing, without a pending cancellation'; end if;
 if exists(select 1 from public.seller_pickups where order_id=p_order and seller_id=auth.uid()) then raise exception 'Pickup already requested. Contact ZibaExpress for changes.'; end if;
 insert into public.seller_pickups(order_id,seller_id,parcels,weight_kg,pickup_address,seller_note) values(p_order,auth.uid(),p_parcels,p_weight,trim(p_address),trim(p_note));
 perform public.seller_order_action(p_order,'ready');
end $$;
create function public.seller_delivery_resolution(p_order uuid,p_action text,p_note text) returns void language plpgsql security definer set search_path='' as $$
begin
 if not exists(select 1 from public.seller_applications where user_id=auth.uid() and status='approved') then raise exception 'Approved seller required'; end if;
 perform 1 from public.orders where id=p_order and status='failed_delivery' for update;
 if not found then raise exception 'Only failed deliveries can be reviewed'; end if;
 if p_action not in ('retry','return') or length(trim(coalesce(p_note,''))) not between 3 and 500 then raise exception 'Choose an action and add a note'; end if;
 update public.seller_pickups set resolution_request=p_action,resolution_note=trim(p_note),resolution_requested_at=now(),resolution_decision='requested' where order_id=p_order and seller_id=auth.uid() and resolution_decision is distinct from 'requested';
 if not found then raise exception 'Pickup unavailable or request already pending'; end if;
end $$;
create function public.admin_manage_pickup(p_order uuid,p_seller uuid,p_action text,p_driver uuid default null,p_time timestamptz default null,p_note text default '') returns void language plpgsql security definer set search_path='' as $$
declare o public.orders; p public.seller_pickups;
begin
 if not public.is_admin() then raise exception 'Admin required'; end if;
 if length(p_note)>500 then raise exception 'Note too long'; end if;
 select * into o from public.orders where id=p_order for update;
 select * into p from public.seller_pickups where order_id=p_order and seller_id=p_seller for update;
 if not found then raise exception 'Pickup unavailable'; end if;
 if p_action in ('schedule','collect') then
 if o.status not in ('confirmed','preparing') or p.collected_at is not null then raise exception 'Pickup is no longer editable'; end if;
 if exists(select 1 from public.seller_order_management where order_id=p_order and seller_id=p_seller and cancellation_decision='requested') then raise exception 'Resolve cancellation before pickup'; end if;
 if p_action='schedule' then
 if p_time is null or p_time<now()-interval '5 minutes' or not exists(select 1 from public.delivery_drivers where id=p_driver and active) then raise exception 'Choose an active driver and future pickup time'; end if;
 update public.seller_pickups set driver_id=p_driver,scheduled_at=p_time,admin_note=p_note where order_id=p_order and seller_id=p_seller;
 else
 if p.driver_id is null or p.scheduled_at is null then raise exception 'Assign pickup first'; end if;
 update public.seller_pickups set collected_at=now(),admin_note=p_note where order_id=p_order and seller_id=p_seller;
 end if;
 elsif p_action in ('retry','return','decline') then
 if o.status<>'failed_delivery' or p.resolution_decision is distinct from 'requested' then raise exception 'No failed-delivery request pending'; end if;
 if p_action<>'decline' then
 if p_action<>p.resolution_request then raise exception 'Action does not match seller request'; end if;
 if exists(select 1 from public.order_items i join public.product_variants v on v.id=i.variant_id join public.products pr on pr.id=v.product_id where i.order_id=p_order and pr.seller_id is distinct from p_seller) then raise exception 'Mixed-seller order: coordinate all sellers and update the full order from Orders'; end if;
 perform public.set_order_status(p_order,case when p_action='retry' then 'out_for_delivery'::public.order_status else 'returned'::public.order_status end);
 end if;
 update public.seller_pickups set resolution_decision=case when p_action='decline' then 'declined' else 'approved' end,admin_note=p_note where order_id=p_order and seller_id=p_seller;
 else raise exception 'Unknown pickup action'; end if;
 update public.seller_order_management set updated_at=clock_timestamp() where order_id=p_order and seller_id=p_seller;
end $$;
create function public.seller_logistics(p_order uuid) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare result jsonb;
begin
 if not exists(select 1 from public.seller_order_management s join public.seller_applications a on a.user_id=s.seller_id where s.order_id=p_order and s.seller_id=auth.uid() and a.status='approved') then raise exception 'Order unavailable'; end if;
 select jsonb_build_object('status',o.status,'delivery',o.delivery_details,'pickup',(select to_jsonb(p)||jsonb_build_object('driver_name',d.name,'driver_phone',d.phone) from public.seller_pickups p left join public.delivery_drivers d on d.id=p.driver_id where p.order_id=o.id and p.seller_id=auth.uid())) into result from public.orders o where o.id=p_order;
 return result;
end $$;
revoke all on function public.seller_request_pickup(uuid,integer,numeric,text,text),public.seller_delivery_resolution(uuid,text,text),public.admin_manage_pickup(uuid,uuid,text,uuid,timestamptz,text),public.seller_logistics(uuid) from public,anon;
grant execute on function public.seller_request_pickup(uuid,integer,numeric,text,text),public.seller_delivery_resolution(uuid,text,text),public.admin_manage_pickup(uuid,uuid,text,uuid,timestamptz,text),public.seller_logistics(uuid) to authenticated;
-- Failed deliveries are actionable, not cancelled orders.
do $$ declare src text; begin src:=pg_get_functiondef('public.seller_orders(text,text,integer,uuid)'::regprocedure);src:=replace(src,'''returned'',''cancelled'')','''returned'',''cancelled'',''failed_delivery'')');src:=replace(src,'when o.status in (''cancelled'',''failed_delivery'') then ''cancelled''','when o.status=''failed_delivery'' then ''failed_delivery'' when o.status=''cancelled'' then ''cancelled''');execute src;end $$;
commit;
