-- Fresh project bootstrap only. Existing projects should apply only unapplied migrations.

create extension if not exists pg_trgm with schema extensions;
create table public.profiles (
 id uuid primary key references auth.users on delete cascade,
 full_name text not null default '', locale text not null default 'en' check(locale in ('en','ar','ckb')),
 created_at timestamptz not null default now()
);
-- Roles are deliberately outside customer-editable profiles.
create table public.user_roles(user_id uuid primary key references auth.users on delete cascade, role text not null check(role in ('admin','customer')));
create function public.is_admin() returns boolean language sql stable security definer set search_path = '' as $$
 select exists(select 1 from public.user_roles where user_id=auth.uid() and role='admin'); $$;
revoke all on function public.is_admin() from public;
grant execute on function public.is_admin() to anon, authenticated;
create table public.categories(id uuid primary key default gen_random_uuid(), slug text unique not null, name jsonb not null, position int not null default 0, active boolean not null default true);
create table public.products(
 id uuid primary key default gen_random_uuid(), category_id uuid references public.categories,
 seller_id uuid, slug text unique not null, name jsonb not null, description jsonb not null default '{}',
 specifications jsonb not null default '{}', keywords text not null default '',
 image_url text, active boolean not null default false, featured boolean not null default false,
 created_at timestamptz not null default now()
);
create index product_search on public.products using gin ((name::text || ' ' || keywords) extensions.gin_trgm_ops);
create index product_category on public.products(category_id,created_at desc);
create table public.product_images(id uuid primary key default gen_random_uuid(),product_id uuid not null references public.products on delete cascade,url text not null,position int not null default 0);
-- IQD is represented as whole dinars. The currency exponent is explicit for future currencies.
create table public.product_variants(
 id uuid primary key default gen_random_uuid(), product_id uuid not null references public.products on delete cascade,
 sku text unique not null, attributes jsonb not null default '{}', price bigint not null check(price between 0 and 1000000000),
 original_price bigint check(original_price>=price), currency text not null default 'IQD' check(currency='IQD'),
 stock int not null default 0 check(stock>=0), active boolean not null default true
);
create index variant_product on public.product_variants(product_id);
create table public.delivery_zones(id uuid primary key default gen_random_uuid(), governorate text not null, city text not null, fee bigint not null check(fee between 0 and 1000000), active boolean not null default true,unique(governorate,city));
create table public.addresses(id uuid primary key default gen_random_uuid(),user_id uuid not null references auth.users on delete cascade,full_name text not null,phone text not null,zone_id uuid not null references public.delivery_zones,neighborhood text not null,street text not null,instructions text not null default '');
create table public.cart_items(user_id uuid not null references auth.users on delete cascade,variant_id uuid not null references public.product_variants,quantity int not null check(quantity between 1 and 99),primary key(user_id,variant_id));
create table public.wishlists(user_id uuid not null references auth.users on delete cascade,product_id uuid not null references public.products on delete cascade,primary key(user_id,product_id));
create table public.coupons(code text primary key check(code=upper(code)),percent int not null check(percent between 1 and 70),minimum bigint not null default 0 check(minimum>=0),starts_at timestamptz not null default now(),ends_at timestamptz not null,active boolean not null default true,check(ends_at>starts_at));
create table public.banners(id uuid primary key default gen_random_uuid(),title jsonb not null,subtitle jsonb not null default '{}',image_url text,category_id uuid references public.categories,starts_at timestamptz not null default now(),ends_at timestamptz not null,active boolean not null default true);
create type public.order_status as enum('placed','confirmed','preparing','shipped','out_for_delivery','delivered','cancelled','failed_delivery','returned','refunded');
create table public.orders(
 id uuid primary key default gen_random_uuid(),number bigint generated always as identity unique,
 user_id uuid not null references auth.users,idempotency_key uuid not null,
 request jsonb not null,address jsonb not null,status public.order_status not null default 'placed',
 subtotal bigint not null check(subtotal>=0),discount bigint not null check(discount>=0 and discount<=subtotal),
 delivery_fee bigint not null check(delivery_fee>=0),total bigint generated always as (subtotal-discount+delivery_fee) stored,
 currency text not null default 'IQD' check(currency='IQD'),payment_method text not null default 'cod' check(payment_method='cod'),
 created_at timestamptz not null default now(),unique(user_id,idempotency_key)
);
create index order_customer on public.orders(user_id,created_at desc);
create index order_status_date on public.orders(status,created_at desc);
create table public.order_items(id uuid primary key default gen_random_uuid(),order_id uuid not null references public.orders,variant_id uuid not null references public.product_variants,name jsonb not null,attributes jsonb not null,unit_price bigint not null check(unit_price>=0),quantity int not null check(quantity>0));
create index order_items_order on public.order_items(order_id);
create table public.order_status_history(id uuid primary key default gen_random_uuid(),order_id uuid not null references public.orders,status public.order_status not null,actor uuid references auth.users,created_at timestamptz not null default now());
create index history_order on public.order_status_history(order_id,created_at);
create table public.audit_log(id bigint generated always as identity primary key,actor uuid,operation text not null,entity text not null,record_id text,created_at timestamptz not null default now());
create table public.reviews(id uuid primary key default gen_random_uuid(),user_id uuid not null references auth.users,product_id uuid not null references public.products,rating int not null check(rating between 1 and 5),body text not null check(length(body)<=3000),approved boolean not null default false,unique(user_id,product_id));
create table public.notifications(id uuid primary key default gen_random_uuid(),user_id uuid not null references auth.users,title jsonb not null,read_at timestamptz,created_at timestamptz not null default now());

create function public.new_profile() returns trigger language plpgsql security definer set search_path='' as $$ begin
 insert into public.profiles(id) values(new.id); return new; end; $$;
create trigger on_auth_user_created after insert on auth.users for each row execute function public.new_profile();

-- No private table is exposed without RLS. Checkout and status changes use narrow RPCs.
do $$ declare t text; begin
 foreach t in array array['profiles','user_roles','categories','products','product_images','product_variants','delivery_zones','addresses','cart_items','wishlists','coupons','banners','orders','order_items','order_status_history','audit_log','reviews','notifications'] loop
 execute format('alter table public.%I enable row level security',t);
 execute format('revoke all on table public.%I from anon,authenticated',t);
 end loop; end $$;
create policy profile_read on public.profiles for select to authenticated using(id=auth.uid() or public.is_admin());
create policy profile_update on public.profiles for update to authenticated using(id=auth.uid()) with check(id=auth.uid());
create policy role_read on public.user_roles for select to authenticated using(user_id=auth.uid());
create policy category_read on public.categories for select using(active or public.is_admin());
create policy product_read on public.products for select using(active or public.is_admin());
create policy variant_read on public.product_variants for select using(public.is_admin() or (active and exists(select 1 from public.products p where p.id=product_id and p.active)));
create policy image_read on public.product_images for select using(exists(select 1 from public.products p where p.id=product_id));
create policy zone_read on public.delivery_zones for select using(active or public.is_admin());
create policy banner_read on public.banners for select using(public.is_admin() or (active and now() between starts_at and ends_at));
create policy review_read on public.reviews for select using(approved or user_id=auth.uid() or public.is_admin());
create policy orders_read on public.orders for select to authenticated using(user_id=auth.uid() or public.is_admin());
create policy items_read on public.order_items for select to authenticated using(exists(select 1 from public.orders o where o.id=order_id));
create policy history_read on public.order_status_history for select to authenticated using(exists(select 1 from public.orders o where o.id=order_id));
create policy notification_read on public.notifications for select to authenticated using(user_id=auth.uid());
create policy audit_read on public.audit_log for select to authenticated using(public.is_admin());
do $$ declare t text; begin
 foreach t in array array['addresses','cart_items','wishlists'] loop
 execute format('create policy own_rows on public.%I for all to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid())',t);
 end loop;
 foreach t in array array['categories','products','product_images','product_variants','delivery_zones','coupons','banners','reviews'] loop
 execute format('create policy admin_manage on public.%I for all to authenticated using(public.is_admin()) with check(public.is_admin())',t);
 end loop; end $$;
grant select on public.categories,public.products,public.product_images,public.product_variants,public.delivery_zones,public.banners,public.reviews to anon,authenticated;
grant select on public.profiles,public.user_roles,public.orders,public.order_items,public.order_status_history,public.audit_log,public.notifications to authenticated;
grant update(full_name,locale) on public.profiles to authenticated;
grant select,insert,update,delete on public.addresses,public.cart_items,public.wishlists to authenticated;
grant insert,update,delete on public.categories,public.products,public.product_images,public.product_variants,public.delivery_zones,public.banners,public.reviews to authenticated;
grant select,insert,update,delete on public.coupons to authenticated;

create function public.checkout(p_key uuid,p_address uuid,p_lines jsonb,p_coupon text default null)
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
  select * into cp from public.coupons where code=upper(trim(p_coupon)) and active and now() between starts_at and ends_at for share;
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
revoke all on function public.checkout(uuid,uuid,jsonb,text) from public,anon;
grant execute on function public.checkout(uuid,uuid,jsonb,text) to authenticated;

create function public.set_order_status(p_id uuid,p_status public.order_status) returns void language plpgsql security definer set search_path='' as $$
declare old_status public.order_status; begin
 if not public.is_admin() then raise exception 'Forbidden'; end if;
 select status into old_status from public.orders where id=p_id for update;
 if not found then raise exception 'Order not found'; end if;
 if old_status=p_status then return; end if;
 if not ((old_status='placed' and p_status in ('confirmed','cancelled')) or (old_status='confirmed' and p_status in ('preparing','cancelled')) or (old_status='preparing' and p_status in ('shipped','cancelled')) or (old_status='shipped' and p_status='out_for_delivery') or (old_status='out_for_delivery' and p_status in ('delivered','failed_delivery')) or (old_status='failed_delivery' and p_status in ('out_for_delivery','returned')) or (old_status='delivered' and p_status='returned') or (old_status='returned' and p_status='refunded')) then raise exception 'Invalid status transition'; end if;
 if p_status in ('cancelled','returned') then
  perform 1 from public.product_variants where id in(select variant_id from public.order_items where order_id=p_id) order by id for update;
  update public.product_variants pv set stock=pv.stock+i.quantity from public.order_items i where i.order_id=p_id and i.variant_id=pv.id;
 end if;
 update public.orders set status=p_status where id=p_id;
 insert into public.order_status_history(order_id,status,actor) values(p_id,p_status,auth.uid());
 insert into public.audit_log(actor,operation,entity,record_id) values(auth.uid(),'status:'||p_status,'orders',p_id::text);
end $$;
revoke all on function public.set_order_status(uuid,public.order_status) from public,anon;
grant execute on function public.set_order_status(uuid,public.order_status) to authenticated;

create function public.catalog(p_query text default '',p_category uuid default null,p_min bigint default 0,p_max bigint default 1000000000,p_sort text default 'newest',p_page int default 0,p_available boolean default false)
returns jsonb language sql stable security invoker set search_path='' as $$
 select coalesce(jsonb_agg(to_jsonb(t)),'[]'::jsonb) from (
 select p.*,v.id as variant_id,v.price,v.original_price,v.stock,v.attributes from public.products p
 join lateral(select * from public.product_variants pv where pv.product_id=p.id and pv.active and (not p_available or pv.stock>0) order by pv.price,pv.id limit 1) v on true
 where p.active and (p_category is null or p.category_id=p_category)
 and (p_query='' or (p.name::text || ' ' || p.keywords) ilike '%'||left(p_query,100)||'%')
 and v.price between greatest(p_min,0) and p_max
 order by case when p_sort='price_asc' then v.price end asc,case when p_sort='price_desc' then v.price end desc,p.created_at desc,p.id
 limit 20 offset least(greatest(p_page,0),500)*20) t; $$;
revoke all on function public.catalog(text,uuid,bigint,bigint,text,int,boolean) from public;
grant execute on function public.catalog(text,uuid,bigint,bigint,text,int,boolean) to anon,authenticated;

insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types) values('products','products',true,5242880,array['image/jpeg','image/png','image/webp']);
create policy product_storage_read on storage.objects for select using(bucket_id='products');
create policy product_storage_admin on storage.objects for all to authenticated using(bucket_id='products' and public.is_admin()) with check(bucket_id='products' and public.is_admin());

create function public.audit_admin_change() returns trigger language plpgsql security definer set search_path='' as $$ begin
 if public.is_admin() then
  insert into public.audit_log(actor,operation,entity,record_id) values(auth.uid(),TG_OP,TG_TABLE_NAME,coalesce(to_jsonb(new)->>'id',to_jsonb(old)->>'id',to_jsonb(new)->>'code',to_jsonb(old)->>'code'));
 end if;
 return coalesce(new,old);
end $$;
do $$ declare t text; begin
 foreach t in array array['products','product_variants','categories','banners','coupons','delivery_zones'] loop
 execute format('create trigger admin_audit after insert or update or delete on public.%I for each row execute function public.audit_admin_change()',t);
 end loop; end $$;


alter table public.profiles add column phone text not null default '' check(phone='' or phone ~ '^\+?[0-9]{10,15}$');
alter table public.profiles add column order_updates boolean not null default true;
alter table public.profiles add column offers boolean not null default false;
grant update(phone,order_updates,offers) on public.profiles to authenticated;
insert into public.profiles(id) select id from auth.users on conflict(id) do nothing;
alter table public.addresses add column kind text not null default 'homeAddress' check(kind in ('homeAddress','workAddress','otherAddress'));
alter table public.addresses add column is_default boolean not null default false;
create unique index one_default_address on public.addresses(user_id) where is_default;
-- Upgrade existing address books deterministically, without changing recipients.
update public.addresses a set is_default=true where a.id in(select distinct on(user_id) id from public.addresses order by user_id,id);

create function public.save_customer_address(p_data jsonb,p_id uuid default null) returns uuid
language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); result uuid; zone uuid; begin
 if u is null then raise exception 'Sign in required'; end if;
 if jsonb_typeof(p_data) is distinct from 'object' then raise exception 'Invalid address'; end if;
 if coalesce(length(trim(p_data->>'full_name')),0)<2 or coalesce(p_data->>'phone','') !~ '^\+?[0-9]{10,15}$'
 or coalesce(length(trim(p_data->>'neighborhood')),0)<2 or coalesce(length(trim(p_data->>'street')),0)<3 then raise exception 'Complete delivery details'; end if;
 perform pg_advisory_xact_lock(hashtextextended(u::text||':addresses',0));
 zone:=(p_data->>'zone_id')::uuid;
 if not exists(select 1 from public.delivery_zones where id=zone and active) then raise exception 'Delivery unavailable'; end if;
 if p_id is null then
  insert into public.addresses(user_id,full_name,phone,zone_id,neighborhood,street,instructions,kind,is_default)
  values(u,trim(p_data->>'full_name'),p_data->>'phone',zone,trim(p_data->>'neighborhood'),trim(p_data->>'street'),coalesce(p_data->>'instructions',''),coalesce(p_data->>'kind','homeAddress'),not exists(select 1 from public.addresses where user_id=u and is_default)) returning id into result;
 else
  update public.addresses set full_name=trim(p_data->>'full_name'),phone=p_data->>'phone',zone_id=zone,neighborhood=trim(p_data->>'neighborhood'),street=trim(p_data->>'street'),instructions=coalesce(p_data->>'instructions',instructions),kind=coalesce(p_data->>'kind',kind) where id=p_id and user_id=u returning id into result;
  if not found then raise exception 'Address not found'; end if;
 end if;
 return result;
end $$;
create function public.set_default_address(p_id uuid) returns void
language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); begin
 if u is null then raise exception 'Sign in required'; end if;
 perform pg_advisory_xact_lock(hashtextextended(u::text||':addresses',0));
 if not exists(select 1 from public.addresses where id=p_id and user_id=u) then raise exception 'Address not found'; end if;
 update public.addresses set is_default=false where user_id=u and is_default;
 update public.addresses set is_default=true where id=p_id and user_id=u;
end $$;
create function public.delete_customer_address(p_id uuid) returns void
language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); begin
 if u is null then raise exception 'Sign in required'; end if;
 perform pg_advisory_xact_lock(hashtextextended(u::text||':addresses',0));
 delete from public.addresses where id=p_id and user_id=u;
 if not found then raise exception 'Address not found'; end if;
 if not exists(select 1 from public.addresses where user_id=u and is_default) then
  update public.addresses set is_default=true where id=(select id from public.addresses where user_id=u order by id limit 1);
 end if;
end $$;
revoke all on function public.save_customer_address(jsonb,uuid),public.set_default_address(uuid),public.delete_customer_address(uuid) from public,anon;
grant execute on function public.save_customer_address(jsonb,uuid),public.set_default_address(uuid),public.delete_customer_address(uuid) to authenticated;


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


-- Return requests do not automatically refund, cancel orders or restock inventory.
create table public.return_requests(
 id uuid primary key default gen_random_uuid(),
 order_id uuid not null unique references public.orders,
 user_id uuid not null references auth.users,
 reason text not null default '' check(length(reason)<=2000),
 status text not null default 'requested' check(status in ('requested','approved','rejected','received','refunded')),
 staff_note text not null default '',
 created_at timestamptz not null default now()
);
alter table public.return_requests enable row level security;
create policy returns_read on public.return_requests for select to authenticated using(user_id=auth.uid() or public.is_admin());
create policy returns_admin_update on public.return_requests for update to authenticated using(public.is_admin()) with check(public.is_admin());
grant select on public.return_requests to authenticated;
grant update(status,staff_note) on public.return_requests to authenticated;
create function public.request_return(p_order uuid,p_reason text default '') returns jsonb
language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); o public.orders; delivered timestamptz; existing public.return_requests;
begin
 if u is null then raise exception 'Sign in required'; end if;
 select * into o from public.orders where id=p_order and user_id=u for update;
 if not found then raise exception 'Order not found'; end if;
 select * into existing from public.return_requests where order_id=o.id;
 if found then return to_jsonb(existing)-'staff_note'; end if;
 if o.status<>'delivered' then raise exception 'Return requires a delivered order'; end if;
 select min(created_at) into delivered from public.order_status_history where order_id=o.id and status='delivered';
 if delivered is null then raise exception 'Delivery time unavailable'; end if;
 if now()<delivered or now()>=delivered+interval '24 hours' then raise exception 'Return window expired'; end if;
 if length(coalesce(p_reason,''))>2000 then raise exception 'Return reason too long'; end if;
 insert into public.return_requests(order_id,user_id,reason) values(o.id,u,trim(coalesce(p_reason,''))) returning * into existing;
 return to_jsonb(existing)-'staff_note';
end $$;
revoke all on function public.request_return(uuid,text) from public,anon;
grant execute on function public.request_return(uuid,text) to authenticated;


-- Persistent customer inbox, generated atomically from real status changes.
begin;
alter table public.notifications add column if not exists order_id uuid references public.orders(id);
alter table public.notifications add column if not exists order_status public.order_status;
alter table public.notifications add column if not exists order_number bigint;
create index if not exists notifications_customer_date on public.notifications(user_id,created_at desc);
create or replace function public.notify_order_status() returns trigger
language plpgsql security definer set search_path='' as $$
begin
 if new.status is distinct from old.status and exists(
   select 1 from public.profiles where id=new.user_id and order_updates=true
 ) then
   insert into public.notifications(user_id,order_id,order_status,order_number,title)
   values(new.user_id,new.id,new.status,new.number,jsonb_build_object('en',format('Order #ZE-%s updated',new.number)));
 end if;
 return new;
end; $$;
revoke all on function public.notify_order_status() from public;
drop trigger if exists order_status_notification on public.orders;
create trigger order_status_notification after update of status on public.orders
for each row execute function public.notify_order_status();
create or replace function public.read_customer_notification(p_id uuid default null) returns void
language plpgsql security definer set search_path='' as $$
begin
 if auth.uid() is null then raise exception 'Sign in required'; end if;
 update public.notifications set read_at=coalesce(read_at,now())
 where user_id=auth.uid() and (p_id is null or id=p_id);
end; $$;
revoke all on function public.read_customer_notification(uuid) from public;
grant execute on function public.read_customer_notification(uuid) to authenticated;
commit;


-- Server-only push outbox. Dispatch requires Firebase server configuration.
begin;
create table if not exists public.push_devices(
 token text primary key check(length(token) between 20 and 4096),
 user_id uuid not null references auth.users(id) on delete cascade,
 updated_at timestamptz not null default now()
);
alter table public.push_devices enable row level security;
revoke all on public.push_devices from anon,authenticated;
create table if not exists public.push_outbox(
 id uuid primary key default gen_random_uuid(),notification_id uuid not null unique references public.notifications(id),
 attempts int not null default 0,available_at timestamptz not null default now(),sent_at timestamptz,last_error text
);
alter table public.push_outbox enable row level security;
revoke all on public.push_outbox from anon,authenticated;
create or replace function public.register_push_device(p_token text) returns void
language plpgsql security definer set search_path='' as $$
begin
 if auth.uid() is null then raise exception 'Sign in required'; end if;
 insert into public.push_devices(token,user_id) values(p_token,auth.uid())
 on conflict(token) do update set user_id=auth.uid(),updated_at=now();
end; $$;
create or replace function public.remove_push_device(p_token text) returns void
language plpgsql security definer set search_path='' as $$
begin
 if auth.uid() is null then raise exception 'Sign in required'; end if;
 delete from public.push_devices where token=p_token and user_id=auth.uid();
end; $$;
revoke all on function public.register_push_device(text),public.remove_push_device(text) from public;
grant execute on function public.register_push_device(text),public.remove_push_device(text) to authenticated;
create or replace function public.queue_order_push() returns trigger
language plpgsql security definer set search_path='' as $$
begin
 if new.order_id is not null then insert into public.push_outbox(notification_id) values(new.id) on conflict do nothing; end if;
 return new;
end; $$;
revoke all on function public.queue_order_push() from public;
drop trigger if exists notification_push_queue on public.notifications;
create trigger notification_push_queue after insert on public.notifications for each row execute function public.queue_order_push();
-- Atomic leasing prevents overlapping schedulers from processing the same batch.
create or replace function public.claim_order_push_batch() returns setof public.push_outbox
language sql security definer set search_path='' as $$
 with claimed as (select id from public.push_outbox where sent_at is null and attempts<6 and available_at<=now() order by available_at limit 30 for update skip locked)
 update public.push_outbox p set attempts=p.attempts+1,available_at=now()+interval '2 minutes' from claimed c where p.id=c.id returning p.*;
$$;
revoke all on function public.claim_order_push_batch() from public;
do $$ begin
 if exists(select 1 from pg_roles where rolname='service_role') then
  grant execute on function public.claim_order_push_batch() to service_role;
  grant all on public.push_outbox,public.push_devices to service_role;
 end if;
end $$;
commit;
