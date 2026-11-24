begin;
do $$
declare seller uuid:=gen_random_uuid(); buyer uuid:=gen_random_uuid(); stranger uuid:=gen_random_uuid(); product uuid; q uuid;
begin
 insert into auth.users(id) values(seller),(buyer),(stranger);
 insert into public.seller_applications(user_id,store_name,contact_name,phone,city,status) values(seller,'Inbox test','Owner','07500000000','Erbil','approved');
 insert into public.products(seller_id,slug,name,active) values(seller,seller::text,'{"en":"Camera"}',true) returning id into product;
 perform set_config('test.uid',buyer::text,true);
 q:=public.ask_buyer_question(product,'product','Does it work?');
 perform set_config('test.uid',stranger::text,true);
 perform public.read_seller_questions(array[q]);
 assert (select seller_read_at is null from public.buyer_questions where id=q);
 begin
 perform public.answer_seller_question(q,'Forged reply',null);
 raise exception 'Unauthorized reply accepted';
 exception when others then if sqlerrm<>'Question unavailable or already answered' then raise;end if;
 end;
 perform set_config('test.uid',seller::text,true);
 perform public.read_seller_questions(array[q]);
 assert (select seller_read_at is not null from public.buyer_questions where id=q);
 begin
 perform public.answer_seller_question(q,'Photo','wrong/path.jpg');
 raise exception 'Invalid photo accepted';
 exception when others then if sqlerrm<>'Invalid attachment' then raise;end if;
 end;
 insert into storage.objects(bucket_id,name) values('conversation-photos',q::text||'/'||seller::text||'/test.jpg');
 perform public.answer_seller_question(q,'Yes it works',q::text||'/'||seller::text||'/test.jpg');
 assert (select answer='Yes it works' and answer_image is not null from public.buyer_questions where id=q);
 begin
 perform public.answer_seller_question(q,'Duplicate',null);
 raise exception 'Duplicate reply accepted';
 exception when others then if sqlerrm<>'Question unavailable or already answered' then raise;end if;
 end;
end $$;
rollback;
