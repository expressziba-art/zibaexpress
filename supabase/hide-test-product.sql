-- Hide only the fictional checkout test product and test category.
-- Existing orders and their item/address snapshots remain unchanged.
begin;
update public.products
set active = false, featured = false
where slug = 'checkout-test-item';
update public.categories
set active = false
where slug = 'checkout-test'
  and not exists (
    select 1 from public.products p
    where p.category_id = public.categories.id and p.active
  );
commit;
