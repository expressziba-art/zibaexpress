begin;
alter table public.seller_pickups add constraint pickup_order_fk foreign key(order_id) references public.orders(id);
alter table public.seller_pickups add constraint pickup_seller_fk foreign key(seller_id) references public.seller_applications(user_id);
create function public.guard_collected_seller_cancel() returns trigger language plpgsql security definer set search_path='' as $$
begin if new.cancellation_decision='requested' and exists(select 1 from public.seller_pickups p where p.order_id=new.order_id and p.seller_id=new.seller_id and p.collected_at is not null) then raise exception 'Already collected. Contact ZibaExpress delivery support.'; end if; return new; end $$;
create trigger guard_collected_seller_cancel before update of cancellation_decision on public.seller_order_management for each row execute function public.guard_collected_seller_cancel();
revoke all on function public.guard_collected_seller_cancel() from public,anon,authenticated;
commit;
