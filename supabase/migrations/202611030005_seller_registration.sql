begin;
create table public.seller_applications (
  user_id uuid primary key default auth.uid() references auth.users(id) on delete cascade,
  store_name text not null check (char_length(btrim(store_name)) between 2 and 80),
  contact_name text not null check (char_length(btrim(contact_name)) between 2 and 80),
  phone text not null check (phone ~ '^[+0-9 ()-]{7,24}$' and length(regexp_replace(phone, '[^0-9]', '', 'g')) between 7 and 15),
  city text not null check (char_length(btrim(city)) between 2 and 80),
  status text not null default 'pending' check (status in ('pending','approved','rejected','suspended')),
  created_at timestamptz not null default now()
);
alter table public.seller_applications enable row level security;
revoke all on public.seller_applications from public, anon, authenticated;
grant select on public.seller_applications to authenticated;
grant insert (store_name, contact_name, phone, city) on public.seller_applications to authenticated;
grant update (status) on public.seller_applications to authenticated;
create policy seller_application_read on public.seller_applications for select to authenticated
  using (user_id = auth.uid() or public.is_admin());
create policy seller_application_submit on public.seller_applications for insert to authenticated
  with check (user_id = auth.uid() and status = 'pending');
create policy seller_application_review on public.seller_applications for update to authenticated
  using (public.is_admin()) with check (public.is_admin());
commit;
