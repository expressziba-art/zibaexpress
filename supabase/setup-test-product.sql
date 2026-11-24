-- Fictional product for checkout testing only. Does not change existing products or delivery fees.
begin;
insert into public.categories(slug,name) values ('checkout-test','{"en":"Test products","ar":"منتجات تجريبية","ckb":"کاڵای تاقیکردنەوە"}') on conflict(slug) do nothing;
insert into public.products(category_id,slug,name,description,active)
select id,'checkout-test-item','{"en":"TEST ONLY - Sample item","ar":"للتجربة فقط - منتج تجريبي","ckb":"تەنها بۆ تاقیکردنەوە - کاڵای نموونە"}',
'{"en":"Fictional item for testing checkout. No real delivery."}',true from public.categories where slug='checkout-test'
on conflict(slug) do nothing;
insert into public.product_variants(product_id,sku,price,stock)
select id,'ZIBA-CHECKOUT-TEST',1000,10 from public.products where slug='checkout-test-item'
on conflict(sku) do nothing;
commit;
