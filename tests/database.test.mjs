import {test,before,after} from 'node:test';
import assert from 'node:assert/strict';
import {readFile} from 'node:fs/promises';
import {PGlite} from '@electric-sql/pglite';
import {pg_trgm} from '@electric-sql/pglite/contrib/pg_trgm';
let db;
const alice='40000000-0000-4000-8000-000000000001',bob='40000000-0000-4000-8000-000000000002',admin='40000000-0000-4000-8000-000000000003';
const variant='30000000-0000-4000-8000-000000000001';
let address,order;
async function asUser(id,role='authenticated'){await db.exec(`reset role; select set_config('request.jwt.claim.sub','${id}',false); set role ${role};`);}
async function scalar(sql,params=[]){return (await db.query(sql,params)).rows[0].v;}
async function checkout(key,qty=1,vid=variant,coupon=null){return scalar('select public.checkout($1,$2,$3::jsonb,$4) as v',[key,address,JSON.stringify([{variant_id:vid,quantity:qty}]),coupon]);}
before(async()=>{
 db=new PGlite({extensions:{pg_trgm}});
 // Supabase-owned schemas are represented minimally; all application SQL is unmodified.
 await db.exec(`create role anon; create role authenticated; create schema auth; create schema storage; create schema extensions;
 create table auth.users(id uuid primary key); create function auth.uid() returns uuid language sql stable as $$ select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid $$;
 grant usage on schema public,auth,storage,extensions to anon,authenticated;
 create table storage.buckets(id text primary key,name text,public boolean,file_size_limit bigint,allowed_mime_types text[]);
 create table storage.objects(id uuid primary key default gen_random_uuid(),bucket_id text);alter table storage.objects enable row level security;
 grant select,insert,update,delete on storage.objects to authenticated;grant select on storage.objects to anon;`);
 await db.exec(await readFile(new URL('../supabase/migrations/202610290001_core.sql',import.meta.url),'utf8'));
 await db.exec(await readFile(new URL('../supabase/migrations/202610290002_customer_accounts.sql',import.meta.url),'utf8'));
 await db.exec(await readFile(new URL('../supabase/migrations/202610310001_checkout_review.sql',import.meta.url),'utf8'));
 await db.exec(await readFile(new URL('../supabase/migrations/202610310002_customer_returns.sql',import.meta.url),'utf8'));
 await db.exec(await readFile(new URL('../supabase/migrations/202611010001_order_notifications.sql',import.meta.url),'utf8'));
 await db.exec(await readFile(new URL('../supabase/migrations/202611010002_push_delivery.sql',import.meta.url),'utf8'));
 await db.exec(await readFile(new URL('../supabase/migrations/202611010003_banner_styles.sql',import.meta.url),'utf8'));
 await db.exec(await readFile(new URL('../supabase/migrations/202611010004_customer_cancellation.sql',import.meta.url),'utf8'));
 await db.exec(await readFile(new URL('../supabase/migrations/202611010005_return_management.sql',import.meta.url),'utf8'));
 await db.exec(await readFile(new URL('../supabase/migrations/202611020001_delivery_management.sql',import.meta.url),'utf8'));
 await db.exec(await readFile(new URL('../supabase/migrations/202611020002_catalog_search.sql',import.meta.url),'utf8'));
 await db.exec(await readFile(new URL('../supabase/migrations/202611020003_customer_offers.sql',import.meta.url),'utf8'));
 await db.exec(await readFile(new URL('../supabase/migrations/202611020004_coupon_limits.sql',import.meta.url),'utf8'));
 await db.exec(await readFile(new URL('../supabase/migrations/202611030001_campaign_deletion.sql',import.meta.url),'utf8'));
 await db.exec(await readFile(new URL('../supabase/migrations/202611030002_banner_studio.sql',import.meta.url),'utf8'));
 await db.exec(await readFile(new URL('../supabase/migrations/202611030003_customer_order_history.sql',import.meta.url),'utf8'));
 await db.exec(await readFile(new URL('../supabase/seed.sql',import.meta.url),'utf8'));
 await db.exec(`insert into auth.users(id) values('${alice}'),('${bob}'),('${admin}');insert into public.user_roles values('${admin}','admin');`);
 address=await scalar(`insert into public.addresses(user_id,full_name,phone,zone_id,neighborhood,street) select '${alice}','Test Customer','07501234567',id,'Test area','Test street' from public.delivery_zones where city='Erbil' returning id as v`);
});
after(async()=>{await db?.close();});
test('Customer offers publish only opted-in active campaigns and protect admin writes',async()=>{
 await asUser(admin);
 await db.exec("insert into public.coupons(code,percent,minimum,starts_at,ends_at,show_in_offers) values ('PUBLIC15',15,25000,now()-interval '1 day',now()+interval '1 day',true),('PRIVATE15',15,0,now()-interval '1 day',now()+interval '1 day',false),('FUTURE15',15,0,now()+interval '1 day',now()+interval '2 days',true),('EXPIRED15',15,0,now()-interval '2 days',now()-interval '1 day',true)");
 const gift=await scalar(`insert into public.customer_gifts(title,description,starts_at,ends_at,active) values('{"en":"Gift test","ar":"هدية"}','{"en":"Contact the store for this gift"}',now()-interval '1 day',now()+interval '1 day',true) returning id as v`);
 await db.exec(`insert into public.customer_gifts(title,description,ends_at,active) values('{"en":"Draft"}','{"en":"Not published"}',now()+interval '1 day',false)`);
 for(const [id,role] of [['','anon'],[alice,'authenticated']]){
  await asUser(id,role);
  const offers=await scalar('select public.customer_offers() as v');
  assert.deepEqual(offers.codes.map(c=>c.code),['PUBLIC15']);
  assert.equal(offers.codes[0].minimum,25000);assert.equal(offers.codes[0].percent,15);
  assert.deepEqual(offers.gifts.map(g=>g.id),[gift]);assert.equal(offers.gifts[0].title.ar,'هدية');
 }
 assert.equal((await db.query("update public.coupons set show_in_offers=true where code='PRIVATE15' returning code")).rows.length,0);
 await assert.rejects(db.exec(`insert into public.customer_gifts(title,description,ends_at) values('{"en":"Not allowed"}','{"en":"No"}',now()+interval '1 day')`),/row-level security/);
 await asUser(admin);await db.query('update public.customer_gifts set active=false where id=$1',[gift]);await db.exec("update public.coupons set active=false where code='PUBLIC15'");
 await asUser('','anon');const hidden=await scalar('select public.customer_offers() as v');assert.equal(hidden.codes.length,0);assert.equal(hidden.gifts.length,0);
});
test('Catalog v2 matches separate name, brand and keyword terms and selects a qualifying variant',async()=>{
 await asUser(admin);
 const id=await scalar(`insert into public.products(slug,name,brand,keywords,condition,active) values('search-v2-test','{"en":"Phantom RTX 3080","ar":"بطاقة رسومات"}','Gainward','gaming gpu','used',true) returning id as v`);
 await db.query("insert into public.product_variants(product_id,sku,price,stock) values($1,'SEARCH-CHEAP',10000,0),($1,'SEARCH-FIT',200000,2)",[id]);
 const browse=(query='',condition='anyCondition',available=false,min=0)=>scalar('select public.catalog_v2(p_query=>$1,p_condition=>$2,p_available=>$3,p_min=>$4) as v',[query,condition,available,min]);
 await asUser('','anon');
 assert.equal((await browse(' RTX  Gainward gpu ','used',true,50000))[0].price,200000);
 assert.equal((await browse('رسومات Gainward')).length,1);
 assert.equal((await browse('Gainward','new')).length,0);
 assert.equal((await browse('Gainward missing')).length,0);
 await asUser(admin);await db.query('update public.products set active=false where id=$1',[id]);
 await asUser('','anon');assert.equal((await browse('Gainward')).length,0);
});
test('Guest can browse paginated active products, but cannot read private orders',async()=>{
 await asUser('', 'anon');assert.equal((await scalar('select public.catalog() as v')).length,3);
 await assert.rejects(db.query('select * from public.orders'),/permission denied/);
});
test('Checkout calculates authoritative totals and deducts inventory exactly once',async()=>{
 await asUser(alice);order=await checkout('50000000-0000-4000-8000-000000000001',2);
 assert.equal(order.total,183000);
 const repeat=await checkout('50000000-0000-4000-8000-000000000001',2);assert.deepEqual(repeat,order);
 assert.equal(await scalar('select stock as v from public.product_variants where id=$1',[variant]),22);
});
test('Idempotency key rejects changed request data',async()=>{
 await asUser(alice);await assert.rejects(checkout('50000000-0000-4000-8000-000000000001',3),/Idempotency key/);
});
test('Invalid quantities and unavailable stock do not create orders',async()=>{
 await asUser(alice);await assert.rejects(checkout('50000000-0000-4000-8000-000000000002',0),/Invalid quantities/);
 await assert.rejects(checkout('50000000-0000-4000-8000-000000000003',99),/Insufficient stock/);
 assert.equal(await scalar('select count(*)::int as v from public.orders'),1);
});
test('Customers cannot change order totals, statuses, stock, or roles',async()=>{
 await asUser(alice);await assert.rejects(db.exec(`update public.orders set status='delivered'`),/permission denied/);
 await assert.rejects(db.query('select public.set_order_status($1,$2)',[order.id,'delivered']),/Forbidden/);
 await assert.rejects(db.exec(`insert into public.user_roles values('${alice}','admin')`),/permission denied/);
 const result=await db.query('update public.product_variants set stock=999 where id=$1 returning id',[variant]);assert.equal(result.rows.length,0);
});
test('Another customer sees no private orders or addresses and cannot use the address',async()=>{
 await asUser(bob);assert.equal(await scalar('select count(*)::int as v from public.orders'),0);
 assert.equal(await scalar('select count(*)::int as v from public.addresses'),0);
 await assert.rejects(checkout('50000000-0000-4000-8000-000000000004'),/Address not found/);
});
test('Admin transition rules reject skipped states and restore cancelled stock once',async()=>{
 await asUser(admin);await assert.rejects(db.query('select public.set_order_status($1,$2)',[order.id,'delivered']),/Invalid status/);
 await db.query('select public.set_order_status($1,$2)',[order.id,'cancelled']);
 await db.query('select public.set_order_status($1,$2)',[order.id,'cancelled']);
 assert.equal(await scalar('select stock as v from public.product_variants where id=$1',[variant]),24);
 assert.equal(await scalar("select count(*)::int as v from public.audit_log where operation like 'status:%'"),1);
});
test('Coupons use integer rounding, never client totals',async()=>{
 await asUser(admin);await db.exec(`insert into public.coupons(code,percent,ends_at) values('TEST10',10,now()+interval '1 day')`);
 await asUser(alice);const discounted=await checkout('50000000-0000-4000-8000-000000000005',1,variant,'test10');assert.equal(discounted.total,85100);
});
test('An invalid coupon rolls back stock changes',async()=>{
 await asUser(alice);await assert.rejects(checkout('50000000-0000-4000-8000-000000000006',1,variant,'MISSING'),/Invalid or ineligible/);
 assert.equal(await scalar('select stock as v from public.product_variants where id=$1',[variant]),23);
});
test('Archived products disappear from catalog and cannot be ordered',async()=>{
 await asUser(admin);await db.query('update public.products set active=false where id=$1',['20000000-0000-4000-8000-000000000001']);
 await asUser(alice);assert.equal((await scalar('select public.catalog() as v')).length,2);
 await assert.rejects(checkout('50000000-0000-4000-8000-000000000007'),/Insufficient stock/);
});
test('Null and duplicate-line carts are rejected',async()=>{
 await asUser(alice);
 await assert.rejects(db.query('select public.checkout($1,$2,null,null)',['50000000-0000-4000-8000-000000000008',address]),/Invalid cart/);
 await assert.rejects(db.query('select public.checkout($1,$2,$3::jsonb,null)',['50000000-0000-4000-8000-000000000009',address,JSON.stringify([{variant_id:variant,quantity:1},{variant_id:variant,quantity:1}])]),/duplicate variants/);
});
test('Catalog searches Arabic text and applies server-side price bounds and ordering',async()=>{
 await asUser('', 'anon');
 const arabic=await scalar("select public.catalog(p_query=>'قهوة') as v");assert.equal(arabic.length,1);assert.equal(arabic[0].slug,'coffee-ritual');
 const priced=await scalar("select public.catalog(p_min=>34000,p_max=>50000,p_sort=>'price_asc') as v");assert.equal(priced.length,1);assert.equal(priced[0].price,45000);
 assert.equal((await scalar('select public.catalog(p_page=>1) as v')).length,0);
});
test('Customer address RPCs enforce ownership and maintain a single default',async()=>{
 await asUser(alice);
 const zone=await scalar("select id as v from public.delivery_zones where city='Erbil'");
 const payload={full_name:'Sample Customer',phone:'07500000000',zone_id:zone,neighborhood:'Sample area',street:'Sample street',kind:'workAddress'};
 const id=await scalar('select public.save_customer_address($1::jsonb) as v',[JSON.stringify(payload)]);
 await db.query('select public.set_default_address($1)',[id]);
 assert.equal(await scalar('select count(*)::int as v from public.addresses where is_default'),1);
 await asUser(bob);
 await assert.rejects(db.query('select public.set_default_address($1)',[id]),/Address not found/);
 await assert.rejects(db.query('select public.delete_customer_address($1)',[id]),/Address not found/);
 await assert.rejects(db.query('select public.save_customer_address($1::jsonb,$2)',[JSON.stringify(payload),id]),/Address not found/);
 await asUser(alice);await db.query('select public.delete_customer_address($1)',[id]);
 assert.equal(await scalar('select count(*)::int as v from public.addresses where is_default'),1);
});
test('Profile updates stay private and cannot promote customer roles',async()=>{
 await asUser(alice);await db.query('update public.profiles set full_name=$1,phone=$2,offers=true where id=$3',['Sample Customer','07500000000',alice]);
 assert.equal(await scalar('select phone as v from public.profiles where id=$1',[alice]),'07500000000');
 await asUser(bob);assert.equal(await scalar('select count(*)::int as v from public.profiles where id=$1',[alice]),0);
 await assert.rejects(db.query('update public.profiles set phone=$1 where id=$2',['invalid',bob]),/check constraint/);
});

test('Review quote is private, authoritative and does not mutate inventory; stale review cannot place order',async()=>{
 await asUser(admin);await db.query('update public.products set active=true where id=$1',['20000000-0000-4000-8000-000000000001']);
 await asUser(alice);
 const lines=JSON.stringify([{variant_id:variant,quantity:1}]);
 const before=await scalar('select stock as v from public.product_variants where id=$1',[variant]);
 const quote=await scalar('select public.checkout_quote($1,$2::jsonb,null) as v',[address,lines]);
 assert.equal(quote.total,quote.subtotal+quote.delivery_fee-quote.discount);
 assert.equal(quote.items[0].quantity,1);
 assert.equal(await scalar('select stock as v from public.product_variants where id=$1',[variant]),before);
 const key='50000000-0000-4000-8000-000000000020';
 await assert.rejects(db.query('select public.reviewed_checkout($1,$2,$3::jsonb,null,$4::jsonb)',[key,address,lines,JSON.stringify({...quote,total:0})]),/details changed/);
 const placed=await scalar('select public.reviewed_checkout($1,$2,$3::jsonb,null,$4::jsonb) as v',[key,address,lines,JSON.stringify(quote)]);
 const retry=await scalar('select public.reviewed_checkout($1,$2,$3::jsonb,null,$4::jsonb) as v',[key,address,lines,JSON.stringify(quote)]);
 assert.deepEqual(retry,placed);
 assert.equal(await scalar('select stock as v from public.product_variants where id=$1',[variant]),before-1);
 await asUser(bob);await assert.rejects(db.query('select public.checkout_quote($1,$2::jsonb,null)',[address,lines]),/Address not found/);
 await asUser('', 'anon');await assert.rejects(db.query('select public.checkout_quote($1,$2::jsonb,null)',[address,lines]),/permission denied/);
});

test('RTX listing has confirmed price, condition and stock; rerunning preserves sold inventory',async()=>{
 await asUser(admin);
 const sql=await readFile(new URL('../supabase/add-rtx-3080-phantom.sql',import.meta.url),'utf8');
 await db.exec(sql);
 const row=(await db.query("select price,stock,attributes from public.product_variants where sku='GW-RTX3080-PHANTOM-10GB-USED'")).rows[0];
 assert.equal(Number(row.price),200000);assert.equal(row.stock,12);assert.equal(row.attributes.Condition.en,'Second hand');
 await db.exec("update public.product_variants set stock=11 where sku='GW-RTX3080-PHANTOM-10GB-USED'");
 await db.exec(sql);
 assert.equal(await scalar("select stock as v from public.product_variants where sku='GW-RTX3080-PHANTOM-10GB-USED'"),11);
});

test('Returns enforce delivery window, ownership, privacy and retry safety without inventory changes',async()=>{
 await asUser(alice);
 const oid=order.id;
 await assert.rejects(db.query('select public.request_return($1,$2)',[oid,'Changed my mind']),/delivered order/);
 await db.exec(`reset role;update public.orders set status='delivered' where id='${oid}';insert into public.order_status_history(order_id,status,created_at) values('${oid}','delivered',now()-interval '25 hours');`);
 await asUser(alice);await assert.rejects(db.query('select public.request_return($1,$2)',[oid,'Any reason']),/window expired/);
 await db.exec(`reset role;update public.order_status_history set created_at=now()-interval '24 hours' where order_id='${oid}' and status='delivered';`);
 await asUser(alice);await assert.rejects(db.query('select public.request_return($1,$2)',[oid,'Boundary']),/window expired/);
 await db.exec(`reset role;delete from public.order_status_history where order_id='${oid}' and status='delivered';`);
 await asUser(alice);await assert.rejects(db.query('select public.request_return($1,$2)',[oid,'Missing time']),/Delivery time unavailable/);
 await db.exec(`reset role;insert into public.order_status_history(order_id,status,created_at) values('${oid}','delivered',now()-interval '1 hour');`);

 await db.exec(`reset role;update public.order_status_history set created_at=now()-interval '1 hour' where order_id='${oid}' and status='delivered';`);
 await asUser(bob);await assert.rejects(db.query('select public.request_return($1,$2)',[oid,'Other customer']),/Order not found/);
 await asUser(alice);
 const stock=await scalar('select stock as v from public.product_variants where id=$1',[variant]);
 const result=await scalar('select public.request_return($1,$2) as v',[oid,'Changed my mind']);assert.equal(result.status,'requested');
 const repeat=await scalar('select public.request_return($1,$2) as v',[oid,'']);assert.equal(repeat.id,result.id);
 assert.equal(await scalar('select stock as v from public.product_variants where id=$1',[variant]),stock);
 await assert.rejects(db.exec("update public.return_requests set status='refunded'"),/permission denied/);
 assert.equal(await scalar('select status as v from public.return_requests where order_id=$1',[oid]),'requested');
 await asUser(bob);assert.equal(await scalar('select count(*)::int as v from public.return_requests'),0);
 await asUser('', 'anon');await assert.rejects(db.query('select public.request_return($1,$2)',[oid,'']),/permission denied/);
});

test('Test-delivery helper advances the fictional order and preserves delivery time on rerun',async()=>{
 await db.exec(`reset role;insert into public.products(slug,name,active) values('delivery-helper-fixture','{"en":"Test"}',true);insert into public.product_variants(product_id,sku,price,stock) select id,'ZIBA-CHECKOUT-TEST',1000,10 from public.products where slug='delivery-helper-fixture';update public.order_items set variant_id=(select id from public.product_variants where sku='ZIBA-CHECKOUT-TEST') where order_id=(select id from public.orders where number=1);update public.orders set status='placed' where number=1;delete from public.order_status_history where order_id=(select id from public.orders where number=1) and status='delivered';`);
 const sql=await readFile(new URL('../supabase/deliver-test-order.sql',import.meta.url),'utf8');
 await db.exec(sql);
 assert.equal(await scalar('select status as v from public.orders where number=1'),'delivered');
 const time=await scalar("select created_at as v from public.order_status_history where order_id=(select id from public.orders where number=1) and status='delivered'");
 await db.exec(sql);
 assert.equal(String(await scalar("select created_at as v from public.order_status_history where order_id=(select id from public.orders where number=1) and status='delivered'")),String(time));
});

test('Grid test listings are rerunnable and can be hidden without deleting history',async()=>{
 await db.exec('reset role');
 const sql=await readFile(new URL('../supabase/add-grid-test-products.sql',import.meta.url),'utf8');
 await db.exec(sql);await db.exec(sql);
 assert.equal(await scalar("select count(*)::int as v from public.products where slug like 'test-grid-%'"),3);
 assert.equal(await scalar("select count(*)::int as v from public.product_variants where sku like 'TEST-GRID-%'"),3);
 await db.exec(await readFile(new URL('../supabase/hide-grid-test-products.sql',import.meta.url),'utf8'));
 assert.equal(await scalar("select count(*)::int as v from public.products where slug like 'test-grid-%' and active"),0);
});

test('Shopping departments preserve category IDs, assignments and hidden settings on rerun',async()=>{
 await db.exec('reset role');
 const original=await scalar("select id as v from public.categories where slug='electronics'");
 const assigned=await scalar("select count(*)::int as v from public.products where category_id=$1",[original]);
 const sql=await readFile(new URL('../supabase/setup-shopping-categories.sql',import.meta.url),'utf8');
 await db.exec(sql);
 await db.exec("update public.categories set active=false where slug='pets'");
 await db.exec(sql);
 assert.equal(await scalar("select id as v from public.categories where slug='electronics'"),original);
 assert.equal(await scalar("select count(*)::int as v from public.products where category_id=$1",[original]),assigned);
 assert.equal(await scalar("select active as v from public.categories where slug='pets'"),false);
 const slugs=[...sql.matchAll(/^\('([^']+)',/gm)].map(match=>match[1]);
 assert.equal(slugs.length,24);
 assert.equal(await scalar("select count(*)::int as v from public.categories where slug=any($1::text[]) and name ?& array['en','ar','ckb']",[slugs]),24);
});

test('Real status changes create private inbox updates, respect opt-out and own read state',async()=>{
 await db.exec('reset role');
 await db.exec(`delete from public.push_outbox;delete from public.notifications;update public.profiles set order_updates=true where id='${alice}';`);
 await db.query("update public.orders set status='shipped' where id=$1",[order.id]);
 const note=(await db.query('select * from public.notifications where order_id=$1',[order.id])).rows[0];
 assert.equal(note.order_status,'shipped');assert.equal(note.user_id,alice);
 await db.query("update public.orders set status='shipped' where id=$1",[order.id]);
 assert.equal(await scalar('select count(*)::int as v from public.notifications where order_id=$1',[order.id]),1);
 await asUser(bob);assert.equal(await scalar('select count(*)::int as v from public.notifications'),0);
 await db.query('select public.read_customer_notification($1)',[note.id]);
 await asUser(alice);assert.equal(await scalar('select read_at is null as v from public.notifications where id=$1',[note.id]),true);
 await db.query('select public.read_customer_notification($1)',[note.id]);
 assert.equal(await scalar('select read_at is not null as v from public.notifications where id=$1',[note.id]),true);
 await db.exec('reset role');await db.query('update public.profiles set order_updates=false where id=$1',[alice]);
 await db.query("update public.orders set status='delivered' where id=$1",[order.id]);
 assert.equal(await scalar('select count(*)::int as v from public.notifications where order_id=$1',[order.id]),1);
 await asUser('', 'anon');await assert.rejects(db.query('select public.read_customer_notification(null)'),/permission denied/);
});

test('Push tokens stay private and queued sends can only be claimed by server role',async()=>{
 await asUser(alice);await db.query('select public.register_push_device($1)',['test-token-customer-device-123456789']);
 await assert.rejects(db.query('select * from public.push_devices'),/permission denied/);
 await assert.rejects(db.query('select * from public.push_outbox'),/permission denied/);
 await assert.rejects(db.query('select public.claim_order_push_batch()'),/permission denied/);
 await asUser(bob);await db.query('select public.remove_push_device($1)',['test-token-customer-device-123456789']);
 await db.exec('reset role');assert.equal(await scalar("select count(*)::int as v from public.push_devices where user_id=$1",[alice]),1);
 assert.equal(await scalar('select count(*)::int as v from public.push_outbox')>0,true);
 const batch=(await db.query('select * from public.claim_order_push_batch()')).rows;assert.equal(batch.length>0,true);
 assert.equal((await db.query('select * from public.claim_order_push_batch()')).rows.length,0);
 await asUser(alice);await db.query('select public.remove_push_device($1)',['test-token-customer-device-123456789']);
 await db.exec('reset role');assert.equal(await scalar('select count(*)::int as v from public.push_devices'),0);
});

test('Banner gradients persist for admins and remain protected from customers',async()=>{
 await asUser(admin);
 const bid=await scalar("insert into public.banners(title,starts_at,ends_at,active,gradient) values('{\"en\":\"Hidden style test\"}',now(),now()+interval '1 day',false,'ocean') returning id as v");
 assert.equal(await scalar('select gradient as v from public.banners where id=$1',[bid]),'ocean');
 await assert.rejects(db.query("update public.banners set gradient='unknown' where id=$1",[bid]),/banners_gradient_check/);
 await asUser(alice);
 assert.equal((await db.query("update public.banners set gradient='rose' where id=$1 returning id",[bid])).rows.length,0);
});

test('Customer cancellation is private, placed-only and restores stock exactly once',async()=>{
 await asUser(alice);
 const before=await scalar('select stock as v from public.product_variants where id=$1',[variant]);
 const cancelMe=await checkout('90000000-0000-4000-8000-000000000001',2);
 await asUser(bob);
 await assert.rejects(db.query('select public.cancel_customer_order($1)',[cancelMe.id]),/Order not found/);
 await asUser('','anon');
 await assert.rejects(db.query('select public.cancel_customer_order($1)',[cancelMe.id]),/permission denied/);
 await asUser(alice);
 await db.query('select public.cancel_customer_order($1)',[cancelMe.id]);
 await db.query('select public.cancel_customer_order($1)',[cancelMe.id]);
 assert.equal(await scalar('select status as v from public.orders where id=$1',[cancelMe.id]),'cancelled');
 assert.equal(await scalar('select stock as v from public.product_variants where id=$1',[variant]),before);
 assert.equal(await scalar("select count(*)::int as v from public.order_status_history where order_id=$1 and status='cancelled'",[cancelMe.id]),1);
 const advanced=await checkout('90000000-0000-4000-8000-000000000002',1);
 await asUser(admin);await db.query("select public.set_order_status($1,'confirmed')",[advanced.id]);
 await asUser(alice);
 await assert.rejects(db.query('select public.cancel_customer_order($1)',[advanced.id]),/already processed/);
 assert.equal(await scalar('select stock as v from public.product_variants where id=$1',[variant]),before-1);
});

test('Return management protects transitions, notes and exactly-once restocking',async()=>{
 await asUser(alice);
 await db.query("update public.profiles set order_updates=true where id=$1",[alice]);
 const item=await checkout('90000000-0000-4000-8000-000000000003',1);
 await asUser(admin);
 for(const status of ['confirmed','preparing','shipped','out_for_delivery','delivered']) await db.query('select public.set_order_status($1,$2)',[item.id,status]);
 await asUser(alice);
 const request=await scalar("select public.request_return($1,'Changed my mind') as v",[item.id]);
 await assert.rejects(db.query("select public.manage_return($1,'approved','')",[request.id]),/Forbidden/);
 await assert.rejects(db.query("update public.return_requests set status='approved' where id=$1",[request.id]),/permission denied/);
 await asUser(admin);
 await assert.rejects(db.query("select public.manage_return($1,'refunded','')",[request.id]),/Invalid return transition/);
 await assert.rejects(db.query("select public.manage_return($1,'rejected','')",[request.id]),/Explain/);
 await db.query("select public.manage_return($1,'approved','Accepted')",[request.id]);
 await assert.rejects(db.query("select public.manage_return($1,'collection_scheduled','')",[request.id]),/collection arrangements/);
 await db.query("select public.manage_return($1,'collection_scheduled','Tomorrow morning')",[request.id]);
 const stock=await scalar('select stock as v from public.product_variants where id=$1',[variant]);
 await db.query("select public.manage_return($1,'received','Received')",[request.id]);
 await db.query("select public.manage_return($1,'received','Received')",[request.id]);
 assert.equal(await scalar('select stock as v from public.product_variants where id=$1',[variant]),stock+1);
 await db.query("select public.manage_return($1,'refunded','Refund paid')",[request.id]);
 assert.equal(await scalar('select status as v from public.orders where id=$1',[item.id]),'refunded');
 await asUser(alice);
 assert.equal(await scalar('select customer_note as v from public.return_requests where id=$1',[request.id]),'Refund paid');
 assert.equal(await scalar("select count(*)::int as v from public.notifications where order_id=$1 and return_status='approved'",[item.id]),1);
 await asUser(bob);
 assert.equal(await scalar('select count(*)::int as v from public.return_requests where id=$1',[request.id]),0);
});

test('Product galleries obey admin writes and published visibility',async()=>{
 await asUser(admin);
 const pid=await scalar("insert into public.products(slug,name,active) values('gallery-permissions-test','{\"en\":\"Gallery test\"}',false) returning id as v");
 const photo=await scalar("insert into public.product_images(product_id,url,position) values($1,'https://example.com/photo.jpg',1) returning id as v",[pid]);
 await db.query("update public.products set image_url='https://example.com/photo.jpg' where id=$1",[pid]);
 await asUser(alice);
 assert.equal(await scalar('select count(*)::int as v from public.product_images where product_id=$1',[pid]),0);
 await assert.rejects(db.query("insert into public.product_images(product_id,url) values($1,'https://example.com/other.jpg')",[pid]),/row-level security/);
 assert.equal((await db.query('delete from public.product_images where id=$1 returning id',[photo])).rows.length,0);
 await asUser(admin);await db.query('update public.products set active=true where id=$1',[pid]);
 await asUser('','anon');assert.equal(await scalar('select count(*)::int as v from public.product_images where product_id=$1',[pid]),1);
});

test('Coupons work in review and reject disabled, future, expired and minimum failures',async()=>{
 await asUser(admin);
 await db.exec("insert into public.coupons(code,percent,minimum,starts_at,ends_at) values ('CHECK10',10,0,now()-interval '1 day',now()+interval '1 day')");
 await asUser(alice);
 const lines=JSON.stringify([{variant_id:variant,quantity:1}]);
 const q=await scalar('select public.checkout_quote($1,$2::jsonb,$3) as v',[address,lines,'  check10  ']);
 assert.equal(q.discount,Math.floor(q.subtotal*10/100));assert.equal(q.total,q.subtotal-q.discount+q.delivery_fee);
 for(const change of ["active=false","active=true,minimum=1000000000","minimum=0,starts_at=now()+interval '1 hour'","starts_at=now()-interval '2 days',ends_at=now()-interval '1 day'"]){
  await asUser(admin);await db.exec(`update public.coupons set ${change} where code='CHECK10'`);
  await asUser(alice);await assert.rejects(db.query('select public.checkout_quote($1,$2::jsonb,$3)',[address,lines,'CHECK10']),/coupon/);
 }
});

test('Driver assignment is admin-only, customer-scoped and does not mark delivery',async()=>{
 await asUser(admin);
 const driver=await scalar("insert into public.delivery_drivers(name,phone) values('Test driver','07501234567') returning id as v");
 await asUser(alice);
 const delivery=await checkout('90000000-0000-4000-8000-000000000004');
 assert.equal(await scalar('select count(*)::int as v from public.delivery_drivers'),0);
 await assert.rejects(db.query("select public.set_delivery_details($1,$2,'Courier','TRACK1',current_date+1,'Tomorrow')",[delivery.id,driver]),/Forbidden/);
 await asUser(admin);
 await db.query("select public.set_delivery_details($1,$2,'Courier','TRACK1',current_date+1,'Tomorrow')",[delivery.id,driver]);
 await asUser(alice);
 const details=await scalar('select delivery_details as v from public.orders where id=$1',[delivery.id]);
 assert.equal(details.driver_name,'Test driver');assert.equal(details.tracking_number,'TRACK1');
 assert.equal(await scalar('select status as v from public.orders where id=$1',[delivery.id]),'placed');
 await asUser(bob);assert.equal(await scalar('select count(*)::int as v from public.orders where id=$1',[delivery.id]),0);
 await asUser(admin);
 await db.query('update public.delivery_drivers set active=false where id=$1',[driver]);
 await asUser(alice);const another=(await checkout('90000000-0000-4000-8000-000000000005')).id;await asUser(admin);
 await assert.rejects(db.query("select public.set_delivery_details($1,$2)",[another,driver]),/active driver/);
 await db.query("select public.set_order_status($1,'cancelled')",[delivery.id]);
 await assert.rejects(db.query("select public.set_delivery_details($1)",[delivery.id]),/locked/);
});

test('Coupon limits count committed orders once, enforce stale reviews and protect usage history',async()=>{
 const carol='40000000-0000-4000-8000-000000000004',dave='40000000-0000-4000-8000-000000000005';
 await db.exec(`reset role;insert into auth.users(id) values('${carol}'),('${dave}')`);
 const pid=await scalar(`insert into public.products(slug,name,active) values('coupon-limits-test','{"en":"Coupon test"}',true) returning id as v`);
 const vid=await scalar("insert into public.product_variants(product_id,sku,price,stock) values($1,'COUPON-TEST',1000,20) returning id as v",[pid]);
 const addresses={};
 for(const id of [carol,dave]) addresses[id]=await scalar(`insert into public.addresses(user_id,full_name,phone,zone_id,neighborhood,street) select $1,'Test Customer','07501234567',id,'Test area','Test street' from public.delivery_zones where city='Erbil' returning id as v`,[id]);
 await asUser(admin);
 await db.exec("insert into public.coupons(code,percent,minimum,starts_at,ends_at,show_in_offers,once_per_customer,max_uses) values('ONCE10',10,0,now()-interval '1 day',now()+interval '1 day',true,true,null),('CAP10',10,0,now()-interval '1 day',now()+interval '1 day',true,false,1),('STALE10',10,0,now()-interval '1 day',now()+interval '1 day',false,false,1),('OPEN10',10,0,now()-interval '1 day',now()+interval '1 day',false,false,null)");
 const lines=JSON.stringify([{variant_id:vid,quantity:1}]);
 const quote=(user,code)=>scalar('select public.checkout_quote($1,$2::jsonb,$3) as v',[addresses[user],lines,code]);
 const place=(user,key,code)=>scalar('select public.checkout($1,$2,$3::jsonb,$4) as v',[key,addresses[user],lines,code]);
 await asUser(carol);await quote(carol,'ONCE10');await quote(carol,'ONCE10');
 await asUser(admin);assert.equal(await scalar("select used_total::int as v from public.coupon_usage where code='ONCE10'"),0);
 await asUser(carol);
 const onceKey='a0000000-0000-4000-8000-000000000001';const first=await place(carol,onceKey,'ONCE10');
 assert.deepEqual(await place(carol,onceKey,'ONCE10'),first);
 await assert.rejects(place(carol,'a0000000-0000-4000-8000-000000000002','ONCE10'),/already used/);
 await assert.rejects(quote(carol,'ONCE10'),/already used/);
 assert.equal(await scalar('select count(*)::int as v from public.coupon_redemptions'),0);
 assert.equal(await scalar('select count(*)::int as v from public.coupon_usage'),0);
 await assert.rejects(db.query('select public.assert_coupon_available($1,$2)',['ONCE10',carol]),/permission denied/);
 assert.ok(!(await scalar('select public.customer_offers() as v')).codes.some(c=>c.code==='ONCE10'));
 await asUser(admin);await db.query("select public.set_order_status($1,'cancelled')",[first.id]);
 assert.equal(await scalar("select used_total::int as v from public.coupon_usage where code='ONCE10'"),1);
 await asUser(carol);await assert.rejects(quote(carol,'ONCE10'),/already used/);
 const capQuote=await quote(carol,'CAP10');assert.equal(capQuote.discount,100);
 await asUser(dave);await place(dave,'a0000000-0000-4000-8000-000000000003','ONCE10');
 const cappedKey='a0000000-0000-4000-8000-000000000004';const capped=await place(dave,cappedKey,'CAP10');
 assert.deepEqual(await place(dave,cappedKey,'CAP10'),capped);
 const stockBefore=await scalar('select stock as v from public.product_variants where id=$1',[vid]);
 await asUser(carol);
 await assert.rejects(place(carol,'a0000000-0000-4000-8000-000000000005','CAP10'),/usage limit/);
 await assert.rejects(db.query('select public.reviewed_checkout($1,$2,$3::jsonb,$4,$5::jsonb)',['a0000000-0000-4000-8000-000000000005',addresses[carol],lines,'CAP10',JSON.stringify(capQuote)]),/usage limit/);
 assert.equal(await scalar('select stock as v from public.product_variants where id=$1',[vid]),stockBefore);
 const stale=await quote(carol,'STALE10');
 await asUser(dave);await place(dave,'a0000000-0000-4000-8000-000000000006','STALE10');
 await asUser(carol);
 await assert.rejects(db.query('select public.reviewed_checkout($1,$2,$3::jsonb,$4,$5::jsonb)',['a0000000-0000-4000-8000-000000000007',addresses[carol],lines,'STALE10',JSON.stringify(stale)]),/usage limit/);
 await place(carol,'a0000000-0000-4000-8000-000000000008','OPEN10');
 await place(carol,'a0000000-0000-4000-8000-000000000009','OPEN10');
 await asUser(admin);
 const once=(await db.query("select * from public.coupon_usage where code='ONCE10'")).rows[0];
 assert.equal(Number(once.used_total),2);assert.equal(Number(once.used_customers),2);
 assert.equal(Number(await scalar("select uses_remaining as v from public.coupon_usage where code='CAP10'")),0);
 await assert.rejects(db.exec("delete from public.coupons where code='ONCE10'"),/foreign key/);
 // Exercise the migration's historical reconciliation with missing ledger rows.
 await db.exec("reset role;delete from public.coupon_redemptions where coupon_code='OPEN10'");
 const migration=await readFile(new URL('../supabase/migrations/202611020004_coupon_limits.sql',import.meta.url),'utf8');
 const start=migration.indexOf('insert into public.coupon_redemptions('),end=migration.indexOf('on conflict(order_id) do nothing;',start)+'on conflict(order_id) do nothing;'.length;
 await db.exec(migration.slice(start,end));await db.exec(migration.slice(start,end));
 await asUser(admin);assert.equal(await scalar("select used_total::int as v from public.coupon_usage where code='OPEN10'"),2);
 await asUser('','anon');assert.ok(!(await scalar('select public.customer_offers() as v')).codes.some(c=>c.code==='CAP10'));
});

test('Campaign deletion is admin-only, blocks stale checkout, retains history and restores inactive',async()=>{
 const carol='40000000-0000-4000-8000-000000000004';
 await asUser(admin);
 await db.exec("insert into public.coupons(code,percent,minimum,starts_at,ends_at,show_in_offers) values('DELETE10',10,0,now()-interval '1 day',now()+interval '1 day',true)");
 const banner=await scalar(`insert into public.banners(title,starts_at,ends_at) values('{"en":"Deletion test"}',now()-interval '1 day',now()+interval '1 day') returning id as v`);
 await assert.rejects(db.query("select public.set_campaign_deleted('products','bad',true)"),/Unsupported/);
 await asUser(carol);
 const addr=await scalar('select id as v from public.addresses where user_id=$1',[carol]);
 const vid=await scalar("select id as v from public.product_variants where sku='COUPON-TEST'");
 const lines=JSON.stringify([{variant_id:vid,quantity:1}]),key='b0000000-0000-4000-8000-000000000001';
 const receipt=await scalar('select public.checkout($1,$2,$3::jsonb,$4) as v',[key,addr,lines,'DELETE10']);
 const quote=await scalar('select public.checkout_quote($1,$2::jsonb,$3) as v',[addr,lines,'DELETE10']);
 await assert.rejects(db.query("select public.set_campaign_deleted('coupons','DELETE10',true)"),/Forbidden/);
 await asUser(admin);
 await db.exec("select public.set_campaign_deleted('coupons','DELETE10',true)");
 await db.query("select public.set_campaign_deleted('banners',$1,true)",[banner]);
 const row=(await db.query("select * from public.coupon_usage where code='DELETE10'")).rows[0];
 assert.ok(row.deleted_at);assert.equal(Number(row.used_total),1);assert.equal(row.active,false);
 await asUser(carol);
 assert.equal(await scalar('select count(*)::int as v from public.banners where id=$1',[banner]),0);
 await assert.rejects(db.query('select public.checkout_quote($1,$2::jsonb,$3)',[addr,lines,'DELETE10']),/coupon/);
 await assert.rejects(db.query('select public.reviewed_checkout($1,$2,$3::jsonb,$4,$5::jsonb)',['b0000000-0000-4000-8000-000000000002',addr,lines,'DELETE10',JSON.stringify(quote)]),/coupon/);
 assert.deepEqual(await scalar('select public.checkout($1,$2,$3::jsonb,$4) as v',[key,addr,lines,'DELETE10']),receipt);
 assert.ok(!(await scalar('select public.customer_offers() as v')).codes.some(c=>c.code==='DELETE10'));
 await asUser('','anon');await assert.rejects(db.query("select public.set_campaign_deleted('coupons','DELETE10',false)"),/permission denied/);
 await asUser(admin);
 await db.exec("select public.set_campaign_deleted('coupons','DELETE10',false)");
 await db.query("select public.set_campaign_deleted('banners',$1,false)",[banner]);
 assert.equal(await scalar("select active as v from public.coupons where code='DELETE10'"),false);
 assert.equal(await scalar("select used_total::int as v from public.coupon_usage where code='DELETE10'"),1);
 await db.exec("update public.coupons set active=true where code='DELETE10'");await db.query('update public.banners set active=true where id=$1',[banner]);
 await asUser(carol);assert.ok((await scalar('select public.customer_offers() as v')).codes.some(c=>c.code==='DELETE10'));
 assert.equal(await scalar('select count(*)::int as v from public.banners where id=$1',[banner]),1);
});

test('Banner studio settings persist for public banners and reject invalid layouts and crops',async()=>{
 await asUser(admin);
 const id=await scalar(`insert into public.banners(title,subtitle,eyebrow,cta_label,destination,layout,image_fit,image_position_x,image_position_y,starts_at,ends_at) values('{"en":"Fresh finds","ar":"اختيارات جديدة"}','{"en":"Explore our picks"}','{"en":"JUST LANDED"}','{"en":"See offers"}','offers','background','contain',70,25,now()-interval '1 day',now()+interval '1 day') returning id as v`);
 await asUser('','anon');
 const row=(await db.query('select * from public.banners where id=$1',[id])).rows[0];
 assert.equal(row.layout,'background');assert.equal(row.destination,'offers');assert.equal(row.image_position_x,70);assert.equal(row.image_position_y,25);assert.equal(row.cta_label.en,'See offers');
 await asUser(alice);assert.equal((await db.query("update public.banners set image_position_x=0 where id=$1 returning id",[id])).rows.length,0);
 await asUser(admin);
 for(const update of ["image_position_x=101","image_position_y=-1","image_fit='stretch'","layout='unsupported'","destination='external'"]){await assert.rejects(db.query(`update public.banners set ${update} where id=$1`,[id]),/check constraint/);}
});

test('Order history separates attention, completion and private archives without losing older orders',async()=>{
 const user='60000000-0000-4000-8000-000000000001',other='60000000-0000-4000-8000-000000000002';
 await db.exec(`reset role;insert into auth.users(id) values('${user}'),('${other}')`);
 const make=async(status,delivered=null)=>{
  const id=await scalar("insert into public.orders(user_id,idempotency_key,request,address,subtotal,discount,delivery_fee,status) values($1,gen_random_uuid(),'{}','{}',1000,0,0,$2::public.order_status) returning id as v",[user,status]);
  if(delivered)await db.query("insert into public.order_status_history(order_id,status,created_at) values($1,'delivered',now()-$2::interval)",[id,delivered]);
  return id;
 };
 const placed=await make('placed'),fresh=await make('delivered','2 hours'),old=await make('delivered','2 days');
 await make('cancelled');await make('refunded');const returned=await make('returned'),open=await make('delivered','2 days');
 const rejected=await make('delivered','2 days'),unknown=await make('delivered');
 await db.query("insert into public.return_requests(order_id,user_id,status,reason,staff_note,customer_note) values($1,$3,'requested','Test','Private note','Public update'),($2,$3,'rejected','Test','Private note','Public update')",[open,rejected,user]);
 const vid=await scalar("select id as v from public.product_variants where sku='COUPON-TEST'");
 await db.query(`insert into public.order_items(order_id,variant_id,name,attributes,unit_price,quantity) values($1,$2,'{"en":"Copper kettle","ar":"إبريق نحاسي"}','{}',1000,1)`,[old,vid]);
 const history=(bucket='active',query='',page=0)=>scalar('select public.customer_orders($1,$2,$3) as v',[bucket,query,page]);
 await asUser(user);
 assert.deepEqual((await history()).counts,{active:5,past:4,archived:0});
 for(const id of [placed,fresh,returned,open,unknown])await assert.rejects(db.query('select public.set_customer_order_archived($1,true)',[id]),/needs attention/);
 assert.equal((await history('past','kettle')).orders[0].id,old);
 assert.equal((await history('past','نحاسي')).orders[0].id,old);
 const number=(await history('past','kettle')).orders[0].number;
 assert.equal((await history('past',`#ZE-${number}`)).orders.length,1);
 assert.ok(!JSON.stringify(await history('past')).includes('Private note'));
 await db.query('select public.set_customer_order_archived($1,true)',[old]);await db.query('select public.set_customer_order_archived($1,true)',[old]);
 assert.equal((await history('archived')).orders.length,1);
 assert.equal((await history()).total_count,9);
 assert.equal(await scalar('select status as v from public.orders where id=$1',[old]),'delivered');
 assert.equal(await scalar('select count(*)::int as v from public.order_items where order_id=$1',[old]),1);
 await asUser(other);assert.equal((await history()).total_count,0);assert.equal(await scalar('select count(*)::int as v from public.customer_order_archives'),0);
 await assert.rejects(db.query('select public.set_customer_order_archived($1,false)',[old]),/Order not found/);
 await asUser(user);await db.query('select public.set_customer_order_archived($1,false)',[old]);
 assert.equal((await history('past')).orders.length,4);
 await assert.rejects(db.query('select public.order_needs_attention($1)',[old]),/permission denied/);
 // A reopened return must surface in Active even if the order was archived.
 await db.query('select public.set_customer_order_archived($1,true)',[old]);
 await db.exec('reset role');await db.query("insert into public.return_requests(order_id,user_id,status) values($1,$2,'requested')",[old,user]);
 await asUser(user);assert.ok((await history()).orders.some(o=>o.id===old));assert.equal((await history('archived')).orders.length,0);
 await db.query('select public.set_customer_order_archived($1,false)',[old]);
 await db.exec('reset role');await db.query("update public.return_requests set status='rejected' where order_id=$1",[old]);
 for(let i=0;i<55;i++)await make('cancelled');
 await asUser(user);
 const pages=await Promise.all([history('past','',0),history('past','',1),history('past','',2)]);
 assert.deepEqual(pages.map(p=>p.orders.length),[20,20,19]);
 assert.equal(new Set(pages.flatMap(p=>p.orders.map(o=>o.id))).size,59);
 assert.deepEqual(pages.map(p=>p.has_more),[true,true,false]);
 await asUser('','anon');await assert.rejects(history(),/permission denied/);
});
