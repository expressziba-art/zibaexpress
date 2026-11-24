begin;
do $$
declare seller uuid:=gen_random_uuid(); buyer uuid:=gen_random_uuid(); product uuid; variant uuid; ord uuid;
begin
 insert into auth.users(id,phone,phone_confirmed_at) values(seller,'+9640000000000',now()),(buyer,'+9640000000001',now());
 insert into public.seller_applications(user_id,store_name,contact_name,phone,city,status) values(seller,'Holiday test','Test','07500000000','Erbil','approved');
 insert into public.products(seller_id,slug,name) values(seller,seller::text,'{"en":"Test"}') returning id into product;
 insert into public.product_variants(product_id,sku,price,stock) values(product,seller::text,100,5) returning id into variant;
 insert into public.orders(user_id,idempotency_key,request,address,subtotal,discount,delivery_fee) values(buyer,gen_random_uuid(),'{}','{}',100,0,0) returning id into ord;
 perform set_config('test.uid',seller::text,true);
 perform public.save_seller_store_settings('About','','','Private pickup address','09:00–17:00 Iraq',true);
 assert (select holiday_mode from public.public_shops where id=seller);
 assert not exists(select from information_schema.columns where table_schema='public' and table_name='public_shops' and column_name='pickup_address');
 begin
 insert into public.order_items(order_id,variant_id,name,attributes,unit_price,quantity) values(ord,variant,'{"en":"Test"}','{}',100,1);
 raise exception 'Holiday checkout accepted';
 exception when others then if sqlerrm<>'This store is temporarily unavailable for new orders' then raise;end if;
 end;
 perform set_config('test.uid',buyer::text,true);
 begin
 perform public.save_seller_store_settings('Hijack','','','','',false);
 raise exception 'Non-seller changed settings';
 exception when others then if sqlerrm<>'Approved seller required' then raise;end if;
 end;
 perform set_config('test.uid',seller::text,true);
 perform public.save_seller_store_settings('About','','','Private pickup address','09:00–17:00 Iraq',false);
 insert into public.order_items(order_id,variant_id,name,attributes,unit_price,quantity) values(ord,variant,'{"en":"Test"}','{}',100,1);
 assert exists(select from public.order_items where order_id=ord);
end $$;
rollback;

