-- Server-authoritative review. Quote requests never create orders or deduct stock.
create function public.checkout_quote(p_address uuid,p_lines jsonb,p_coupon text default null)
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
  select * into cp from public.coupons where code=upper(trim(p_coupon)) and active and now() between starts_at and ends_at for share;
  if not found or subtotal<cp.minimum then raise exception 'Invalid or ineligible coupon'; end if;
  disc:=subtotal*cp.percent/100;
 end if;

 return jsonb_build_object('items',items,'address',to_jsonb(a)-'user_id'||jsonb_build_object('city',z.city,'governorate',z.governorate),
 'subtotal',subtotal,'discount',disc,'delivery_fee',z.fee,'total',subtotal-disc+z.fee);
end $$;
create function public.reviewed_checkout(p_key uuid,p_address uuid,p_lines jsonb,p_coupon text,p_quote jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare current_quote jsonb;
begin
 if auth.uid() is null then raise exception 'Sign in to checkout'; end if;
 perform pg_advisory_xact_lock(hashtextextended(auth.uid()::text,0));
 -- A committed retry must return its original receipt even if prices/stock changed.
 if exists(select 1 from public.orders where user_id=auth.uid() and idempotency_key=p_key) then
   return public.checkout(p_key,p_address,p_lines,p_coupon);
 end if;
 current_quote:=public.checkout_quote(p_address,p_lines,p_coupon);
 if p_quote is null or current_quote<>p_quote then
   raise exception using message='Order details changed. Review your order again.',errcode='P0001';
 end if;
 return public.checkout(p_key,p_address,p_lines,p_coupon);
end $$;
revoke all on function public.checkout_quote(uuid,jsonb,text),public.reviewed_checkout(uuid,uuid,jsonb,text,jsonb) from public,anon;
grant execute on function public.checkout_quote(uuid,jsonb,text),public.reviewed_checkout(uuid,uuid,jsonb,text,jsonb) to authenticated;
