begin;
alter table public.seller_product_submissions
 add column if not exists details jsonb not null default '{}',
 add column if not exists media jsonb not null default '[]',
 add column if not exists variants jsonb not null default '[]',
 add column if not exists original_price bigint,
 add column if not exists updated_at timestamptz not null default now();
alter table public.seller_product_submissions alter column category_id drop not null;
alter table public.seller_product_submissions alter column photo_path drop not null;
alter table public.seller_product_submissions drop constraint if exists seller_product_submissions_status_check;
alter table public.seller_product_submissions add constraint seller_product_submissions_status_check check(status in ('draft','pending','approved','rejected','archived','deleted'));
alter table public.seller_product_submissions drop constraint if exists seller_product_submissions_stock_check;
alter table public.seller_product_submissions add constraint seller_product_submissions_stock_check check(stock between 0 and 1000000);
update public.seller_product_submissions set media=jsonb_build_array(jsonb_build_object('kind','image','path',photo_path)) where photo_path is not null and media='[]';
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types) values('seller-product-videos','seller-product-videos',true,26214400,array['video/mp4','video/webm']) on conflict(id) do nothing;
create policy seller_video_upload on storage.objects for insert to authenticated with check(bucket_id='seller-product-videos' and split_part(name,'/',1)=auth.uid()::text and exists(select 1 from public.seller_applications where user_id=auth.uid() and status='approved'));

create or replace function public.seller_save_product(p_id uuid,p_data jsonb,p_submit boolean default false) returns uuid language plpgsql security definer set search_path='' as $$
#variable_conflict use_variable
declare u uuid:=auth.uid(); r public.seller_product_submissions; n text; cat uuid; price bigint; stock int; orig bigint; m jsonb; v jsonb; attrs jsonb; media jsonb; variants jsonb; photo text; new_id uuid; seen text[]:='{}'; sku text;
begin
 if not exists(select 1 from public.seller_applications where user_id=u and status='approved') then raise exception 'Approved seller required'; end if;
 if p_id is not null then select * into r from public.seller_product_submissions where id=p_id and seller_id=u for update; if not found or r.status='deleted' then raise exception 'Product unavailable'; end if; end if;
 n:=btrim(coalesce(p_data->>'name','')); if length(n)<2 or length(n)>120 then raise exception 'Name must be 2–120 characters'; end if;
 if length(coalesce(p_data->>'description',''))>2000 then raise exception 'Description too long'; end if;
 cat:=nullif(p_data->>'category_id','')::uuid;
 if cat is not null and not exists(select 1 from public.categories where id=cat and active) then raise exception 'Choose an active category'; end if;
 price:=coalesce(nullif(p_data->>'price','')::bigint,1); stock:=coalesce(nullif(p_data->>'stock','')::int,0); orig:=nullif(p_data->>'original_price','')::bigint;
 if price not between 1 and 1000000000 or stock not between 0 and 1000000 or (orig is not null and (orig<=price or orig>1000000000)) then raise exception 'Check selling price, earlier price and stock'; end if;
 attrs:=coalesce(p_data->'details','{}'); if jsonb_typeof(attrs)<>'object' or octet_length(attrs::text)>10000 then raise exception 'Invalid optional details'; end if;
 if nullif(attrs->>'expiry_date','') is not null and (attrs->>'expiry_date')::date<current_date and p_submit then raise exception 'Expiry date must not be in the past'; end if;
 media:=coalesce(p_data->'media','[]'); variants:=coalesce(p_data->'variants','[]');
 if jsonb_typeof(media)<>'array' or jsonb_array_length(media)>15 or jsonb_typeof(variants)<>'array' or jsonb_array_length(variants)>100 then raise exception 'Too many media files or variants'; end if;
 for m in select value from jsonb_array_elements(media) loop
  if m->>'kind' not in ('image','video') or m->>'kind' is null or split_part(coalesce(m->>'path',''),'/',1)<>u::text or not exists(select 1 from storage.objects where bucket_id=case m->>'kind' when 'image' then 'seller-product-photos' else 'seller-product-videos' end and name=m->>'path') then raise exception 'Invalid or missing uploaded media'; end if;
  if photo is null and m->>'kind'='image' then photo:=m->>'path'; end if;
 end loop;
 if p_submit and (cat is null or photo is null or length(btrim(coalesce(p_data->>'description','')))<2) then raise exception 'Category, description and a photo are required before submitting'; end if;
 for v in select value from jsonb_array_elements(variants) loop
  sku:=btrim(coalesce(v->>'sku',''));
  if sku='' or length(sku)>60 or sku=any(seen) then raise exception 'Every variant needs a unique SKU (up to 60 characters)'; end if; seen:=array_append(seen,sku);
  if coalesce((v->>'price')::bigint,0) not between 1 and 1000000000 or coalesce((v->>'stock')::int,-1) not between 0 and 1000000 then raise exception 'Check variant prices and stock'; end if;
  if nullif(v->>'original_price','') is not null and ((v->>'original_price')::bigint<=(v->>'price')::bigint or (v->>'original_price')::bigint>1000000000) then raise exception 'Variant earlier price must exceed its selling price'; end if;
  if jsonb_typeof(coalesce(v->'attributes','{}'))<>'object' or octet_length(v::text)>2000 then raise exception 'Invalid variant options'; end if;
 end loop;
 if jsonb_array_length(variants)>0 then select min((x->>'price')::bigint),sum((x->>'stock')::int) into price,stock from jsonb_array_elements(variants) x; orig:=null; end if;
 if p_id is null then
 insert into public.seller_product_submissions(seller_id,name,description,category_id,price,original_price,stock,photo_path,details,media,variants,status) values(u,n,coalesce(p_data->>'description',''),cat,price,orig,stock,photo,attrs,media,variants,case when p_submit then 'pending' else 'draft' end) returning id into new_id;
 else
 update public.seller_product_submissions set name=n,description=coalesce(p_data->>'description',''),category_id=cat,price=price,original_price=orig,stock=stock,photo_path=photo,details=attrs,media=media,variants=variants,status=case when p_submit then 'pending' else 'draft' end,updated_at=now() where id=p_id;
 new_id:=p_id;
 end if; return new_id;
end $$;
-- Resolve variable names explicitly in updates.
alter table public.seller_product_submissions drop constraint if exists seller_product_submissions_photo_path_key;
revoke insert on public.seller_product_submissions from authenticated;
revoke insert(name,description,category_id,price,stock,photo_path) on public.seller_product_submissions from authenticated;
alter table public.products add column if not exists video_urls jsonb not null default '[]';
create or replace function public.seller_product_action(p_ids uuid[],p_action text) returns void language plpgsql security definer set search_path='' as $$
declare r public.seller_product_submissions;
begin
 if cardinality(p_ids) not between 1 and 100 or p_action not in ('archive','delete','restore') then raise exception 'Invalid action'; end if;
 if not exists(select 1 from public.seller_applications where user_id=auth.uid() and status='approved') then raise exception 'Approved seller required'; end if;
 if (select count(*) from public.seller_product_submissions where id=any(p_ids) and seller_id=auth.uid())<>cardinality(p_ids) then raise exception 'Product unavailable'; end if;
 for r in select * from public.seller_product_submissions where id=any(p_ids) and seller_id=auth.uid() for update loop
  update public.seller_product_submissions set status=case p_action when 'archive' then 'archived' when 'delete' then 'deleted' else 'draft' end,updated_at=now() where id=r.id;
  if r.product_id is not null then update public.products set active=false where id=r.product_id; end if;
 end loop;
end $$;
create or replace function public.seller_bulk_product_update(p_ids uuid[],p_percent int default null,p_category uuid default null) returns void language plpgsql security definer set search_path='' as $$
declare r public.seller_product_submissions; d jsonb; vv jsonb;
begin
 if cardinality(p_ids) not between 1 and 100 or (p_percent is null and p_category is null) or (p_percent is not null and p_percent not between 0 and 70) then raise exception 'Select a category or discount from 0 to 70'; end if;
 if (select count(*) from public.seller_product_submissions where id=any(p_ids) and seller_id=auth.uid() and status not in ('deleted','archived'))<>cardinality(p_ids) then raise exception 'Select available products only'; end if;
 for r in select * from public.seller_product_submissions where id=any(p_ids) and seller_id=auth.uid() for update loop
  d:=to_jsonb(r);
  if p_category is not null then d:=jsonb_set(d,'{category_id}',to_jsonb(p_category)); end if;
  if p_percent is not null then
   d:=d||jsonb_build_object('price',greatest(1,round(coalesce(r.original_price,r.price)*(100-p_percent)/100.0)),'original_price',case when p_percent>0 then coalesce(r.original_price,r.price) else null end);
   select coalesce(jsonb_agg(v||jsonb_build_object('price',greatest(1,round(coalesce((v->>'original_price')::bigint,(v->>'price')::bigint)*(100-p_percent)/100.0)),'original_price',case when p_percent>0 then coalesce((v->>'original_price')::bigint,(v->>'price')::bigint) else null end)),'[]') into vv from jsonb_array_elements(r.variants) v;
   d:=jsonb_set(d,'{variants}',vv);
  end if;
  perform public.seller_save_product(r.id,d,false);
 end loop;
end $$;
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
 on conflict(sku) do update set price=excluded.price,original_price=excluded.original_price,stock=excluded.stock,attributes=excluded.attributes,active=true where public.product_variants.product_id=pid;
 end loop;
 delete from public.product_images where product_id=pid;
 for m in select value from jsonb_array_elements(s.media) loop
 if m->>'kind'='image' then insert into public.product_images(product_id,url,position) values(pid,'https://jtazrroeztbjuximnjaw.supabase.co/storage/v1/object/public/seller-product-photos/'||(m->>'path'),pos); pos:=pos+1; end if;
 end loop;
 update public.seller_product_submissions set product_id=pid,status='approved',updated_at=now() where id=p_id;
end $$;
revoke all on function public.seller_save_product(uuid,jsonb,boolean),public.seller_product_action(uuid[],text),public.seller_bulk_product_update(uuid[],int,uuid) from public,anon;
grant execute on function public.seller_save_product(uuid,jsonb,boolean),public.seller_product_action(uuid[],text),public.seller_bulk_product_update(uuid[],int,uuid) to authenticated;
commit;
