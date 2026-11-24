begin;
alter table public.seller_applications
  add column shop_description text not null default '' check (length(shop_description) <= 1200),
  add column shop_banner_url text not null default '' check (shop_banner_url = '' or (length(shop_banner_url) <= 2048 and shop_banner_url ~ '^https://'));

-- Public projection: never expose application contacts or pickup details.
create view public.public_shops with (security_barrier = true) as
select user_id as id, store_name, shop_description, shop_banner_url
from public.seller_applications where status = 'approved';
revoke all on public.public_shops from public, anon, authenticated;
grant select on public.public_shops to anon, authenticated;

create function public.shop_products(p_shop uuid, p_page int default 0)
returns jsonb language sql stable security definer set search_path = '' as $$
 select coalesce(jsonb_agg(to_jsonb(t) order by t.created_at desc,t.id),'[]'::jsonb)
 from (
   select p.id,p.name,p.description,p.image_url,p.created_at,v.id as variant_id,
          v.price,v.original_price,v.stock,v.attributes
   from public.products p
   join public.public_shops s on s.id=p.seller_id
   join lateral (select pv.* from public.product_variants pv
     where pv.product_id=p.id and pv.active order by pv.price,pv.id limit 1) v on true
   where p.active and p.seller_id=p_shop and exists (
     select 1 from public.seller_product_submissions sub where sub.product_id=p.id
     and sub.seller_id=p_shop and sub.status='approved')
   order by p.created_at desc,p.id limit 21 offset greatest(p_page,0)::bigint*20
 ) t;
$$;
revoke all on function public.shop_products(uuid,int) from public;
grant execute on function public.shop_products(uuid,int) to anon,authenticated;

create function public.save_shop_profile(p_description text,p_banner_url text)
returns void language plpgsql security definer set search_path='' as $$
begin
  update public.seller_applications set shop_description=btrim(p_description),shop_banner_url=btrim(p_banner_url)
  where user_id=auth.uid() and status='approved';
  if not found then raise exception 'Approved shop required'; end if;
end;
$$;
revoke all on function public.save_shop_profile(text,text) from public,anon;
grant execute on function public.save_shop_profile(text,text) to authenticated;
commit;
