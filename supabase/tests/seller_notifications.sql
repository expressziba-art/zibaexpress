begin;
do $$
declare seller uuid:=gen_random_uuid(); stranger uuid:=gen_random_uuid(); buyer uuid:=gen_random_uuid();
 product uuid; ord uuid; note uuid; question uuid;
begin
 insert into auth.users(id,phone,phone_confirmed_at) select x,'+9640000000000',now() from unnest(array[seller,stranger,buyer]) x;
 insert into public.seller_applications(user_id,store_name,contact_name,phone,city,status)
 values(seller,'Test store','Owner','07500000000','Erbil','approved');
 insert into public.products(seller_id,slug,name,active) values(seller,seller::text,'{"en":"Item"}',true) returning id into product;
 insert into public.orders(user_id,idempotency_key,request,address,subtotal,discount,delivery_fee)
 values(buyer,gen_random_uuid(),'{}','{}',100,0,0) returning id into ord;
 insert into public.seller_order_management(order_id,seller_id) values(ord,seller);
 select id into strict note from public.seller_notifications where target_id=ord and title='New order';
 update public.seller_order_management set updated_at=now() where order_id=ord;
 assert (select count(*)=1 from public.seller_notifications where target_id=ord);
 update public.orders set status='confirmed' where id=ord;
 assert exists(select from public.seller_notifications where target_id=ord and title='Order updated');
 perform set_config('test.uid',buyer::text,true);
 question:=public.ask_buyer_question(product,'product','Does this include a cable?');
 assert exists(select from public.seller_notifications where target_id=public.open_product_conversation(null,question) and seller_id=seller);
 set local role authenticated;
 perform set_config('test.uid',stranger::text,true);
 assert not exists(select from public.seller_notifications where id=note);
 perform public.read_seller_notification(note);
 perform set_config('test.uid',seller::text,true);
 assert exists(select from public.seller_notifications where id=note and read_at is null);
 perform public.read_seller_notification(note);
 assert exists(select from public.seller_notifications where id=note and read_at is not null);
 begin
   insert into public.seller_notifications(seller_id,kind,target_id,title) values(seller,'order',ord,'Forged');
   raise exception 'Seller could forge a notification';
 exception when insufficient_privilege then null;
 end;
 reset role;
end $$;
rollback;
