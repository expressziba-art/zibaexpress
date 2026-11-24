begin;
-- Keep the backfill and installation of the synchronization trigger atomic.
lock table public.seller_applications in share row exclusive mode;

create table public.shop_directory (
  id uuid primary key references public.seller_applications(user_id) on delete cascade,
  store_name text not null,
  shop_description text not null,
  shop_banner_url text not null
);
alter table public.shop_directory enable row level security;
revoke all on public.shop_directory from public, anon, authenticated;
grant select on public.shop_directory to anon, authenticated;
create policy shop_directory_read on public.shop_directory for select
  to anon, authenticated using (true);

create function public.sync_shop_directory() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.status = 'approved' then
    insert into public.shop_directory(id, store_name, shop_description, shop_banner_url)
    values(new.user_id, new.store_name, new.shop_description, new.shop_banner_url)
    on conflict(id) do update set store_name=excluded.store_name,
      shop_description=excluded.shop_description, shop_banner_url=excluded.shop_banner_url;
  else
    delete from public.shop_directory where id=new.user_id;
  end if;
  return new;
end;
$$;
revoke all on function public.sync_shop_directory() from public, anon, authenticated;
create trigger sync_shop_directory after insert or update of status,store_name,shop_description,shop_banner_url
  on public.seller_applications for each row execute function public.sync_shop_directory();

insert into public.shop_directory(id,store_name,shop_description,shop_banner_url)
select user_id,store_name,shop_description,shop_banner_url
from public.seller_applications where status='approved';

create or replace view public.public_shops with (security_invoker=true, security_barrier=true) as
select id,store_name,shop_description,shop_banner_url from public.shop_directory;
revoke all on public.public_shops from public,anon,authenticated;
grant select on public.public_shops to anon,authenticated;
commit;
