begin;
create or replace function public.require_buyer_verified_phone() returns trigger
language plpgsql security definer set search_path='' as $$
begin
 if not exists(select 1 from auth.users u where u.id=new.user_id and u.phone_confirmed_at is not null and coalesce(u.phone,'')<>'') then
  raise exception 'Verify your phone number before placing an order.' using errcode='42501';
 end if;
 return new;
end;
$$;
revoke all on function public.require_buyer_verified_phone() from public;
create trigger buyer_verified_phone_before_order before insert on public.orders
for each row execute function public.require_buyer_verified_phone();
commit;
