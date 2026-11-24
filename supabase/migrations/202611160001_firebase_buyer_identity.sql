-- Access is restricted to the token-verifying Edge Function.
create or replace function public.firebase_buyer_identity(p_phone text)
returns table(id uuid, email text, eligible boolean)
language sql stable security definer set search_path = '' as $$
  select u.id, u.email::text,
    u.phone_confirmed_at is not null and u.email_confirmed_at is not null
    and u.deleted_at is null and (u.banned_until is null or u.banned_until <= now())
    and not exists(select 1 from public.user_roles r where r.user_id=u.id and r.role='admin')
  from auth.users u
  where u.phone in (p_phone, ltrim(p_phone,'+'))
$$;
revoke all on function public.firebase_buyer_identity(text) from public, anon, authenticated;
grant execute on function public.firebase_buyer_identity(text) to service_role;
