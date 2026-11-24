begin;
do $$
declare seller uuid:=gen_random_uuid(); buyer uuid:=gen_random_uuid(); product uuid; variant uuid; zone uuid; address uuid; key uuid:=gen_random_uuid(); lines jsonb; first_order jsonb; repeat_order jsonb; totals record; withdrawal uuid; withdrawal_key uuid:=gen_random_uuid();
begin
 insert into auth.users(id,phone,phone_confirmed_at) values(seller,'+9640000000000',now()),(buyer,'+9640000000001',now());
 insert into public.seller_applications(user_id,store_name,contact_name,phone,city,status) values(seller,'Stock test','Test','07500000000','Erbil','approved');
 insert into public.products(seller_id,slug,name,active) values(seller,seller::text,'{"en":"Last item"}',true) returning id into product;
 insert into public.product_variants(product_id,sku,price,stock) values(product,seller::text,101,1) returning id into variant;
 insert into public.delivery_zones(governorate,city,fee) values(seller::text,'Test',0) returning id into zone;
 insert into public.addresses(user_id,full_name,phone,zone_id,neighborhood,street) values(buyer,'Test buyer','+9640000000001',zone,'Test','Test street') returning id into address;
 perform set_config('test.uid',buyer::text,true);
 lines:=jsonb_build_array(jsonb_build_object('variant_id',variant,'quantity',1));
 first_order:=public.checkout(key,address,lines);
 repeat_order:=public.checkout(key,address,lines);
 assert first_order=repeat_order;
 assert (select stock=0 from public.product_variants where id=variant);
 begin
 perform public.checkout(gen_random_uuid(),address,lines);
 raise exception 'Oversold last unit';
 exception when others then if sqlerrm not like 'Insufficient stock%' then raise;end if;
 end;
 select * into totals from public.wallet_order_amounts((first_order->>'id')::uuid);
 assert totals.gross=101 and totals.discount=0 and totals.net=101 and totals.commission=0 and totals.shipping=0;
 update public.seller_wallet_settings set commission_bps=500,shipping_fee=10 where id;
 select * into totals from public.wallet_order_amounts((first_order->>'id')::uuid);
 assert totals.net=101; -- later commission changes cannot rewrite the original order
 assert public.wallet_available(seller)=0; -- unfulfilled sales are not withdrawable
 -- Exercise credit uniqueness and withdrawal reservation using a test-only settled ledger.
 insert into public.seller_wallet_ledger(seller_id,order_id,kind,gross,discount,commission,shipping) values(seller,(first_order->>'id')::uuid,'settlement',101,0,0,0);
 begin
 insert into public.seller_wallet_ledger(seller_id,order_id,kind,gross,discount,commission,shipping) values(seller,(first_order->>'id')::uuid,'settlement',101,0,0,0);
 raise exception 'Duplicate settlement accepted';
 exception when unique_violation then null;
 end;
 perform set_config('test.uid',seller::text,true);
 withdrawal:=public.seller_request_withdrawal(100,'Test destination',withdrawal_key);
 assert withdrawal=public.seller_request_withdrawal(100,'Test destination',withdrawal_key);
 assert public.wallet_available(seller)=1;
 begin
 perform public.seller_request_withdrawal(2,'Test destination',gen_random_uuid());
 raise exception 'Withdrawal exceeded funds';
 exception when others then if sqlerrm<>'Amount exceeds available funds' then raise;end if;
 end;
end $$;
rollback;
