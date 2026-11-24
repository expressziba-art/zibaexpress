begin;
do $$
declare buyer uuid:=gen_random_uuid(); admin_id uuid:=gen_random_uuid(); a uuid:=gen_random_uuid(); b uuid:=gen_random_uuid(); seller uuid; oid uuid; pid uuid; vid uuid; k uuid; first_pkg uuid; driver uuid; req jsonb;
begin
insert into auth.users(id,phone,phone_confirmed_at) select x,'+9640000000000',now() from unnest(array[buyer,admin_id,a,b]) x;
insert into public.user_roles values(admin_id,'admin') on conflict(user_id) do update set role='admin';
insert into public.delivery_drivers(name,phone) values('Test courier','07500000000') returning id into driver;
insert into public.orders(user_id,idempotency_key,request,address,subtotal,discount,delivery_fee) values(buyer,gen_random_uuid(),'{}','{}',200,0,0) returning id into oid;
foreach seller in array array[a,b] loop
insert into public.seller_applications(user_id,store_name,contact_name,phone,city,status) values(seller,'Test shop','Test owner','07500000000','Erbil','approved');
insert into public.products(seller_id,slug,name) values(seller,seller::text,'{"en":"Item"}') returning id into pid;
insert into public.product_variants(product_id,sku,price,stock) values(pid,seller::text,100,3) returning id into vid;
insert into public.order_items(order_id,variant_id,name,attributes,unit_price,quantity) values(oid,vid,'{"en":"Item"}','{}',100,1);
end loop;
foreach seller in array array[a,b] loop
perform set_config('request.jwt.claim.sub',seller::text,true);
perform public.seller_order_action(oid,'accept');perform public.seller_order_action(oid,'prepare');
perform public.seller_request_pickup(oid,1,1,'Test street 123','');
perform public.seller_orders('all','',0,oid);
perform set_config('request.jwt.claim.sub',admin_id::text,true);
perform public.admin_manage_pickup(oid,seller,'schedule',driver,now()+interval '1 hour','');
perform public.admin_manage_pickup(oid,seller,'collect');
select id into strict k from public.order_packages where order_id=oid and seller_id=seller;
perform public.admin_package_stage(k,'out_for_delivery');perform public.admin_package_stage(k,'delivered');
if seller=a then
first_pkg:=k;
assert (select stage='placed' from public.order_packages where order_id=oid and seller_id=b);
update public.order_packages set received_at=now()-interval '25 hours' where id=k;
perform set_config('request.jwt.claim.sub',buyer::text,true);
begin perform public.request_package_return(k,'test');raise exception 'accepted expired return';exception when others then if sqlerrm<>'Return window expired' then raise;end if;end;
else
assert (select status='delivered' from public.orders where id=oid);
perform set_config('request.jwt.claim.sub',buyer::text,true);
req:=public.request_package_return(k,'test');assert req=public.request_package_return(k,'again');
perform set_config('request.jwt.claim.sub',admin_id::text,true);
perform public.manage_return((req->>'id')::uuid,'approved','');
perform public.manage_return((req->>'id')::uuid,'received','');
perform public.manage_return((req->>'id')::uuid,'refunded','');
assert (select stock=3 from public.product_variants where sku=a::text);
assert (select stock=4 from public.product_variants where sku=b::text);
end if;
end loop;
end $$;

rollback;
