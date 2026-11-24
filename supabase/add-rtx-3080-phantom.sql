-- User-confirmed listing: second hand, 200,000 IQD, 12 units.
-- Photo: official Gainward standard Phantom 10 GB, reference image (not actual used condition).
-- Source: https://www.gainward.com/main/vgapro.php?id=1094&lang=en
-- Safe to rerun: existing listings, prices and inventory are not overwritten.
begin;
insert into public.categories(slug,name,position)
values('electronics','{"en":"Electronics","ar":"إلكترونيات","ckb":"ئەلیکترۆنیات"}'::jsonb,1)
on conflict(slug) do nothing;
insert into public.products(category_id,slug,name,description,specifications,keywords,image_url,active,featured)
select id,'gainward-rtx-3080-phantom-10gb-used','{"en": "Gainward RTX 3080 Phantom 10 GB - Second hand", "ar": "Gainward RTX 3080 Phantom 10 GB - مستعمل", "ckb": "Gainward RTX 3080 Phantom 10 GB - بەکارهاتوو"}'::jsonb,'{"en": "Second-hand Gainward GeForce RTX 3080 Phantom with 10 GB GDDR6X memory. Manufacturer reference photo only; it does not show the condition of the actual used card.", "ar": "بطاقة Gainward GeForce RTX 3080 Phantom مستعملة بذاكرة 10 GB GDDR6X. الصورة مرجعية من الشركة المصنعة ولا تعرض حالة البطاقة المستعملة الفعلية.", "ckb": "کارتی بەکارهاتووی Gainward GeForce RTX 3080 Phantom بە یادگەی 10 GB GDDR6X. وێنەکە تەنها وێنەی سەرچاوەی بەرهەمهێنەرە و دۆخی کارتە بەکارهاتووەکە پیشان نادات."}'::jsonb,'{"Brand": {"en": "Gainward"}, "GPU": {"en": "GeForce RTX 3080"}, "Memory": {"en": "10 GB GDDR6X"}, "Condition": {"en": "Second hand", "ar": "مستعمل", "ckb": "بەکارهاتوو"}, "Photo": {"en": "Manufacturer reference image", "ar": "صورة مرجعية من الشركة المصنعة", "ckb": "وێنەی سەرچاوەی بەرهەمهێنەر"}}'::jsonb,
'gainward nvidia geforce rtx 3080 phantom 10gb graphics card gpu second hand used',
'https://www.gainward.com/main/product/vga/pro/p01094/p01094_pic2_12455f7453c18beef.png',true,true
from public.categories where slug='electronics'
on conflict(slug) do nothing;
insert into public.product_variants(product_id,sku,attributes,price,currency,stock,active)
select id,'GW-RTX3080-PHANTOM-10GB-USED','{"Condition": {"en": "Second hand", "ar": "مستعمل", "ckb": "بەکارهاتوو"}, "Memory": {"en": "10 GB"}}'::jsonb,200000,'IQD',12,true
from public.products where slug='gainward-rtx-3080-phantom-10gb-used'
on conflict(sku) do nothing;
commit;
select p.name,p.image_url,v.price,v.stock,v.attributes from public.products p join public.product_variants v on v.product_id=p.id where p.slug='gainward-rtx-3080-phantom-10gb-used';
