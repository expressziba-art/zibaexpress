begin;
create table public.seller_warehouses(id uuid primary key default gen_random_uuid(),seller_id uuid not null references public.seller_applications(user_id),name text not null check(length(trim(name)) between 1 and 80),is_main boolean not null default false,unique(seller_id,name));
create unique index seller_main_warehouse on public.seller_warehouses(seller_id) where is_main;
create table public.seller_warehouse_stock(warehouse_id uuid references public.seller_warehouses(id),variant_id uuid references public.product_variants(id),quantity integer not null check(quantity>=0),primary key(warehouse_id,variant_id));
create table public.seller_stock_settings(variant_id uuid primary key references public.product_variants(id),seller_id uuid not null,barcode text,threshold integer not null default 5 check(threshold between 0 and 1000000),unique(seller_id,barcode));
create table public.seller_stock_history(id bigint generated always as identity primary key,seller_id uuid not null,variant_id uuid not null,warehouse_id uuid not null,delta integer not null,balance integer not null,reason text not null,actor uuid,created_at timestamptz not null default now());
insert into public.seller_warehouses(seller_id,name,is_main) select distinct seller_id,'Main',true from public.products where seller_id is not null;
insert into public.seller_warehouse_stock select w.id,v.id,v.stock from public.product_variants v join public.products p on p.id=v.product_id join public.seller_warehouses w on w.seller_id=p.seller_id and w.is_main;
insert into public.seller_stock_history(seller_id,variant_id,warehouse_id,delta,balance,reason) select w.seller_id,s.variant_id,w.id,s.quantity,s.quantity,'Opening balance' from public.seller_warehouse_stock s join public.seller_warehouses w on w.id=s.warehouse_id;
create function public.inventory_log() returns trigger language plpgsql security definer set search_path='' as $$
declare d integer;
begin d:=new.quantity-case when tg_op='INSERT' then 0 else old.quantity end; if d<>0 then insert into public.seller_stock_history(seller_id,variant_id,warehouse_id,delta,balance,reason,actor) select w.seller_id,new.variant_id,new.warehouse_id,d,new.quantity,coalesce(nullif(current_setting('ziba.stock_reason',true),''),'Automatic stock update'),auth.uid() from public.seller_warehouses w where w.id=new.warehouse_id; end if; return new; end $$;
create trigger inventory_log after insert or update on public.seller_warehouse_stock for each row execute function public.inventory_log();
create function public.inventory_sync() returns trigger language plpgsql security definer set search_path='' as $$
declare sid uuid; main_id uuid; difference integer; r record; take integer;
begin
select seller_id into sid from public.products where id=new.product_id; if sid is null then return new; end if;
if not exists(select 1 from public.seller_warehouses where seller_id=sid and is_main) then insert into public.seller_warehouses(seller_id,name,is_main) values(sid,'Main',true) on conflict do nothing; end if;
select id into main_id from public.seller_warehouses where seller_id=sid and is_main;
select new.stock-coalesce(sum(quantity),0) into difference from public.seller_warehouse_stock where variant_id=new.id;
if difference>0 then insert into public.seller_warehouse_stock values(main_id,new.id,difference) on conflict(warehouse_id,variant_id) do update set quantity=public.seller_warehouse_stock.quantity+excluded.quantity;
elsif difference<0 then
for r in select s.* from public.seller_warehouse_stock s join public.seller_warehouses w on w.id=s.warehouse_id where s.variant_id=new.id order by w.is_main desc,w.id for update of s loop
take:=least(r.quantity,-difference); if take>0 then update public.seller_warehouse_stock set quantity=quantity-take where warehouse_id=r.warehouse_id and variant_id=new.id; difference:=difference+take; end if; exit when difference=0;
end loop;
if difference<>0 then raise exception 'Warehouse stock mismatch'; end if;
end if; return new; end $$;
create trigger inventory_sync after insert or update of stock on public.product_variants for each row execute function public.inventory_sync();
create function public.seller_inventory_change(p_variant uuid,p_warehouse uuid,p_delta integer,p_reason text,p_target uuid default null) returns void language plpgsql security definer set search_path='' as $$
declare total_qty integer;
begin
if not exists(select 1 from public.seller_applications where user_id=auth.uid() and status='approved') then raise exception 'Approved seller required'; end if;
perform 1 from public.product_variants v join public.products p on p.id=v.product_id where v.id=p_variant and p.seller_id=auth.uid() for update of v;
if not found then raise exception 'Product unavailable'; end if;
if p_delta is null or p_delta=0 or abs(p_delta::bigint)>1000000 or length(trim(coalesce(p_reason,''))) not between 3 and 250 then raise exception 'Enter quantity and reason (3–250 characters)'; end if;
if not exists(select 1 from public.seller_warehouses where id=p_warehouse and seller_id=auth.uid()) then raise exception 'Warehouse unavailable'; end if;
if p_target is not null and (p_target=p_warehouse or p_delta>=0 or not exists(select 1 from public.seller_warehouses where id=p_target and seller_id=auth.uid())) then raise exception 'Invalid transfer'; end if;
perform set_config('ziba.stock_reason',case when p_target is null then trim(p_reason) else 'Transfer: '||trim(p_reason) end,true);
insert into public.seller_warehouse_stock values(p_warehouse,p_variant,0) on conflict do nothing;
update public.seller_warehouse_stock set quantity=quantity+p_delta where warehouse_id=p_warehouse and variant_id=p_variant and quantity+p_delta>=0;
if not found then raise exception 'Insufficient warehouse stock'; end if;
if p_target is not null then insert into public.seller_warehouse_stock values(p_target,p_variant,-p_delta) on conflict(warehouse_id,variant_id) do update set quantity=public.seller_warehouse_stock.quantity+excluded.quantity; end if;
select sum(quantity) into total_qty from public.seller_warehouse_stock where variant_id=p_variant;
if total_qty>1000000 then raise exception 'Stock limit exceeded'; end if;
update public.product_variants set stock=total_qty where id=p_variant;
perform set_config('ziba.stock_reason','',true);
end $$;
create function public.seller_inventory_settings(p_variant uuid,p_barcode text,p_threshold integer) returns void language plpgsql security definer set search_path='' as $$
begin
if not exists(select 1 from public.product_variants v join public.products p on p.id=v.product_id join public.seller_applications a on a.user_id=p.seller_id where v.id=p_variant and p.seller_id=auth.uid() and a.status='approved') then raise exception 'Product unavailable'; end if;
if length(coalesce(p_barcode,''))>100 then raise exception 'Barcode too long'; end if;
insert into public.seller_stock_settings values(p_variant,auth.uid(),nullif(trim(p_barcode),''),p_threshold) on conflict(variant_id) do update set barcode=excluded.barcode,threshold=excluded.threshold;
end $$;
create function public.seller_create_warehouse(p_name text) returns uuid language plpgsql security definer set search_path='' as $$
declare result uuid;
begin if not exists(select 1 from public.seller_applications where user_id=auth.uid() and status='approved') then raise exception 'Approved seller required'; end if; insert into public.seller_warehouses(seller_id,name,is_main) values(auth.uid(),trim(p_name),not exists(select 1 from public.seller_warehouses where seller_id=auth.uid())) returning id into result; return result; end $$;
alter table public.seller_warehouses enable row level security;
alter table public.seller_warehouse_stock enable row level security;
alter table public.seller_stock_settings enable row level security;
alter table public.seller_stock_history enable row level security;
create policy inventory_warehouses_read on public.seller_warehouses for select to authenticated using(seller_id=auth.uid() or public.is_admin());
create policy inventory_stock_read on public.seller_warehouse_stock for select to authenticated using(exists(select 1 from public.seller_warehouses w where w.id=warehouse_id and (w.seller_id=auth.uid() or public.is_admin())));
create policy inventory_settings_read on public.seller_stock_settings for select to authenticated using(seller_id=auth.uid() or public.is_admin());
create policy inventory_history_read on public.seller_stock_history for select to authenticated using(seller_id=auth.uid() or public.is_admin());
revoke all on public.seller_warehouses,public.seller_warehouse_stock,public.seller_stock_settings,public.seller_stock_history from public,anon,authenticated;
grant select on public.seller_warehouses,public.seller_warehouse_stock,public.seller_stock_settings,public.seller_stock_history to authenticated;
revoke all on function public.inventory_log(),public.inventory_sync(),public.seller_inventory_change(uuid,uuid,integer,text,uuid),public.seller_inventory_settings(uuid,text,integer),public.seller_create_warehouse(text) from public,anon;
grant execute on function public.seller_inventory_change(uuid,uuid,integer,text,uuid),public.seller_inventory_settings(uuid,text,integer),public.seller_create_warehouse(text) to authenticated;


create or replace function public.seller_inventory() returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
if not exists(select 1 from public.seller_applications where user_id=auth.uid() and status='approved') then raise exception 'Approved seller required'; end if;
return jsonb_build_object('warehouses',coalesce((select jsonb_agg(w order by is_main desc,name) from public.seller_warehouses w where seller_id=auth.uid()),'[]'::jsonb),'items',coalesce((select jsonb_agg(jsonb_build_object('id',v.id,'name',coalesce(p.name->>'en',p.name->>'ar',p.name->>'ckb','Product'),'sku',v.sku,'stock',v.stock,'attributes',v.attributes,'barcode',s.barcode,'threshold',coalesce(s.threshold,5),'locations',coalesce((select jsonb_agg(q) from public.seller_warehouse_stock q where q.variant_id=v.id),'[]'::jsonb)) order by p.name,v.sku) from public.product_variants v join public.products p on p.id=v.product_id left join public.seller_stock_settings s on s.variant_id=v.id where p.seller_id=auth.uid()),'[]'::jsonb));
end $$;
revoke all on function public.seller_inventory() from public,anon;
grant execute on function public.seller_inventory() to authenticated;

-- Preserve live inventory when approving edits; stock changes use audited inventory RPCs.
create or replace function public.review_seller_product(p_id uuid,p_approve boolean) returns void language plpgsql security definer set search_path='' as $$
declare s public.seller_product_submissions; pid uuid; v jsonb; m jsonb; vs jsonb; sk text; urls jsonb; pos int:=0;
begin
 if not public.is_admin() then raise exception 'Admin access required'; end if;
 select * into s from public.seller_product_submissions where id=p_id for update;
 if not found or s.status<>'pending' then raise exception 'Submission is no longer pending'; end if;
 if not p_approve then update public.seller_product_submissions set status='rejected',updated_at=now() where id=p_id; return; end if;
 if not exists(select 1 from public.seller_applications where user_id=s.seller_id and status='approved') then raise exception 'Seller is no longer approved'; end if;
 if s.category_id is null or not exists(select 1 from public.categories where id=s.category_id and active) or s.photo_path is null then raise exception 'Category and product photo required'; end if;
 if nullif(s.details->>'expiry_date','') is not null and (s.details->>'expiry_date')::date<current_date then raise exception 'Product has expired'; end if;
 select coalesce(jsonb_agg('https://jtazrroeztbjuximnjaw.supabase.co/storage/v1/object/public/seller-product-videos/'||(x->>'path')),'[]') into urls from jsonb_array_elements(s.media) x where x->>'kind'='video';
 pid:=s.product_id;
 if pid is null then
 insert into public.products(seller_id,slug,category_id,name,description,image_url,specifications,video_urls,active) values(s.seller_id,'seller-'||p_id,s.category_id,jsonb_build_object('en',s.name),jsonb_build_object('en',s.description),'https://jtazrroeztbjuximnjaw.supabase.co/storage/v1/object/public/seller-product-photos/'||s.photo_path,s.details,urls,true) returning id into pid;
 else
 update public.products set category_id=s.category_id,name=jsonb_build_object('en',s.name),description=jsonb_build_object('en',s.description),image_url='https://jtazrroeztbjuximnjaw.supabase.co/storage/v1/object/public/seller-product-photos/'||s.photo_path,specifications=s.details,video_urls=urls,active=true where id=pid and seller_id=s.seller_id;
 end if;
 vs:=s.variants;
 if jsonb_array_length(vs)=0 then vs:=jsonb_build_array(jsonb_build_object('sku','default','price',s.price,'original_price',s.original_price,'stock',s.stock,'attributes',jsonb_strip_nulls(jsonb_build_object('colour',nullif(s.details->>'colour',''),'size',nullif(s.details->>'size',''),'sku',nullif(s.details->>'sku',''))))); end if;
 update public.product_variants set active=false where product_id=pid;
 for v in select value from jsonb_array_elements(vs) loop
 sk:=case when v->>'sku'='default' then 'seller-'||p_id else 'seller-'||p_id||'-'||(v->>'sku') end;
 insert into public.product_variants(product_id,sku,price,original_price,stock,attributes,active) values(pid,sk,(v->>'price')::bigint,nullif(v->>'original_price','')::bigint,(v->>'stock')::int,coalesce(v->'attributes','{}'),true)
 on conflict(sku) do update set price=excluded.price,original_price=excluded.original_price,attributes=excluded.attributes,active=true where public.product_variants.product_id=pid;
 end loop;
 delete from public.product_images where product_id=pid;
 for m in select value from jsonb_array_elements(s.media) loop
 if m->>'kind'='image' then insert into public.product_images(product_id,url,position) values(pid,'https://jtazrroeztbjuximnjaw.supabase.co/storage/v1/object/public/seller-product-photos/'||(m->>'path'),pos); pos:=pos+1; end if;
 end loop;
 update public.seller_product_submissions set product_id=pid,status='approved',updated_at=now() where id=p_id;
end $$;

commit;

