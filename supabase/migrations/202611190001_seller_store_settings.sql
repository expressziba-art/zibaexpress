begin;
alter table public.seller_applications
 add column pickup_address text not null default '' check(length(pickup_address)<=500),
 add column opening_hours text not null default '' check(length(opening_hours)<=500),
 add column holiday_mode boolean not null default false,
 add column shop_logo_url text not null default '' check(shop_logo_url='' or (length(shop_logo_url)<=2048 and shop_logo_url like 'https://%'));
alter table public.shop_directory
 add column opening_hours text not null default '',
 add column holiday_mode boolean not null default false,
 add column shop_logo_url text not null default '';
create or replace function public.sync_shop_directory() returns trigger
language plpgsql security definer set search_path='' as $$
begin
 if new.status='approved' then
 insert into public.shop_directory(id,store_name,shop_description,shop_banner_url,opening_hours,holiday_mode,shop_logo_url)
 values(new.user_id,new.store_name,new.shop_description,new.shop_banner_url,new.opening_hours,new.holiday_mode,new.shop_logo_url)
 on conflict(id) do update set store_name=excluded.store_name,shop_description=excluded.shop_description,shop_banner_url=excluded.shop_banner_url,opening_hours=excluded.opening_hours,holiday_mode=excluded.holiday_mode,shop_logo_url=excluded.shop_logo_url;
 else delete from public.shop_directory where id=new.user_id;
 end if; return new;
end $$;
drop trigger sync_shop_directory on public.seller_applications;
create trigger sync_shop_directory after insert or update on public.seller_applications for each row execute function public.sync_shop_directory();
create or replace view public.public_shops with(security_invoker=true,security_barrier=true) as
select id,store_name,shop_description,shop_banner_url,opening_hours,holiday_mode,shop_logo_url from public.shop_directory;
create function public.save_seller_store_settings(p_description text,p_banner_url text,p_logo_url text,p_pickup_address text,p_opening_hours text,p_holiday boolean)
returns void language plpgsql security definer set search_path='' as $$
begin
 if p_holiday is null then raise exception 'Holiday mode required'; end if;
 update public.seller_applications set shop_description=btrim(p_description),shop_banner_url=btrim(p_banner_url),shop_logo_url=btrim(p_logo_url),pickup_address=btrim(p_pickup_address),opening_hours=btrim(p_opening_hours),holiday_mode=p_holiday where user_id=auth.uid() and status='approved';
 if not found then raise exception 'Approved seller required'; end if;
end $$;
revoke all on function public.save_seller_store_settings(text,text,text,text,text,boolean) from public,anon;
grant execute on function public.save_seller_store_settings(text,text,text,text,text,boolean) to authenticated;
-- Lock the store row until checkout commits so holiday updates and purchases serialize.
create function public.guard_store_availability() returns trigger language plpgsql security definer set search_path='' as $$
declare seller uuid; paused boolean; approved text;
begin
 select p.seller_id into seller from public.product_variants v join public.products p on p.id=v.product_id where v.id=new.variant_id;
 if seller is null then return new; end if;
 select holiday_mode,status into paused,approved from public.seller_applications where user_id=seller for share;
 if approved is distinct from 'approved' or paused then raise exception 'This store is temporarily unavailable for new orders'; end if;
 return new;
end $$;
revoke all on function public.guard_store_availability() from public,anon,authenticated;
create trigger store_checkout_availability before insert on public.order_items for each row execute function public.guard_store_availability();
commit;
