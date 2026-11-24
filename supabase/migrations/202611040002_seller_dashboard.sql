begin;
create table if not exists public.seller_order_preparations (
 order_id uuid not null references public.orders(id),
 seller_id uuid not null references public.seller_applications(user_id),
 ready_at timestamptz not null default now(), primary key(order_id,seller_id)
);
alter table public.seller_order_preparations enable row level security;
revoke all on public.seller_order_preparations from public,anon,authenticated;
grant select on public.seller_order_preparations to authenticated;
create policy preparation_read on public.seller_order_preparations for select to authenticated using(seller_id=auth.uid() or public.is_admin());
create or replace function public.seller_mark_ready(p_order uuid) returns void language plpgsql security definer set search_path='' as $$
begin
 if not exists(select 1 from public.seller_applications where user_id=auth.uid() and status='approved') then raise exception 'Approved seller required'; end if;
 perform 1 from public.orders where id=p_order and status in ('confirmed','preparing') for update;
 if not found then raise exception 'Order must be confirmed and awaiting pickup'; end if;
 if not exists(select 1 from public.order_items i join public.product_variants v on v.id=i.variant_id join public.products p on p.id=v.product_id where i.order_id=p_order and p.seller_id=auth.uid()) then raise exception 'Order unavailable'; end if;
 insert into public.seller_order_preparations(order_id,seller_id) values(p_order,auth.uid()) on conflict do nothing;
end $$;
revoke all on function public.seller_mark_ready(uuid) from public,anon;
grant execute on function public.seller_mark_ready(uuid) to authenticated;
create or replace function public.seller_business_dashboard() returns jsonb language plpgsql stable security definer set search_path='' as $$
declare result jsonb;
begin
 if not exists(select 1 from public.seller_applications where user_id=auth.uid() and status='approved') then raise exception 'Approved seller required'; end if;
 with items as (
  select o.id,o.number,o.status,o.created_at,i.name,i.quantity,p.id product_id,
   (i.unit_price::numeric*i.quantity)*(1-case when o.subtotal>0 then o.discount::numeric/o.subtotal else 0 end) amount,
   (select max(h.created_at) from public.order_status_history h where h.order_id=o.id and h.status='delivered') delivered_at
  from public.order_items i join public.product_variants v on v.id=i.variant_id join public.products p on p.id=v.product_id join public.orders o on o.id=i.order_id where p.seller_id=auth.uid()
 ), monthly as (
  select m,coalesce(sum(i.amount),0) total from generate_series(date_trunc('month',now() at time zone 'Asia/Baghdad')-interval '5 months',date_trunc('month',now() at time zone 'Asia/Baghdad'),interval '1 month') m
  left join items i on i.status='delivered' and date_trunc('month',i.delivered_at at time zone 'Asia/Baghdad')=m group by m
 ), best as (
  select product_id,name,sum(quantity) quantity,sum(amount) amount from items where status='delivered' group by product_id,name order by sum(quantity) desc limit 5
 ), pending as (
  select i.id,i.number,i.status,min(i.created_at) created_at,sum(i.amount) amount,
   jsonb_agg(jsonb_build_object('name',i.name,'quantity',i.quantity)) items,
   exists(select 1 from public.seller_order_preparations s where s.order_id=i.id and s.seller_id=auth.uid()) ready
  from items i where i.status in ('placed','confirmed','preparing') group by i.id,i.number,i.status order by min(i.created_at) limit 100
 ) select jsonb_build_object(
  'today_revenue',coalesce((select sum(amount) from items where status='delivered' and (delivered_at at time zone 'Asia/Baghdad')::date=(now() at time zone 'Asia/Baghdad')::date),0),
  'total_orders',(select count(distinct id) from items),
  'pending_orders',(select count(distinct id) from items where status in ('placed','confirmed','preparing')),
  'monthly',coalesce((select jsonb_agg(jsonb_build_object('month',to_char(m,'YYYY-MM'),'amount',total) order by m) from monthly),'[]'::jsonb),
  'best',coalesce((select jsonb_agg(to_jsonb(best)) from best),'[]'::jsonb),
  'pending',coalesce((select jsonb_agg(to_jsonb(pending)) from pending),'[]'::jsonb),
  'low_stock',(select count(*) from public.product_variants v join public.products p on p.id=v.product_id where p.seller_id=auth.uid() and p.active and v.active and v.stock<=5),
  'rejected',(select count(*) from public.seller_product_submissions where seller_id=auth.uid() and status='rejected')
 ) into result;
 return result;
end $$;
revoke all on function public.seller_business_dashboard() from public,anon;
grant execute on function public.seller_business_dashboard() to authenticated;
commit;
