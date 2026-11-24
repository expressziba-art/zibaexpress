begin;
alter table public.products add column brand text not null default '' check(length(brand)<=100);
alter table public.products add column condition text not null default 'unspecified' check(condition in ('unspecified','new','used','refurbished'));
-- Infer only explicit existing condition labels; never label unknown stock as new.
update public.products p set condition='used' where exists(select 1 from public.product_variants v where v.product_id=p.id and lower(coalesce(v.attributes->>'condition','')) in ('used','second hand','second-hand','مستعمل'));
create function public.catalog_v2(p_query text default '',p_category uuid default null,p_min bigint default 0,p_max bigint default 1000000000,p_sort text default 'newest',p_page int default 0,p_available boolean default false,p_condition text default 'anyCondition')
returns jsonb language sql stable security invoker set search_path='' as $$
 select coalesce(jsonb_agg(to_jsonb(t)),'[]'::jsonb) from (
 select p.*,v.id as variant_id,v.price,v.original_price,v.stock,v.attributes from public.products p
 join lateral(select * from public.product_variants pv where pv.product_id=p.id and pv.active and (not p_available or pv.stock>0) and pv.price between greatest(p_min,0) and least(p_max,1000000000) order by pv.price,pv.id limit 1) v on true
 where p.active and (p_category is null or p.category_id=p_category)
 and (p_condition='anyCondition' or p.condition=p_condition)
 and not exists(select 1 from regexp_split_to_table(trim(left(coalesce(p_query,''),100)),'\s+') term where term<>'' and ((select string_agg(value,' ') from jsonb_each_text(p.name))||' '||p.brand||' '||p.keywords) not ilike '%'||term||'%')
 order by case when p_sort='price_asc' then v.price end asc,case when p_sort='price_desc' then v.price end desc,p.created_at desc,p.id
 limit 20 offset least(greatest(p_page,0),500)*20) t;
$$;
revoke all on function public.catalog_v2(text,uuid,bigint,bigint,text,int,boolean,text) from public;
grant execute on function public.catalog_v2(text,uuid,bigint,bigint,text,int,boolean,text) to anon,authenticated;
commit;
