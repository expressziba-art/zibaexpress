begin;
do $$
declare buyer uuid:=gen_random_uuid(); outsider uuid:=gen_random_uuid(); seller uuid:=gen_random_uuid(); oid uuid; pid uuid; variant uuid; item uuid; package uuid; result jsonb;
begin
 insert into auth.users(id,phone,phone_confirmed_at) select x,'+9640000000000',now() from unnest(array[buyer,outsider,seller]) x;
 insert into public.seller_applications(user_id,store_name,contact_name,phone,city,status) values(seller,'Review shop','Test owner','07500000000','Erbil','approved');
 insert into public.orders(user_id,idempotency_key,request,address,subtotal,discount,delivery_fee) values(buyer,gen_random_uuid(),'{}','{}',100,0,0) returning id into oid;
 insert into public.products(seller_id,slug,name,active) values(seller,seller::text,'{"en":"Item"}',true) returning id into pid;
 insert into public.product_variants(product_id,sku,price,stock) values(pid,seller::text,100,3) returning id into variant;
 insert into public.order_items(order_id,variant_id,name,attributes,unit_price,quantity) values(oid,variant,'{"en":"Item"}','{}',100,1) returning id,package_id into item,package;
 insert into public.order_packages(order_id,store_name) values(oid,'Second shop');
 perform set_config('request.jwt.claim.sub',buyer::text,true);
 begin perform public.submit_item_review(item,5,'Early'); raise exception 'Premature review accepted'; exception when others then if sqlerrm<>'A delivered purchase is required' then raise; end if; end;
 update public.order_packages set received_at=now(),stage='delivered' where id=package;
 perform set_config('request.jwt.claim.sub',outsider::text,true);
 begin perform public.submit_item_review(item,5,'Not mine'); raise exception 'Foreign purchase accepted'; exception when others then if sqlerrm<>'A delivered purchase is required' then raise; end if; end;
 perform set_config('request.jwt.claim.sub',buyer::text,true);
 assert public.submit_item_review(item,4,'As described')='pending';
 assert public.submit_item_review(item,5,'Duplicate')='existing';
 assert (public.read_item_reviews(pid)->>'count')::int=0;
 update public.reviews set approved=true where product_id=pid;
 result:=public.read_item_reviews(pid);
 assert (result->>'count')::int=1 and (result->>'average')::numeric=4 and result->'items'->0->>'body'='As described';
end $$;
rollback;
