begin;
create table public.customer_notification_settings(
 event_key text primary key,label text not null,description text not null,
 enabled boolean not null default true,sort_order integer not null,
 updated_at timestamptz not null default now()
);
alter table public.customer_notification_settings enable row level security;
revoke all on public.customer_notification_settings from public,anon,authenticated;
grant select on public.customer_notification_settings to authenticated;
create policy notification_settings_admin_read on public.customer_notification_settings for select to authenticated using(public.is_admin());
insert into public.customer_notification_settings(event_key,label,description,sort_order) values
 ('order_confirmed','Order confirmed','All stores have accepted the order.',10),
 ('order_preparing','Preparing your order','All stores have started preparing their items.',20),
 ('pickup_requested','Ready for pickup','A store has packed its items and requested ZibaExpress collection.',30),
 ('pickup_scheduled','Pickup scheduled','ZibaExpress has assigned a pickup driver and collection time.',40),
 ('pickup_collected','Items collected','The driver has collected a store’s parcels.',50),
 ('order_shipped','Order dispatched','All parcels have been collected and the order has been dispatched.',60),
 ('delivery_estimate','Delivery estimate updated','The estimated delivery date or time window changes.',70),
 ('order_out_for_delivery','Out for delivery','The order is on its way to the customer.',80),
 ('order_delivered','Delivered','Delivery is complete; the 24-hour return period starts.',90),
 ('order_failed_delivery','Delivery unsuccessful','A delivery attempt could not be completed.',100),
 ('order_cancelled','Order cancelled','The order has been cancelled.',110),
 ('order_returned','Order returned','The order has been returned.',120),
 ('order_refunded','Order refunded','The order refund is recorded.',130),
 ('return_approved','Return approved','A return request is approved.',140),
 ('return_rejected','Return declined','A return request is declined.',150),
 ('return_collection_scheduled','Return collection scheduled','Collection of returned items is arranged.',160),
 ('return_received','Return received','Returned items are received.',170),
 ('return_refunded','Return refunded','A return refund is recorded.',180);
create function public.admin_set_notification(p_event text,p_enabled boolean) returns void
language plpgsql security definer set search_path='' as $$
begin
 if not public.is_admin() then raise exception 'Forbidden'; end if;
 if p_enabled is null then raise exception 'Choose enabled or disabled'; end if;
 update public.customer_notification_settings set enabled=p_enabled,updated_at=now() where event_key=p_event;
 if not found then raise exception 'Unknown notification'; end if;
 insert into public.audit_log(actor,operation,entity,record_id) values(auth.uid(),case when p_enabled then 'notification:enable' else 'notification:disable' end,'customer_notification_settings',p_event);
end $$;
revoke all on function public.admin_set_notification(text,boolean) from public,anon;
grant execute on function public.admin_set_notification(text,boolean) to authenticated;
alter table public.notifications add column event_key text;
create function public.filter_customer_notification() returns trigger
language plpgsql security definer set search_path='' as $$
declare k text;
begin
 k:=coalesce(new.event_key,case when new.return_status is not null then 'return_'||new.return_status::text when new.order_status is not null then 'order_'||new.order_status::text end);
 new.event_key:=k;
 if exists(select 1 from public.customer_notification_settings where event_key=k and not enabled) then return null; end if;
 return new;
end $$;
revoke all on function public.filter_customer_notification() from public,anon,authenticated;
create trigger customer_notification_policy before insert on public.notifications for each row execute function public.filter_customer_notification();

create function public.notify_logistics_event(p_order uuid,p_key text,p_en text,p_ar text,p_ckb text) returns void
language plpgsql security definer set search_path='' as $$
begin
 insert into public.notifications(user_id,order_id,order_number,event_key,title)
 select o.user_id,o.id,o.number,p_key,jsonb_build_object('en',p_en,'ar',p_ar,'ckb',p_ckb)
 from public.orders o join public.profiles p on p.id=o.user_id where o.id=p_order and p.order_updates=true;
end $$;
revoke all on function public.notify_logistics_event(uuid,text,text,text,text) from public,anon,authenticated;

create function public.notify_pickup_event() returns trigger
language plpgsql security definer set search_path='' as $$
declare shop text;
begin
 select store_name into shop from public.seller_applications where user_id=new.seller_id;
 if tg_op='INSERT' then
 perform public.notify_logistics_event(new.order_id,'pickup_requested',shop||': Packed and ready for ZibaExpress pickup.',shop||': تم التجهيز وبانتظار استلام ZibaExpress.',shop||': پاکەتکراوە و چاوەڕوانی وەرگرتنی ZibaExpress ـە.');
 elsif new.collected_at is distinct from old.collected_at and new.collected_at is not null then
 perform public.notify_logistics_event(new.order_id,'pickup_collected',shop||': Your items have been collected by ZibaExpress.',shop||': استلمت ZibaExpress منتجاتك.',shop||': ZibaExpress کاڵاکانی وەرگرت.');
 elsif new.scheduled_at is not null and (new.scheduled_at is distinct from old.scheduled_at or new.driver_id is distinct from old.driver_id) then
 perform public.notify_logistics_event(new.order_id,'pickup_scheduled',shop||': Pickup scheduled for '||to_char(new.scheduled_at at time zone 'Asia/Baghdad','YYYY-MM-DD HH24:MI')||' (Iraq time).',shop||': موعد الاستلام '||to_char(new.scheduled_at at time zone 'Asia/Baghdad','YYYY-MM-DD HH24:MI')||' بتوقيت العراق.',shop||': کاتی وەرگرتن '||to_char(new.scheduled_at at time zone 'Asia/Baghdad','YYYY-MM-DD HH24:MI')||' بە کاتی عێراق.');
 end if;
 return new;
end $$;
revoke all on function public.notify_pickup_event() from public,anon,authenticated;
create trigger pickup_customer_update after insert or update on public.seller_pickups for each row execute function public.notify_pickup_event();

create function public.notify_delivery_estimate() returns trigger
language plpgsql security definer set search_path='' as $$
declare estimate text;
begin
 if (new.delivery_details->>'estimated_date') is distinct from (old.delivery_details->>'estimated_date') or (new.delivery_details->>'estimated_window') is distinct from (old.delivery_details->>'estimated_window') then
 estimate:=concat_ws(' · ',nullif(new.delivery_details->>'estimated_date',''),nullif(new.delivery_details->>'estimated_window',''));
 if estimate<>'' then perform public.notify_logistics_event(new.id,'delivery_estimate','Estimated delivery: '||estimate||' (Iraq time).','التوصيل المتوقع: '||estimate||' بتوقيت العراق.','کاتی پێشبینیکراوی گەیاندن: '||estimate||' بە کاتی عێراق.'); end if;
 end if;
 return new;
end $$;
revoke all on function public.notify_delivery_estimate() from public,anon,authenticated;
create trigger delivery_estimate_customer_update after update of delivery_details on public.orders for each row execute function public.notify_delivery_estimate();

-- Synchronize the whole order only when every seller reaches the stage.
-- Orders containing platform-owned items remain under admin coordination.
create function public.sync_seller_order_stage() returns trigger
language plpgsql security definer set search_path='' as $$
declare current_status public.order_status; next_status public.order_status;
begin
 if new.accepted_at is not distinct from old.accepted_at and new.preparing_at is not distinct from old.preparing_at then return new; end if;
 select status into current_status from public.orders where id=new.order_id for update;
 if current_status not in ('placed','confirmed') then return new; end if;
 if exists(select 1 from public.order_items i join public.product_variants v on v.id=i.variant_id join public.products p on p.id=v.product_id where i.order_id=new.order_id and (p.seller_id is null or not exists(select 1 from public.seller_order_management s where s.order_id=i.order_id and s.seller_id=p.seller_id))) then return new; end if;
 if current_status='placed' and not exists(select 1 from public.seller_order_management where order_id=new.order_id and accepted_at is null) then next_status:='confirmed';
 elsif current_status='confirmed' and not exists(select 1 from public.seller_order_management where order_id=new.order_id and preparing_at is null) then next_status:='preparing'; end if;
 if next_status is not null then
 update public.orders set status=next_status where id=new.order_id;
 insert into public.order_status_history(order_id,status,actor) values(new.order_id,next_status,auth.uid());
 end if;
 return new;
end $$;
revoke all on function public.sync_seller_order_stage() from public,anon,authenticated;
create trigger seller_stage_sync after update on public.seller_order_management for each row execute function public.sync_seller_order_stage();

create or replace function public.seller_order_action(p_order uuid,p_action text,p_reason text default '') returns void language plpgsql security definer set search_path='' as $$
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
 if s.accepted_at is null then raise exception 'Accept the order before preparing'; end if;
 update public.seller_order_management set preparing_at=coalesce(preparing_at,now()),updated_at=clock_timestamp() where order_id=p_order and seller_id=auth.uid();
 elsif p_action='ready' then
 if s.preparing_at is null then raise exception 'Start preparing before marking ready'; end if;
 update public.seller_order_management set ready_at=coalesce(ready_at,now()),updated_at=clock_timestamp() where order_id=p_order and seller_id=auth.uid();
 insert into public.seller_order_preparations(order_id,seller_id) values(p_order,auth.uid()) on conflict do nothing;
 else raise exception 'Unknown action'; end if;
 end if;
end $$;

create or replace function public.seller_request_pickup(p_order uuid,p_parcels integer,p_weight numeric,p_address text,p_note text default '') returns void language plpgsql security definer set search_path='' as $$
declare o public.orders; s public.seller_order_management;
begin
 if not exists(select 1 from public.seller_applications where user_id=auth.uid() and status='approved') then raise exception 'Approved seller required'; end if;
 select * into o from public.orders where id=p_order for update;
 select * into s from public.seller_order_management where order_id=p_order and seller_id=auth.uid() for update;
 if not found then raise exception 'Order unavailable'; end if;
 if o.status not in ('placed','confirmed','preparing') or s.preparing_at is null or s.cancellation_decision='requested' then raise exception 'Accept and prepare the order before requesting pickup; resolve any cancellation first'; end if;
 if exists(select 1 from public.seller_pickups where order_id=p_order and seller_id=auth.uid()) then raise exception 'Pickup already requested. Contact ZibaExpress for changes.'; end if;
 insert into public.seller_pickups(order_id,seller_id,parcels,weight_kg,pickup_address,seller_note) values(p_order,auth.uid(),p_parcels,p_weight,trim(p_address),trim(p_note));
 perform public.seller_order_action(p_order,'ready');
end $$;

create or replace function public.admin_manage_pickup(p_order uuid,p_seller uuid,p_action text,p_driver uuid default null,p_time timestamptz default null,p_note text default '') returns void language plpgsql security definer set search_path='' as $$
declare o public.orders; p public.seller_pickups;
begin
 if not public.is_admin() then raise exception 'Admin required'; end if;
 if length(p_note)>500 then raise exception 'Note too long'; end if;
 select * into o from public.orders where id=p_order for update;
 select * into p from public.seller_pickups where order_id=p_order and seller_id=p_seller for update;
 if not found then raise exception 'Pickup unavailable'; end if;
 if p_action in ('schedule','collect') then
 if o.status not in ('placed','confirmed','preparing') or p.collected_at is not null then raise exception 'Pickup is no longer editable'; end if;
 if exists(select 1 from public.seller_order_management where order_id=p_order and seller_id=p_seller and cancellation_decision='requested') then raise exception 'Resolve cancellation before pickup'; end if;
 if p_action='schedule' then
 if p_time is null or p_time<now()-interval '5 minutes' or not exists(select 1 from public.delivery_drivers where id=p_driver and active) then raise exception 'Choose an active driver and future pickup time'; end if;
 update public.seller_pickups set driver_id=p_driver,scheduled_at=p_time,admin_note=p_note where order_id=p_order and seller_id=p_seller;
 else
 if p.driver_id is null or p.scheduled_at is null then raise exception 'Assign pickup first'; end if;
 update public.seller_pickups set collected_at=now(),admin_note=p_note where order_id=p_order and seller_id=p_seller;
 if o.status in ('confirmed','preparing') and not exists(select 1 from public.seller_order_management s left join public.seller_pickups pk on pk.order_id=s.order_id and pk.seller_id=s.seller_id where s.order_id=p_order and pk.collected_at is null) and not exists(select 1 from public.order_items i join public.product_variants v on v.id=i.variant_id join public.products pr on pr.id=v.product_id where i.order_id=p_order and (pr.seller_id is null or not exists(select 1 from public.seller_pickups pk where pk.order_id=p_order and pk.seller_id=pr.seller_id and pk.collected_at is not null))) then
 if o.status='confirmed' then perform public.set_order_status(p_order,'preparing'); end if;
 perform public.set_order_status(p_order,'shipped');
 end if;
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

drop function public.set_delivery_details(uuid,uuid,text,text,date,text);
create or replace function public.set_delivery_details(p_order uuid,p_driver uuid default null,p_courier text default '',p_tracking text default '',p_eta date default null,p_note text default '',p_window text default '') returns void
language plpgsql security definer set search_path='' as $$
declare o public.orders; d public.delivery_drivers; details jsonb;
begin
 if not public.is_admin() then raise exception 'Forbidden'; end if;
 if length(coalesce(p_window,''))>80 then raise exception 'Delivery time window too long'; end if;
 if length(coalesce(p_courier,''))>100 or length(coalesce(p_tracking,''))>100 or length(coalesce(p_note,''))>1000 then raise exception 'Delivery details too long'; end if;
 select * into o from public.orders where id=p_order for update;
 if not found then raise exception 'Order not found'; end if;
 if o.status in ('cancelled','returned','refunded','delivered') then raise exception 'Delivery details are locked for completed orders'; end if;
 if p_eta is not null and (p_eta<current_date or p_eta>current_date+365) then raise exception 'Estimated delivery must be within the next year'; end if;
 if p_driver is not null then
  select * into d from public.delivery_drivers where id=p_driver for share;
  if not found or (not d.active and o.delivery_driver_id is distinct from p_driver) then raise exception 'Choose an active driver'; end if;
 end if;
 details:=jsonb_build_object('driver_name',coalesce(d.name,''),'driver_phone',coalesce(d.phone,''),'courier',trim(coalesce(p_courier,'')),'tracking_number',trim(coalesce(p_tracking,'')),'estimated_date',p_eta,'estimated_window',trim(coalesce(p_window,'')),'customer_note',trim(coalesce(p_note,'')));
 if o.delivery_driver_id is not distinct from p_driver and o.delivery_details=details then return; end if;
 update public.orders set delivery_driver_id=p_driver,delivery_details=details where id=p_order;
 insert into public.audit_log(actor,operation,entity,record_id) values(auth.uid(),'delivery:update','orders',p_order::text);
end $$;
revoke all on function public.set_delivery_details(uuid,uuid,text,text,date,text,text) from public,anon;
grant execute on function public.set_delivery_details(uuid,uuid,text,text,date,text,text) to authenticated;

commit;
