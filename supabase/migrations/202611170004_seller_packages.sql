begin;
create table public.order_packages (
 id uuid primary key default gen_random_uuid(), order_id uuid not null references public.orders,
 seller_id uuid references public.seller_applications(user_id), store_name text not null,
 stage text not null default 'placed', received_at timestamptz,
 unique nulls not distinct(order_id,seller_id)
);
alter table public.order_packages enable row level security;
grant select on public.order_packages to authenticated;
create policy package_read on public.order_packages for select to authenticated using
 (seller_id=auth.uid() or public.is_admin() or exists(select 1 from public.orders o where o.id=order_id and o.user_id=auth.uid()));
alter table public.order_items add column package_id uuid references public.order_packages;
create function public.assign_item_package() returns trigger language plpgsql security definer set search_path='' as $$
declare seller uuid; shop text;
begin
 select p.seller_id,a.store_name into seller,shop from public.product_variants v join public.products p on p.id=v.product_id left join public.seller_applications a on a.user_id=p.seller_id where v.id=new.variant_id;
 insert into public.order_packages(order_id,seller_id,store_name) values(new.order_id,seller,coalesce(shop,'ZibaExpress'))
 on conflict(order_id,seller_id) do update set order_id=excluded.order_id returning id into new.package_id;
 return new;
end $$;
create trigger assign_item_package before insert on public.order_items for each row execute function public.assign_item_package();
-- Existing open orders retain their actual preparation and collection progress.
insert into public.order_packages(order_id,seller_id,store_name,stage)
select distinct i.order_id,p.seller_id,coalesce(a.store_name,'ZibaExpress'),
case when o.status in ('shipped','out_for_delivery','failed_delivery') then o.status::text when pk.collected_at is not null then 'shipped' when s.ready_at is not null then 'ready' when s.preparing_at is not null then 'preparing' when s.accepted_at is not null then 'confirmed' else 'placed' end
from public.order_items i join public.orders o on o.id=i.order_id join public.product_variants v on v.id=i.variant_id join public.products p on p.id=v.product_id left join public.seller_applications a on a.user_id=p.seller_id left join public.seller_order_management s on s.order_id=o.id and s.seller_id=p.seller_id left join public.seller_pickups pk on pk.order_id=o.id and pk.seller_id=p.seller_id
where o.status in ('placed','confirmed','preparing','shipped','out_for_delivery','failed_delivery');
update public.order_items i set package_id=k.id from public.product_variants v join public.products p on p.id=v.product_id join public.order_packages k on k.seller_id is not distinct from p.seller_id where k.order_id=i.order_id and v.id=i.variant_id;
create function public.sync_package_progress() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if tg_table_name='seller_pickups' then
 if new.collected_at is not null then update public.order_packages set stage='shipped' where order_id=new.order_id and seller_id=new.seller_id and stage in ('placed','confirmed','preparing','ready'); end if;
 else
 update public.order_packages set stage=case when new.ready_at is not null then 'ready' when new.preparing_at is not null then 'preparing' when new.accepted_at is not null then 'confirmed' else 'placed' end where order_id=new.order_id and seller_id=new.seller_id and stage in ('placed','confirmed','preparing','ready');
 end if; return new;
end $$;
create trigger package_preparation after update on public.seller_order_management for each row execute function public.sync_package_progress();
create trigger package_collection after update of collected_at on public.seller_pickups for each row execute function public.sync_package_progress();
create function public.admin_package_stage(p_package uuid,p_stage text) returns void language plpgsql security definer set search_path='' as $$
declare k public.order_packages; o public.orders;
begin
 if not public.is_admin() then raise exception 'Admin required'; end if;
 select * into o from public.orders where id=(select order_id from public.order_packages where id=p_package) for update;
 select * into strict k from public.order_packages where id=p_package for update;
 if o.status in ('cancelled','returned','refunded','delivered') then raise exception 'Order closed'; end if;
 if (select count(*) from public.order_packages where order_id=o.id)<2 then raise exception 'Use order tracking for a single package'; end if;
 if k.stage=p_stage then return; end if;
 if not ((k.stage in ('shipped','failed_delivery') and p_stage='out_for_delivery') or (k.stage='failed_delivery' and p_stage='returned') or (k.stage='out_for_delivery' and p_stage in ('delivered','failed_delivery')) or (k.seller_id is null and k.stage='placed' and p_stage='shipped')) then raise exception 'Invalid package transition'; end if;
 update public.order_packages set stage=p_stage,received_at=case when p_stage='delivered' then clock_timestamp() else received_at end where id=k.id;
 if p_stage='returned' then
 update public.product_variants v set stock=v.stock+q.n from (select variant_id,sum(quantity)::integer n from public.order_items where package_id=k.id group by variant_id) q where v.id=q.variant_id;
 end if;
 if not exists(select 1 from public.order_packages where order_id=o.id and stage<>'returned') then
 update public.orders set status='returned' where id=o.id;
 insert into public.order_status_history(order_id,status,actor) values(o.id,'returned',auth.uid()); return;
 end if;
 if not exists(select 1 from public.order_packages where order_id=o.id and stage not in ('returned','delivered','out_for_delivery','failed_delivery','shipped')) then
 if o.status='placed' then perform public.set_order_status(o.id,'confirmed'); o.status:='confirmed'; end if;
 if o.status='confirmed' then perform public.set_order_status(o.id,'preparing'); o.status:='preparing'; end if;
 if o.status='preparing' then perform public.set_order_status(o.id,'shipped'); o.status:='shipped'; end if;
 if o.status in ('shipped','failed_delivery') and not exists(select 1 from public.order_packages where order_id=o.id and stage='shipped') then perform public.set_order_status(o.id,'out_for_delivery'); o.status:='out_for_delivery'; end if;
 if o.status='out_for_delivery' and not exists(select 1 from public.order_packages where order_id=o.id and received_at is null and stage<>'returned') then perform public.set_order_status(o.id,'delivered'); end if;
 end if;
end $$;
alter table public.return_requests drop constraint return_requests_order_id_key, add column package_id uuid references public.order_packages;
create unique index return_per_package on public.return_requests(package_id) where package_id is not null;
create unique index return_per_legacy_order on public.return_requests(order_id) where package_id is null;
create function public.guard_package_return() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if new.package_id is null and (select count(*) from public.order_packages where order_id=new.order_id)>1 then raise exception 'Select the delivered package'; end if;
 return new;
end $$;
create trigger guard_package_return before insert on public.return_requests for each row execute function public.guard_package_return();
create function public.request_package_return(p_package uuid,p_reason text default '') returns jsonb language plpgsql security definer set search_path='' as $$
declare k public.order_packages; r public.return_requests;
begin
 select k1.* into strict k from public.order_packages k1 join public.orders o on o.id=k1.order_id where k1.id=p_package and o.user_id=auth.uid() and o.status<>'cancelled' for update of o,k1;
 if (select count(*) from public.order_packages where order_id=k.order_id)<2 then raise exception 'Use order return for a single package'; end if;
 select * into r from public.return_requests where package_id=k.id;
 if not found then
 if k.received_at is null or clock_timestamp()>=k.received_at+interval '24 hours' then raise exception 'Return window expired'; end if;
 insert into public.return_requests(order_id,package_id,user_id,reason) values(k.order_id,k.id,auth.uid(),trim(coalesce(p_reason,''))) returning * into r;
 end if; return to_jsonb(r)-'staff_note';
end $$;
revoke all on function public.admin_package_stage(uuid,text), public.request_package_return(uuid,text) from public,anon;
grant execute on function public.admin_package_stage(uuid,text), public.request_package_return(uuid,text) to authenticated;
create or replace function public.manage_return(p_id uuid,p_status text,p_note text default '') returns void
language plpgsql security definer set search_path='' as $$
declare r public.return_requests; o public.orders; oid uuid;
begin
 if not public.is_admin() then raise exception 'Forbidden'; end if;
 if length(coalesce(p_note,''))>2000 then raise exception 'Note too long'; end if;
 select order_id into oid from public.return_requests where id=p_id;
 if not found then raise exception 'Return request not found'; end if;
 -- Same lock order as customer request/cancellation and admin fulfillment.
 select * into o from public.orders where id=oid for update;
 select * into r from public.return_requests where id=p_id for update;
 if p_status<>r.status and not (
  (r.status='requested' and p_status in ('approved','rejected')) or
  (r.status='approved' and p_status in ('collection_scheduled','received')) or
  (r.status='collection_scheduled' and p_status='received') or
  (r.status='received' and p_status='refunded')
 ) then raise exception 'Invalid return transition. Refresh the request.'; end if;
 if p_status='rejected' and length(trim(coalesce(p_note,'')))=0 then raise exception 'Explain the decision to the customer'; end if;
 if p_status='collection_scheduled' and length(trim(coalesce(p_note,'')))=0 then raise exception 'Enter collection arrangements'; end if;
 if p_status<>r.status and p_status='received' then
  if r.package_id is not null then update public.product_variants v set stock=v.stock+q.n from (select variant_id,sum(quantity)::integer n from public.order_items where package_id=r.package_id group by variant_id) q where v.id=q.variant_id; elsif o.status='delivered' then perform public.set_order_status(o.id,'returned');
  elsif o.status<>'returned' then raise exception 'Order is not ready to receive a return'; end if;
 end if;
 if p_status<>r.status and p_status='refunded' then
  if r.package_id is not null then null; elsif o.status='returned' then perform public.set_order_status(o.id,'refunded');
  elsif o.status<>'refunded' then raise exception 'Receive the product before recording a refund'; end if;
 end if;
 if p_status=r.status and coalesce(p_note,'')=r.customer_note then return; end if;
 update public.return_requests set status=p_status,customer_note=trim(coalesce(p_note,'')),updated_at=now() where id=r.id;
 insert into public.audit_log(actor,operation,entity,record_id) values(auth.uid(),'return:'||p_status,'return_requests',r.id::text);
end $$;

create or replace function public.wallet_reverse_order() returns trigger language plpgsql security definer set search_path='' as $$
declare oid uuid; e record; scoped uuid; package uuid;
begin
 if tg_table_name='orders' then
  if new.status::text not in ('returned','refunded') then return new; end if; oid:=new.id;
 else
  if new.status<>'refunded' then return new; end if; oid:=new.order_id; package:=new.package_id; select seller_id into scoped from public.order_packages where id=package;
 end if;
 for e in select * from public.seller_wallet_ledger where order_id=oid and kind='settlement' and (package is null or seller_id=scoped) order by seller_id loop
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(e.seller_id::text,194));
  insert into public.seller_wallet_ledger(seller_id,order_id,kind,gross,discount,commission,shipping,actor) values(e.seller_id,oid,'reversal',-e.gross,-e.discount,-e.commission,-e.shipping,auth.uid()) on conflict do nothing;
  if public.wallet_available(e.seller_id)<0 then
   update public.seller_withdrawals set status='cancelled',note='Cancelled after a returned/refunded order changed the available balance',resolved_at=now(),actor=auth.uid() where seller_id=e.seller_id and status='requested';
  end if;
 end loop;
 return new;
end $$;

create function public.guard_split_order_stage() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if new.status=old.status or (select count(*) from public.order_packages where order_id=new.id)<2 then return new; end if;
 if (new.status='cancelled' and exists(select 1 from public.order_packages where order_id=new.id and stage in ('shipped','failed_delivery','out_for_delivery','delivered')))
 or (new.status='shipped' and exists(select 1 from public.order_packages where order_id=new.id and stage in ('placed','confirmed','preparing','ready')))
 or (new.status='out_for_delivery' and exists(select 1 from public.order_packages where order_id=new.id and stage not in ('out_for_delivery','returned','delivered','failed_delivery')))
 or (new.status='delivered' and exists(select 1 from public.order_packages where order_id=new.id and received_at is null and stage<>'returned'))
 or (new.status='returned' and exists(select 1 from public.order_packages where order_id=new.id and stage<>'returned')) or new.status in ('refunded','failed_delivery') then raise exception 'Manage each seller package in Order details'; end if;
 return new;
end $$;
create trigger split_order_stage before update of status on public.orders for each row execute function public.guard_split_order_stage();
create or replace function public.admin_settle_seller(p_order uuid,p_seller uuid) returns void language plpgsql security definer set search_path='' as $$
declare o public.orders; delivered timestamptz; a record;
begin
 if not public.is_admin() then raise exception 'Admin required'; end if;
 select * into o from public.orders where id=p_order for update;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_seller::text,194));
 if exists(select 1 from public.order_packages where order_id=p_order and seller_id=p_seller and stage='returned') then raise exception 'Returned package cannot be settled'; end if;
 if o.status is distinct from 'delivered' then raise exception 'Delivered order required'; end if;
 select min(created_at) into delivered from public.order_status_history where order_id=p_order and status='delivered';
 if delivered is null or now()<delivered+interval '24 hours' then raise exception 'The 24-hour return window has not ended'; end if;
 if exists(select 1 from public.return_requests where order_id=p_order and status<>'rejected' and (package_id is null or package_id in(select id from public.order_packages where order_id=p_order and seller_id=p_seller))) then raise exception 'Resolve the return before settlement'; end if;
 if not exists(select 1 from public.seller_cod_receipts where order_id=p_order and amount=o.total) then raise exception 'Reconcile the collected COD payment first'; end if;
 select * into a from public.wallet_order_amounts(p_order) where seller_id=p_seller;
 if not found then raise exception 'Seller has no items in this order'; end if;
 insert into public.seller_wallet_ledger(seller_id,order_id,kind,gross,discount,commission,shipping,actor) values(p_seller,p_order,'settlement',a.gross,a.discount,a.commission,a.shipping,auth.uid());
 insert into public.audit_log(actor,operation,entity,record_id) values(auth.uid(),'wallet:settled','orders',p_order::text);
end $$;
-- Seller filters and receipts use the seller's own package once it leaves the store.
do $$
declare src text:=pg_get_functiondef('public.seller_orders(text,text,integer,uuid)'::regprocedure);
begin
 src:=replace(src,'select o.id,o.number,o.status,o.created_at','select o.id,o.number,coalesce(k.stage,o.status::text) status,o.created_at');
 src:=replace(src,'case when o.status=''failed_delivery'' then','case when k.stage=''failed_delivery'' then ''failed_delivery'' when k.stage=''delivered'' then ''delivered'' when k.stage in (''shipped'',''out_for_delivery'') then ''shipped'' when o.status=''failed_delivery'' then');
 src:=replace(src,'join public.orders o on o.id=s.order_id join public.order_items','join public.orders o on o.id=s.order_id left join public.order_packages k on k.order_id=o.id and k.seller_id=s.seller_id and k.stage in (''shipped'',''out_for_delivery'',''failed_delivery'',''delivered'') and (select count(*) from public.order_packages k2 where k2.order_id=o.id)>1 join public.order_items');
 src:=replace(src,'group by o.id,s.order_id,s.seller_id','group by o.id,s.order_id,s.seller_id,k.stage');
 execute src;
end $$;
alter function public.admin_manage_pickup(uuid,uuid,text,uuid,timestamptz,text) rename to legacy_manage_pickup;
revoke all on function public.legacy_manage_pickup(uuid,uuid,text,uuid,timestamptz,text) from public,anon,authenticated;
create function public.admin_manage_pickup(p_order uuid,p_seller uuid,p_action text,p_driver uuid default null,p_time timestamptz default null,p_note text default '') returns void language plpgsql security definer set search_path='' as $$
declare k public.order_packages; pickup public.seller_pickups;
begin
 if not public.is_admin() then raise exception 'Admin required'; end if;
 if p_action not in ('retry','return','decline') or (select count(*) from public.order_packages where order_id=p_order)<2 then
 perform public.legacy_manage_pickup(p_order,p_seller,p_action,p_driver,p_time,p_note); return;
 end if;
 perform 1 from public.orders where id=p_order for update;
 select * into strict k from public.order_packages where order_id=p_order and seller_id=p_seller for update;
 select * into strict pickup from public.seller_pickups where order_id=p_order and seller_id=p_seller for update;
 if k.stage<>'failed_delivery' or pickup.resolution_decision is distinct from 'requested' then raise exception 'No failed package request pending'; end if;
 if p_action<>'decline' then
 if p_action<>pickup.resolution_request then raise exception 'Action does not match request'; end if;
 perform public.admin_package_stage(k.id,case when p_action='retry' then 'out_for_delivery' else 'returned' end);
 end if;
 update public.seller_pickups set resolution_decision=case when p_action='decline' then 'declined' else 'approved' end,admin_note=p_note where order_id=p_order and seller_id=p_seller;
end $$;
revoke all on function public.admin_manage_pickup(uuid,uuid,text,uuid,timestamptz,text) from public,anon;
grant execute on function public.admin_manage_pickup(uuid,uuid,text,uuid,timestamptz,text) to authenticated;
do $$
declare src text;
begin
 src:=pg_get_functiondef('public.seller_delivery_resolution(uuid,text,text)'::regprocedure);
 src:=replace(src,'and status=''failed_delivery'' for update','and (status=''failed_delivery'' or exists(select 1 from public.order_packages where order_id=p_order and seller_id=auth.uid() and stage=''failed_delivery'')) for update');
 execute src;
 src:=pg_get_functiondef('public.seller_logistics(uuid)'::regprocedure);
 src:=replace(src,'''status'',o.status','''status'',coalesce((select k.stage from public.order_packages k where k.order_id=o.id and k.seller_id=auth.uid() and (select count(*) from public.order_packages where order_id=o.id)>1),o.status::text)');
 execute src;
end $$;
commit;