-- Persistent customer inbox, generated atomically from real status changes.
begin;
alter table public.notifications add column if not exists order_id uuid references public.orders(id);
alter table public.notifications add column if not exists order_status public.order_status;
alter table public.notifications add column if not exists order_number bigint;
create index if not exists notifications_customer_date on public.notifications(user_id,created_at desc);
create or replace function public.notify_order_status() returns trigger
language plpgsql security definer set search_path='' as $$
begin
 if new.status is distinct from old.status and exists(
   select 1 from public.profiles where id=new.user_id and order_updates=true
 ) then
   insert into public.notifications(user_id,order_id,order_status,order_number,title)
   values(new.user_id,new.id,new.status,new.number,jsonb_build_object('en',format('Order #ZE-%s updated',new.number)));
 end if;
 return new;
end; $$;
revoke all on function public.notify_order_status() from public;
drop trigger if exists order_status_notification on public.orders;
create trigger order_status_notification after update of status on public.orders
for each row execute function public.notify_order_status();
create or replace function public.read_customer_notification(p_id uuid default null) returns void
language plpgsql security definer set search_path='' as $$
begin
 if auth.uid() is null then raise exception 'Sign in required'; end if;
 update public.notifications set read_at=coalesce(read_at,now())
 where user_id=auth.uid() and (p_id is null or id=p_id);
end; $$;
revoke all on function public.read_customer_notification(uuid) from public;
grant execute on function public.read_customer_notification(uuid) to authenticated;
commit;
