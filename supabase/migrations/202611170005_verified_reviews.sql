begin;
alter table public.reviews add column order_item_id uuid references public.order_items,
 add column submitted_at timestamptz not null default now();
create index reviews_public_listing on public.reviews(product_id,submitted_at desc,id) where approved and order_item_id is not null;

create function public.submit_item_review(p_item uuid,p_rating integer,p_body text) returns text
language plpgsql security definer set search_path='' as $$
declare buyer uuid:=auth.uid(); product uuid; inserted uuid;
begin
 if buyer is null then raise exception 'Sign in required'; end if;
 if p_rating is null or p_rating not between 1 and 5 or length(trim(coalesce(p_body,''))) not between 1 and 3000 then raise exception 'Choose stars and enter review text'; end if;
 select v.product_id into product from public.order_items i join public.orders o on o.id=i.order_id
 join public.product_variants v on v.id=i.variant_id left join public.order_packages k on k.id=i.package_id and k.order_id=o.id
 where i.id=p_item and o.user_id=buyer and o.status<>'cancelled' and
 (k.received_at is not null or (not exists(select 1 from public.order_packages other where other.order_id=o.id and other.id is distinct from i.package_id)
 and (o.status='delivered' or exists(select 1 from public.order_status_history h where h.order_id=o.id and h.status='delivered'))));
 if product is null then raise exception 'A delivered purchase is required'; end if;
 insert into public.reviews(user_id,product_id,order_item_id,rating,body) values(buyer,product,p_item,p_rating,trim(p_body))
 on conflict(user_id,product_id) do nothing returning id into inserted;
 if inserted is null then return 'existing'; end if;
 return 'pending';
end $$;
create function public.read_item_reviews(p_product uuid,p_offset integer default 0) returns jsonb
language sql stable security definer set search_path='' as $$
 with eligible as (select r.id,r.rating,r.body,r.submitted_at from public.reviews r
 join public.products p on p.id=r.product_id where p.id=p_product and p.active and r.approved and r.order_item_id is not null),
 page as (select * from eligible order by submitted_at desc,id limit 10 offset greatest(0,p_offset))
 select jsonb_build_object('count',count(*),'average',round(avg(rating),1),'items',
 (select coalesce(jsonb_agg(jsonb_build_object('rating',rating,'body',body) order by submitted_at desc,id),'[]') from page)) from eligible;
$$;
revoke all on function public.submit_item_review(uuid,integer,text), public.read_item_reviews(uuid,integer) from public;
grant execute on function public.submit_item_review(uuid,integer,text) to authenticated;
grant execute on function public.read_item_reviews(uuid,integer) to anon,authenticated;
commit;
