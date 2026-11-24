begin;
create table public.seller_order_management (
 order_id uuid not null references public.orders(id), seller_id uuid not null references public.seller_applications(user_id),
 accepted_at timestamptz, preparing_at timestamptz, ready_at timestamptz,
 cancellation_requested_at timestamptz, cancellation_reason text not null default '', cancellation_decision text,
 admin_note text not null default '', updated_at timestamptz not null default now(), primary key(order_id,seller_id)
);
alter table public.seller_order_management enable row level security;
revoke all on public.seller_order_management from public,anon,authenticated;
grant select on public.seller_order_management to authenticated;
create policy seller_order_management_read on public.seller_order_management for select to authenticated using(seller_id=auth.uid() or public.is_admin());
insert into public.seller_order_management(order_id,seller_id,ready_at)
 select distinct i.order_id,p.seller_id,s.ready_at from public.order_items i join public.product_variants v on v.id=i.variant_id join public.products p on p.id=v.product_id join public.seller_applications a on a.user_id=p.seller_id left join public.seller_order_preparations s on s.order_id=i.order_id and s.seller_id=p.seller_id;
create function public.seller_order_signal() returns trigger language plpgsql security definer set search_path='' as $$
declare oid uuid;
begin
 if tg_table_name='orders' then oid:=new.id; else oid:=new.order_id; end if;
 insert into public.seller_order_management(order_id,seller_id)
 select distinct i.order_id,p.seller_id from public.order_items i join public.product_variants v on v.id=i.variant_id join public.products p on p.id=v.product_id join public.seller_applications a on a.user_id=p.seller_id where i.order_id=oid
 on conflict(order_id,seller_id) do update set updated_at=clock_timestamp();
 return new;
end $$;
revoke all on function public.seller_order_signal() from public,anon,authenticated;
create trigger seller_new_order after insert on public.order_items for each row execute function public.seller_order_signal();
create trigger seller_delivery_update after update of status on public.orders for each row execute function public.seller_order_signal();
do $$ begin if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='seller_order_management') then alter publication supabase_realtime add table public.seller_order_management; end if; end $$;
create function public.seller_order_action(p_order uuid,p_action text,p_reason text default '') returns void language plpgsql security definer set search_path='' as $$
declare o public.orders; s public.seller_order_management;
begin
 if not exists(select 1 from public.seller_applications where user_id=auth.uid() and status='approved') then raise exception 'Approved seller required'; end if;
 select * into o from public.orders where id=p_order for update;
 select * into s from public.seller_order_management where order_id=p_order and seller_id=auth.uid() for update;
 if not found then raise exception 'Order unavailable'; end if;
 if o.status not in ('placed','confirmed','preparing') then raise exception 'This order can no longer be prepared or cancelled by the seller'; end if;
 if p_action='request_cancel' then
 if length(btrim(p_reason)) not between 3 and 500 then raise exception 'Give a cancellation reason (3–500 characters)'; end if;
 update public.seller_order_management set cancellation_requested_at=now(),cancellation_reason=btrim(p_reason),cancellation_decision='requested',admin_note='',updated_at=clock_timestamp() where order_id=p_order and seller_id=auth.uid();
 elsif p_action='withdraw_cancel' then
 update public.seller_order_management set cancellation_decision='withdrawn',updated_at=clock_timestamp() where order_id=p_order and seller_id=auth.uid() and cancellation_decision='requested';
 else
 if s.cancellation_decision='requested' then raise exception 'Withdraw the cancellation request before preparing'; end if;
 if p_action='accept' then
 update public.seller_order_management set accepted_at=coalesce(accepted_at,now()),updated_at=clock_timestamp() where order_id=p_order and seller_id=auth.uid();
 elsif p_action='prepare' then
 if s.accepted_at is null or o.status='placed' then raise exception 'Accept the order and wait for admin confirmation'; end if;
 update public.seller_order_management set preparing_at=coalesce(preparing_at,now()),updated_at=clock_timestamp() where order_id=p_order and seller_id=auth.uid();
 elsif p_action='ready' then
 if s.preparing_at is null or o.status='placed' then raise exception 'Start preparing after admin confirmation'; end if;
 update public.seller_order_management set ready_at=coalesce(ready_at,now()),updated_at=clock_timestamp() where order_id=p_order and seller_id=auth.uid();
 insert into public.seller_order_preparations(order_id,seller_id) values(p_order,auth.uid()) on conflict do nothing;
 else raise exception 'Unknown action'; end if;
 end if;
end $$;
create function public.admin_seller_cancellation(p_order uuid,p_seller uuid,p_approve boolean,p_note text default '') returns void language plpgsql security definer set search_path='' as $$
declare s public.seller_order_management; o public.orders;
begin
 if not public.is_admin() then raise exception 'Admin required'; end if;
 if length(p_note)>500 then raise exception 'Note too long'; end if;
 select * into o from public.orders where id=p_order for update;
 select * into s from public.seller_order_management where order_id=p_order and seller_id=p_seller for update;
 if not found or s.cancellation_decision<>'requested' then raise exception 'No pending request'; end if;
 if p_approve then
 if exists(select 1 from public.order_items i join public.product_variants v on v.id=i.variant_id join public.products p on p.id=v.product_id where i.order_id=p_order and p.seller_id is distinct from p_seller) then raise exception 'This order contains other sellers. Review the full order before cancelling it; partial cancellation is not available.'; end if;
 if o.status not in ('placed','confirmed','preparing') then raise exception 'Order is no longer cancellable'; end if;
 perform public.set_order_status(p_order,'cancelled');
 end if;
 update public.seller_order_management set cancellation_decision=case when p_approve then 'approved' else 'rejected' end,admin_note=p_note,updated_at=clock_timestamp() where order_id=p_order and seller_id=p_seller;
end $$;
create function public.seller_orders(p_filter text default 'all',p_search text default '',p_offset int default 0,p_order uuid default null) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare result jsonb;
begin
 if not exists(select 1 from public.seller_applications where user_id=auth.uid() and status='approved') then raise exception 'Approved seller required'; end if;
 if p_filter not in ('all','new','processing','shipped','delivered','returned','cancelled') or p_offset<0 or length(p_search)>100 then raise exception 'Invalid filter'; end if;
 with base as (
 select o.id,o.number,o.status,o.created_at,o.payment_method,o.delivery_details,
 s.accepted_at,s.preparing_at,s.ready_at,s.cancellation_decision,s.cancellation_reason,s.admin_note,
 case when o.status in ('cancelled','failed_delivery') then 'cancelled' when o.status in ('returned','refunded') then 'returned' when o.status='delivered' then 'delivered' when o.status in ('shipped','out_for_delivery') then 'shipped' when s.accepted_at is null then 'new' else 'processing' end bucket,
 jsonb_agg(jsonb_build_object('name',i.name,'attributes',i.attributes,'quantity',i.quantity,'unit_price',i.unit_price,'sku',v.sku)) items,
 sum(i.unit_price::numeric*i.quantity) subtotal,
 round(sum(i.unit_price::numeric*i.quantity)*case when o.subtotal>0 then o.discount::numeric/o.subtotal else 0 end) discount
 from public.seller_order_management s join public.orders o on o.id=s.order_id join public.order_items i on i.order_id=o.id join public.product_variants v on v.id=i.variant_id join public.products p on p.id=v.product_id
 where s.seller_id=auth.uid() and p.seller_id=auth.uid() and (p_order is null or o.id=p_order)
 group by o.id,s.order_id,s.seller_id
 ), filtered as (select * from base where (p_filter='all' or bucket=p_filter) and (p_search='' or number::text ilike '%'||p_search||'%' or items::text ilike '%'||p_search||'%')),
 page as (select * from filtered order by created_at desc,id limit 50 offset p_offset)
 select jsonb_build_object('total',(select count(*) from filtered),'orders',coalesce((select jsonb_agg(to_jsonb(page)||jsonb_build_object('history',(select coalesce(jsonb_agg(jsonb_build_object('status',h.status,'created_at',h.created_at) order by h.created_at),'[]') from public.order_status_history h where h.order_id=page.id))) from page),'[]')) into result;
 return result;
end $$;
revoke all on function public.seller_order_action(uuid,text,text),public.admin_seller_cancellation(uuid,uuid,boolean,text),public.seller_orders(text,text,int,uuid) from public,anon;
grant execute on function public.seller_order_action(uuid,text,text),public.admin_seller_cancellation(uuid,uuid,boolean,text),public.seller_orders(text,text,int,uuid) to authenticated;
commit;
