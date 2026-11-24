begin;
create table public.seller_notifications (
 id uuid primary key default gen_random_uuid(),
 seller_id uuid not null references public.seller_applications(user_id),
 kind text not null check(kind in ('order','product','question')),
 target_id uuid not null, title text not null,
 created_at timestamptz not null default now(), read_at timestamptz
);
create index seller_notifications_inbox on public.seller_notifications(seller_id,created_at desc) where read_at is null;
alter table public.seller_notifications enable row level security;
revoke all on public.seller_notifications from public,anon,authenticated;
grant select on public.seller_notifications to authenticated;
create policy seller_notification_read on public.seller_notifications for select to authenticated
 using(seller_id=auth.uid() and exists(select from public.seller_applications where user_id=auth.uid() and status='approved'));
create function public.read_seller_notification(p_id uuid) returns void language sql security definer set search_path='' as $$
 update public.seller_notifications set read_at=coalesce(read_at,now()) where id=p_id and seller_id=auth.uid();
$$;
revoke all on function public.read_seller_notification(uuid) from public,anon;
grant execute on function public.read_seller_notification(uuid) to authenticated;
create function public.seller_notification_event() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if tg_table_name='seller_order_management' then
   if tg_op='INSERT' then
     insert into public.seller_notifications(seller_id,kind,target_id,title) values(new.seller_id,'order',new.order_id,'New order');
   end if;
 elsif tg_table_name='orders' then
   if new.status is distinct from old.status then
     insert into public.seller_notifications(seller_id,kind,target_id,title)
       select s.seller_id,'order',new.id,'Order updated' from public.seller_order_management s where s.order_id=new.id;
   end if;
 elsif tg_table_name='seller_product_submissions' then
   if new.status is distinct from old.status and new.status in ('approved','rejected') then
     insert into public.seller_notifications(seller_id,kind,target_id,title)
       values(new.seller_id,'product',new.id,case when new.status='approved' then 'Product approved' else 'Product needs changes' end);
   end if;
 elsif tg_table_name='buyer_questions' and new.seller_id is not null then
   insert into public.seller_notifications(seller_id,kind,target_id,title) values(new.seller_id,'question',new.id,'New product question');
 end if;
 return new;
end $$;
revoke all on function public.seller_notification_event() from public,anon,authenticated;
create trigger seller_notification_new_order after insert on public.seller_order_management for each row execute function public.seller_notification_event();
create trigger seller_notification_order_status after update of status on public.orders for each row execute function public.seller_notification_event();
create trigger seller_notification_product_review after update of status on public.seller_product_submissions for each row execute function public.seller_notification_event();
create trigger seller_notification_question after insert on public.buyer_questions for each row execute function public.seller_notification_event();
commit;
