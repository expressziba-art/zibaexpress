begin;
-- Private codes stay private unless an admin explicitly publishes them.
alter table public.coupons add column show_in_offers boolean not null default false;
create table public.customer_gifts (
 id uuid primary key default gen_random_uuid(),
 title jsonb not null check(jsonb_typeof(title)='object' and length(trim(coalesce(title->>'en',''))) between 1 and 150),
 description jsonb not null check(jsonb_typeof(description)='object' and length(trim(coalesce(description->>'en',''))) between 1 and 3000),
 image_url text,
 starts_at timestamptz not null default now(),
 ends_at timestamptz not null,
 active boolean not null default false,
 created_at timestamptz not null default now(),
 check(ends_at>starts_at)
);
alter table public.customer_gifts enable row level security;
create policy admin_manage on public.customer_gifts for all to authenticated using(public.is_admin()) with check(public.is_admin());
grant select,insert,update on public.customer_gifts to authenticated;
create trigger admin_audit after insert or update or delete on public.customer_gifts for each row execute function public.audit_admin_change();
-- Whitelisted public fields only; no customer or private campaign information.
create function public.customer_offers() returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object(
 'codes', coalesce((select jsonb_agg(jsonb_build_object('code',code,'percent',percent,'minimum',minimum,'ends_at',ends_at) order by ends_at,code)
   from public.coupons where show_in_offers and active and starts_at<=now() and ends_at>now()),'[]'::jsonb),
 'gifts', coalesce((select jsonb_agg(jsonb_build_object('id',id,'title',title,'description',description,'image_url',image_url,'ends_at',ends_at) order by created_at desc,id)
   from public.customer_gifts where active and starts_at<=now() and ends_at>now()),'[]'::jsonb)
 );
$$;
revoke all on function public.customer_offers() from public;
grant execute on function public.customer_offers() to anon,authenticated;
commit;
