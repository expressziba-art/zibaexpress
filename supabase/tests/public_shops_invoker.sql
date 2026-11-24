begin;
insert into auth.users(id) values ('10000000-0000-4000-8000-000000000000');
insert into public.seller_applications(user_id,store_name,contact_name,phone,city,status)
values('10000000-0000-4000-8000-000000000000','Directory fixture','Private contact','07500000000','Erbil','pending');
set local role anon;
do $$ begin
 assert not exists(select from public.public_shops where store_name='Directory fixture');
 assert not has_column_privilege(current_user,'public.seller_applications','phone','select');
 assert not has_table_privilege(current_user,'public.shop_directory','update');
end $$;
reset role;
update public.seller_applications set status='approved' where store_name='Directory fixture';
set local role anon;
do $$ begin assert exists(select from public.public_shops where store_name='Directory fixture'); end $$;
reset role;
update public.seller_applications set shop_description='Updated' where store_name='Directory fixture';
set local role authenticated;
do $$ begin assert exists(select from public.public_shops where store_name='Directory fixture' and shop_description='Updated'); end $$;
reset role;
update public.seller_applications set status='suspended' where store_name='Directory fixture';
set local role authenticated;
do $$ begin assert not exists(select from public.public_shops where store_name='Directory fixture'); end $$;
reset role;
rollback;
