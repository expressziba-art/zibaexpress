alter table public.profiles add column phone text not null default '' check(phone='' or phone ~ '^\+?[0-9]{10,15}$');
alter table public.profiles add column order_updates boolean not null default true;
alter table public.profiles add column offers boolean not null default false;
grant update(phone,order_updates,offers) on public.profiles to authenticated;
insert into public.profiles(id) select id from auth.users on conflict(id) do nothing;
alter table public.addresses add column kind text not null default 'homeAddress' check(kind in ('homeAddress','workAddress','otherAddress'));
alter table public.addresses add column is_default boolean not null default false;
create unique index one_default_address on public.addresses(user_id) where is_default;
-- Upgrade existing address books deterministically, without changing recipients.
update public.addresses a set is_default=true where a.id in(select distinct on(user_id) id from public.addresses order by user_id,id);

create function public.save_customer_address(p_data jsonb,p_id uuid default null) returns uuid
language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); result uuid; zone uuid; begin
 if u is null then raise exception 'Sign in required'; end if;
 if jsonb_typeof(p_data) is distinct from 'object' then raise exception 'Invalid address'; end if;
 if coalesce(length(trim(p_data->>'full_name')),0)<2 or coalesce(p_data->>'phone','') !~ '^\+?[0-9]{10,15}$'
 or coalesce(length(trim(p_data->>'neighborhood')),0)<2 or coalesce(length(trim(p_data->>'street')),0)<3 then raise exception 'Complete delivery details'; end if;
 perform pg_advisory_xact_lock(hashtextextended(u::text||':addresses',0));
 zone:=(p_data->>'zone_id')::uuid;
 if not exists(select 1 from public.delivery_zones where id=zone and active) then raise exception 'Delivery unavailable'; end if;
 if p_id is null then
  insert into public.addresses(user_id,full_name,phone,zone_id,neighborhood,street,instructions,kind,is_default)
  values(u,trim(p_data->>'full_name'),p_data->>'phone',zone,trim(p_data->>'neighborhood'),trim(p_data->>'street'),coalesce(p_data->>'instructions',''),coalesce(p_data->>'kind','homeAddress'),not exists(select 1 from public.addresses where user_id=u and is_default)) returning id into result;
 else
  update public.addresses set full_name=trim(p_data->>'full_name'),phone=p_data->>'phone',zone_id=zone,neighborhood=trim(p_data->>'neighborhood'),street=trim(p_data->>'street'),instructions=coalesce(p_data->>'instructions',instructions),kind=coalesce(p_data->>'kind',kind) where id=p_id and user_id=u returning id into result;
  if not found then raise exception 'Address not found'; end if;
 end if;
 return result;
end $$;
create function public.set_default_address(p_id uuid) returns void
language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); begin
 if u is null then raise exception 'Sign in required'; end if;
 perform pg_advisory_xact_lock(hashtextextended(u::text||':addresses',0));
 if not exists(select 1 from public.addresses where id=p_id and user_id=u) then raise exception 'Address not found'; end if;
 update public.addresses set is_default=false where user_id=u and is_default;
 update public.addresses set is_default=true where id=p_id and user_id=u;
end $$;
create function public.delete_customer_address(p_id uuid) returns void
language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); begin
 if u is null then raise exception 'Sign in required'; end if;
 perform pg_advisory_xact_lock(hashtextextended(u::text||':addresses',0));
 delete from public.addresses where id=p_id and user_id=u;
 if not found then raise exception 'Address not found'; end if;
 if not exists(select 1 from public.addresses where user_id=u and is_default) then
  update public.addresses set is_default=true where id=(select id from public.addresses where user_id=u order by id limit 1);
 end if;
end $$;
revoke all on function public.save_customer_address(jsonb,uuid),public.set_default_address(uuid),public.delete_customer_address(uuid) from public,anon;
grant execute on function public.save_customer_address(jsonb,uuid),public.set_default_address(uuid),public.delete_customer_address(uuid) to authenticated;
