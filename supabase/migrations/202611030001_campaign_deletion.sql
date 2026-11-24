begin;
alter table public.coupons add column deleted_at timestamptz;
alter table public.banners add column deleted_at timestamptz;
create function public.set_campaign_deleted(p_type text,p_key text,p_deleted boolean) returns void
language plpgsql security definer set search_path='' as $$
begin
 if not public.is_admin() then raise exception 'Forbidden'; end if;
 if p_deleted is null then raise exception 'Choose delete or restore'; end if;
 if p_type='coupons' then
  update public.coupons set deleted_at=case when p_deleted then coalesce(deleted_at,now()) else null end,active=case when p_deleted then false else active end where code=p_key;
 elsif p_type='banners' then
  update public.banners set deleted_at=case when p_deleted then coalesce(deleted_at,now()) else null end,active=case when p_deleted then false else active end where id=p_key::uuid;
 else raise exception 'Unsupported campaign type'; end if;
 if not found then raise exception 'Campaign not found'; end if;
end $$;
revoke all on function public.set_campaign_deleted(text,text,boolean) from public,anon;
grant execute on function public.set_campaign_deleted(text,text,boolean) to authenticated;
drop policy banner_read on public.banners;
create policy banner_read on public.banners for select using(public.is_admin() or (deleted_at is null and active and now() between starts_at and ends_at));
-- Keep the existing view's column order, appending the deletion marker.
create or replace view public.coupon_usage with(security_invoker=true) as
select c.code,c.percent,c.minimum,c.starts_at,c.ends_at,c.active,c.show_in_offers,c.once_per_customer,c.max_uses,
 count(r.order_id) as used_total,count(distinct r.user_id) as used_customers,max(r.redeemed_at) as last_used_at,
 case when c.max_uses is null then null else greatest(c.max_uses-count(r.order_id),0) end as uses_remaining,c.deleted_at
from public.coupons c left join public.coupon_redemptions r on r.coupon_code=c.code group by c.code;

create or replace function public.assert_coupon_available(p_code text,p_user uuid) returns void
language plpgsql security definer set search_path='' as $$
declare cp public.coupons; total bigint;
begin
 -- One coupon row serializes consumers across customers and different products.
 select * into cp from public.coupons where code=p_code and deleted_at is null for update;
 if not found then raise exception 'Invalid or ineligible coupon'; end if;
 if cp.once_per_customer and exists(select 1 from public.coupon_redemptions where coupon_code=p_code and user_id=p_user) then
  raise exception 'Coupon already used by this customer';
 end if;
 if cp.max_uses is not null then
  select count(*) into total from public.coupon_redemptions where coupon_code=p_code;
  if total>=cp.max_uses then raise exception 'Coupon usage limit reached'; end if;
 end if;
end $$;
revoke all on function public.assert_coupon_available(text,uuid) from public,anon,authenticated;


create or replace function public.checkout(p_key uuid,p_address uuid,p_lines jsonb,p_coupon text default null)
returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); req jsonb; existing public.orders; a public.addresses; z public.delivery_zones;
 v record; line record; subtotal bigint:=0; disc bigint:=0; cp public.coupons; oid uuid; order_number bigint; n int;
begin
 if u is null then raise exception 'Sign in to checkout'; end if;
 if p_key is null or jsonb_typeof(p_lines) is distinct from 'array' or jsonb_array_length(p_lines) not between 1 and 50 then raise exception 'Invalid cart'; end if;
 -- Serializes requests by customer, including idempotent retries, before inventory locks.
 perform pg_advisory_xact_lock(hashtextextended(u::text,0));
 req:=jsonb_build_object('address',p_address,'lines',p_lines,'coupon',upper(trim(coalesce(p_coupon,''))));
 select * into existing from public.orders where user_id=u and idempotency_key=p_key;
 if found then
  if existing.request<>req then raise exception 'Idempotency key already used for another request'; end if;
  return jsonb_build_object('id',existing.id,'number',existing.number,'total',existing.total);
 end if;
 select count(*) into n from public.orders where user_id=u and created_at>now()-interval '1 hour';
 if n>=10 then raise exception 'Order limit reached. Please contact support.'; end if;
 select * into a from public.addresses where id=p_address and user_id=u;
 if not found then raise exception 'Address not found'; end if;
 select * into z from public.delivery_zones where id=a.zone_id and active for share;
 if not found then raise exception 'Delivery unavailable'; end if;
 if length(trim(a.full_name))<2 or a.phone !~ '^\+?[0-9]{10,15}$' or length(trim(a.street))<3 or length(trim(a.neighborhood))<2 then raise exception 'Complete delivery information'; end if;
 if exists(select 1 from jsonb_to_recordset(p_lines) as x(variant_id uuid,quantity int) where variant_id is null or quantity is null or quantity not between 1 and 99)
 or (select count(distinct x.variant_id) from jsonb_to_recordset(p_lines) as x(variant_id uuid,quantity int))<>jsonb_array_length(p_lines) then raise exception 'Invalid quantities or duplicate variants'; end if;
 -- Deterministic row lock order prevents cross-customer deadlocks.
 for line in select * from jsonb_to_recordset(p_lines) as x(variant_id uuid,quantity int) order by variant_id loop
  select pv.*,p.name,p.active as product_active into v from public.product_variants pv join public.products p on p.id=pv.product_id where pv.id=line.variant_id for update of pv for share of p;
  if not found then raise exception 'Product unavailable'; end if;
  if not v.active or not v.product_active or v.stock<line.quantity then raise exception 'Insufficient stock for %',v.sku; end if;
  subtotal:=subtotal+v.price*line.quantity;
 end loop;
 if nullif(trim(p_coupon),'') is not null then
  select * into cp from public.coupons where code=upper(trim(p_coupon)) and deleted_at is null and active and now() between starts_at and ends_at for update;
  if not found or subtotal<cp.minimum then raise exception 'Invalid or ineligible coupon'; end if;
  disc:=subtotal*cp.percent/100;
 end if;
 insert into public.orders(user_id,idempotency_key,request,address,subtotal,discount,delivery_fee)
 values(u,p_key,req,to_jsonb(a)-'user_id'||jsonb_build_object('city',z.city,'governorate',z.governorate),subtotal,disc,z.fee) returning id,number into oid,order_number;
 for line in select * from jsonb_to_recordset(p_lines) as x(variant_id uuid,quantity int) loop
  insert into public.order_items(order_id,variant_id,name,attributes,unit_price,quantity)
  select oid,pv.id,p.name,pv.attributes,pv.price,line.quantity from public.product_variants pv join public.products p on p.id=pv.product_id where pv.id=line.variant_id;
  update public.product_variants set stock=stock-line.quantity where id=line.variant_id;
 end loop;
 insert into public.order_status_history(order_id,status,actor) values(oid,'placed',u);
 delete from public.cart_items where user_id=u and variant_id in(select x.variant_id from jsonb_to_recordset(p_lines) as x(variant_id uuid,quantity int));
 return jsonb_build_object('id',oid,'number',order_number,'total',subtotal-disc+z.fee);
end $$;

create or replace function public.checkout_quote(p_address uuid,p_lines jsonb,p_coupon text default null)
returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); a public.addresses; z public.delivery_zones;
 v record; line record; subtotal bigint:=0; disc bigint:=0; cp public.coupons;
 items jsonb:='[]'::jsonb;
begin
 if u is null then raise exception 'Sign in to checkout'; end if;
 if jsonb_typeof(p_lines) is distinct from 'array' or jsonb_array_length(p_lines) not between 1 and 50 then raise exception 'Invalid cart'; end if;
 perform pg_advisory_xact_lock(hashtextextended(u::text,0));
 select * into a from public.addresses where id=p_address and user_id=u for share;
 if not found then raise exception 'Address not found'; end if;
 select * into z from public.delivery_zones where id=a.zone_id and active for share;
 if not found then raise exception 'Delivery unavailable'; end if;
 if length(trim(a.full_name))<2 or a.phone !~ '^\+?[0-9]{10,15}$' or length(trim(a.street))<3 or length(trim(a.neighborhood))<2 then raise exception 'Complete delivery information'; end if;
 if exists(select 1 from jsonb_to_recordset(p_lines) as x(variant_id uuid,quantity int) where variant_id is null or quantity is null or quantity not between 1 and 99)
 or (select count(distinct x.variant_id) from jsonb_to_recordset(p_lines) as x(variant_id uuid,quantity int))<>jsonb_array_length(p_lines) then raise exception 'Invalid quantities or duplicate variants'; end if;
 -- Deterministic row lock order prevents cross-customer deadlocks.
 for line in select * from jsonb_to_recordset(p_lines) as x(variant_id uuid,quantity int) order by variant_id loop
  select pv.*,p.name,p.active as product_active into v from public.product_variants pv join public.products p on p.id=pv.product_id where pv.id=line.variant_id for update of pv for share of p;
  if not found then raise exception 'Product unavailable'; end if;
  if not v.active or not v.product_active or v.stock<line.quantity then raise exception 'Insufficient stock for %',v.sku; end if;
  subtotal:=subtotal+v.price*line.quantity;
  items:=items||jsonb_build_array(jsonb_build_object('variant_id',v.id,'name',v.name,'attributes',v.attributes,'quantity',line.quantity,'unit_price',v.price,'total',v.price*line.quantity));
 end loop;
 if nullif(trim(p_coupon),'') is not null then
  select * into cp from public.coupons where code=upper(trim(p_coupon)) and deleted_at is null and active and now() between starts_at and ends_at for update;
  if not found or subtotal<cp.minimum then raise exception 'Invalid or ineligible coupon'; end if;
  perform public.assert_coupon_available(cp.code,u);
  disc:=subtotal*cp.percent/100;
 end if;

 return jsonb_build_object('items',items,'address',to_jsonb(a)-'user_id'||jsonb_build_object('city',z.city,'governorate',z.governorate),
 'subtotal',subtotal,'discount',disc,'delivery_fee',z.fee,'total',subtotal-disc+z.fee);
end $$;

create or replace function public.customer_offers() returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object(
 'codes', coalesce((select jsonb_agg(jsonb_build_object('code',code,'percent',percent,'minimum',minimum,'ends_at',ends_at,'once_per_customer',once_per_customer) order by ends_at,code)
   from public.coupons c where deleted_at is null and show_in_offers and active and starts_at<=now() and ends_at>now()
   and (max_uses is null or (select count(*) from public.coupon_redemptions r where r.coupon_code=c.code)<max_uses)
   and (not once_per_customer or auth.uid() is null or not exists(select 1 from public.coupon_redemptions r where r.coupon_code=c.code and r.user_id=auth.uid()))),'[]'::jsonb),
 'gifts', coalesce((select jsonb_agg(jsonb_build_object('id',id,'title',title,'description',description,'image_url',image_url,'ends_at',ends_at) order by created_at desc,id)
   from public.customer_gifts where active and starts_at<=now() and ends_at>now()),'[]'::jsonb)
 );
$$;


commit;
