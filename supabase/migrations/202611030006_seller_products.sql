begin;
create table public.seller_product_submissions (
  id uuid primary key default gen_random_uuid(),
  seller_id uuid not null default auth.uid() references public.seller_applications(user_id),
  name text not null check (char_length(btrim(name)) between 2 and 120),
  description text not null check (char_length(description) <= 2000),
  category_id uuid not null references public.categories(id),
  price bigint not null check (price between 1 and 1000000000),
  stock integer not null check (stock between 1 and 1000000),
  photo_path text not null unique check (photo_path ~ '^[a-f0-9-]{36}/[a-zA-Z0-9_-]+\.(jpg|png|webp)$'),
  status text not null default 'pending' check (status in ('pending','approved','rejected')),
  product_id uuid references public.products(id) on delete set null,
  created_at timestamptz not null default now()
);
alter table public.seller_product_submissions enable row level security;
revoke all on public.seller_product_submissions from public, anon, authenticated;
grant select on public.seller_product_submissions to authenticated;
grant insert (name,description,category_id,price,stock,photo_path) on public.seller_product_submissions to authenticated;
create policy submission_read on public.seller_product_submissions for select to authenticated
  using (seller_id = auth.uid() or public.is_admin());
create policy submission_insert on public.seller_product_submissions for insert to authenticated
  with check (seller_id = auth.uid() and split_part(photo_path,'/',1) = auth.uid()::text
    and exists (select 1 from public.seller_applications where user_id=auth.uid() and status='approved')
    and exists (select 1 from public.categories where id=category_id and active));

insert into storage.buckets (id,name,public,file_size_limit,allowed_mime_types)
values ('seller-product-photos','seller-product-photos',true,5242880,array['image/jpeg','image/png','image/webp']);
create policy seller_product_photo_upload on storage.objects for insert to authenticated
  with check (bucket_id='seller-product-photos' and split_part(name,'/',1)=auth.uid()::text
    and exists (select 1 from public.seller_applications where user_id=auth.uid() and status='approved'));

create function public.review_seller_product(p_id uuid,p_approve boolean)
returns void language plpgsql security definer set search_path='' as $$
declare submission public.seller_product_submissions; new_product uuid;
begin
  if not public.is_admin() then raise exception 'Admin access required'; end if;
  select * into submission from public.seller_product_submissions where id=p_id for update;
  if not found or submission.status <> 'pending' then raise exception 'Submission is no longer pending'; end if;
  if not p_approve then
    update public.seller_product_submissions set status='rejected' where id=p_id;
    return;
  end if;
  perform 1 from public.seller_applications where user_id=submission.seller_id and status='approved' for update;
  if not found then raise exception 'Seller is no longer approved'; end if;
  if not exists (select 1 from public.categories where id=submission.category_id and active) then
    raise exception 'Category is no longer active';
  end if;
  if not exists (select 1 from storage.objects where bucket_id='seller-product-photos' and name=submission.photo_path) then
    raise exception 'Product photo is missing';
  end if;
  insert into public.products (seller_id,slug,category_id,name,description,image_url,active)
    values (submission.seller_id,'seller-'||p_id,submission.category_id,
      jsonb_build_object('en',submission.name),jsonb_build_object('en',submission.description),
      'https://jtazrroeztbjuximnjaw.supabase.co/storage/v1/object/public/seller-product-photos/'||submission.photo_path,true)
    returning id into new_product;
  insert into public.product_variants(product_id,sku,price,stock)
    values (new_product,'seller-'||p_id,submission.price,submission.stock);
  update public.seller_product_submissions set status='approved',product_id=new_product where id=p_id;
end $$;
revoke all on function public.review_seller_product(uuid,boolean) from public,anon;
grant execute on function public.review_seller_product(uuid,boolean) to authenticated;
commit;
