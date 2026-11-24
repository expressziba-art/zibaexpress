begin;
create table public.customer_order_archives (
 order_id uuid primary key references public.orders(id),
 user_id uuid not null references auth.users(id),
 archived_at timestamptz not null default now()
);
alter table public.customer_order_archives enable row level security;
create policy own_archive_read on public.customer_order_archives for select to authenticated using(user_id=auth.uid());
grant select on public.customer_order_archives to authenticated;
create index order_history_delivery on public.order_status_history(order_id,status,created_at);
create function public.order_needs_attention(p_order uuid) returns boolean
language sql stable security definer set search_path='' as $$
 select coalesce((select
   o.status not in ('cancelled','refunded','delivered')
   or exists(select 1 from public.return_requests r where r.order_id=o.id and r.status in ('requested','approved','collection_scheduled','received'))
   or (o.status='delivered' and coalesce((select min(h.created_at) from public.order_status_history h where h.order_id=o.id and h.status='delivered'),now())>now()-interval '24 hours')
 from public.orders o where o.id=p_order),true);
$$;
revoke all on function public.order_needs_attention(uuid) from public,anon,authenticated;
create function public.set_customer_order_archived(p_order uuid,p_archived boolean) returns void
language plpgsql security definer set search_path='' as $$
begin
 if auth.uid() is null then raise exception 'Sign in required'; end if;
 if p_archived is null then raise exception 'Choose archive or restore'; end if;
 perform 1 from public.orders where id=p_order and user_id=auth.uid() for update;
 if not found then raise exception 'Order not found'; end if;
 if p_archived then
  if public.order_needs_attention(p_order) then raise exception 'This order still needs attention'; end if;
  insert into public.customer_order_archives(order_id,user_id) values(p_order,auth.uid()) on conflict(order_id) do nothing;
 else
  delete from public.customer_order_archives where order_id=p_order and user_id=auth.uid();
 end if;
end $$;
revoke all on function public.set_customer_order_archived(uuid,boolean) from public,anon;
grant execute on function public.set_customer_order_archived(uuid,boolean) to authenticated;

create function public.customer_orders(p_bucket text default 'active',p_query text default '',p_page integer default 0) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare result jsonb; query text:=trim(left(coalesce(p_query,''),100));
begin
 if auth.uid() is null then raise exception 'Sign in required'; end if;
 if p_bucket not in ('active','past','archived') then raise exception 'Unknown order view'; end if;
 with own as materialized (
  select o.id,o.number,o.status,o.total,o.created_at,
   a.order_id is not null as is_archived,
   not public.order_needs_attention(o.id) as can_archive,
   case when public.order_needs_attention(o.id) then 'active' when a.order_id is not null then 'archived' else 'past' end as bucket,
   case when r.id is null then '[]'::jsonb else jsonb_build_array(jsonb_build_object('id',r.id,'status',r.status,'reason',r.reason,'customer_note',r.customer_note)) end as return_requests,
   coalesce((select jsonb_agg(jsonb_build_object('name',i.name,'quantity',i.quantity)) from public.order_items i where i.order_id=o.id),'[]'::jsonb) as order_items,
   (select string_agg(n.value,' ') from public.order_items i cross join lateral jsonb_each_text(i.name) n where i.order_id=o.id) as product_text
  from public.orders o left join public.customer_order_archives a on a.order_id=o.id and a.user_id=auth.uid()
  left join public.return_requests r on r.order_id=o.id
  where o.user_id=auth.uid()
 ), matched as (
  select * from own where bucket=p_bucket and (query='' or position(lower(query) in lower(coalesce(product_text,'')))>0 or position(lower(regexp_replace(query,'^#?ZE-','','i')) in number::text)>0)
 ), page as (
  select * from matched order by created_at desc,id limit 21 offset least(greatest(coalesce(p_page,0),0),5000)*20
 ) select jsonb_build_object(
  'orders',coalesce((select jsonb_agg(to_jsonb(t)-'product_text' order by t.created_at desc,t.id) from (select * from page order by created_at desc,id limit 20)t),'[]'::jsonb),
  'has_more',(select count(*)>20 from page),
  'total_count',(select count(*) from own),
  'counts',jsonb_build_object('active',(select count(*) from own where bucket='active'),'past',(select count(*) from own where bucket='past'),'archived',(select count(*) from own where bucket='archived'))
 ) into result;
 return result;
end $$;
revoke all on function public.customer_orders(text,text,integer) from public,anon;
grant execute on function public.customer_orders(text,text,integer) to authenticated;
commit;
