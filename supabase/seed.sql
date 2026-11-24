insert into public.categories(id,slug,name,position) values
('10000000-0000-4000-8000-000000000001','electronics','{"en":"Electronics","ar":"إلكترونيات","ckb":"ئەلیکترۆنیات"}',1),
('10000000-0000-4000-8000-000000000002','fashion','{"en":"Fashion","ar":"أزياء","ckb":"مۆدە"}',2),
('10000000-0000-4000-8000-000000000003','beauty','{"en":"Beauty","ar":"جمال","ckb":"جوانکاری"}',3),
('10000000-0000-4000-8000-000000000004','home','{"en":"Home & Living","ar":"المنزل","ckb":"ماڵ و ژیان"}',4),
('10000000-0000-4000-8000-000000000005','kitchen','{"en":"Kitchen","ar":"المطبخ","ckb":"چێشتخانە"}',5),
('10000000-0000-4000-8000-000000000006','accessories','{"en":"Accessories","ar":"إكسسوارات","ckb":"پێداویستی"}',6),
('10000000-0000-4000-8000-000000000007','kids','{"en":"Kids & Toys","ar":"أطفال وألعاب","ckb":"منداڵان و یاری"}',7),
('10000000-0000-4000-8000-000000000008','sports','{"en":"Sports","ar":"رياضة","ckb":"وەرزش"}',8),
('10000000-0000-4000-8000-000000000009','automotive','{"en":"Automotive","ar":"السيارات","ckb":"ئۆتۆمبێل"}',9),
('10000000-0000-4000-8000-000000000010','other','{"en":"Other","ar":"أخرى","ckb":"هیتر"}',10);
insert into public.delivery_zones(governorate,city,fee) values('Erbil','Erbil',5000),('Sulaymaniyah','Sulaymaniyah',5000),('Duhok','Duhok',6000);
insert into public.products(id,category_id,slug,name,description,keywords,active,featured) values
('20000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000001','everyday-headphones','{"en":"Everyday wireless headphones","ar":"سماعات لاسلكية يومية","ckb":"گوێگرەی بێوایەری ڕۆژانە"}','{"en":"Sample catalog item. Replace with verified specifications and photography before launch.","ar":"منتج تجريبي. استبدل التفاصيل قبل الإطلاق.","ckb":"کاڵای نموونەیی. پێش دەستپێکردن وردەکارییەکان بگۆڕە."}','audio music headphones',true,true),
('20000000-0000-4000-8000-000000000002','10000000-0000-4000-8000-000000000002','everyday-tote','{"en":"Soft-touch everyday tote","ar":"حقيبة يومية ناعمة","ckb":"جانتای نەرم بۆ ڕۆژانە"}','{"en":"Sample catalog item.","ar":"منتج تجريبي.","ckb":"کاڵای نموونەیی."}','bag tote fashion',true,true),
('20000000-0000-4000-8000-000000000003','10000000-0000-4000-8000-000000000005','coffee-ritual','{"en":"Ceramic coffee ritual set","ar":"طقم قهوة سيراميك","ckb":"سێتی قاوەی سیرامیک"}','{"en":"Sample catalog item.","ar":"منتج تجريبي.","ckb":"کاڵای نموونەیی."}','coffee kitchen mugs',true,true);
insert into public.product_variants(id,product_id,sku,attributes,price,original_price,stock) values
('30000000-0000-4000-8000-000000000001','20000000-0000-4000-8000-000000000001','ZE-AUDIO-01','{"color":"Lilac"}',89000,110000,24),
('30000000-0000-4000-8000-000000000002','20000000-0000-4000-8000-000000000002','ZE-BAG-01','{"color":"Natural"}',45000,null,8),
('30000000-0000-4000-8000-000000000003','20000000-0000-4000-8000-000000000003','ZE-HOME-01','{"color":"Cream"}',32000,40000,3);
insert into public.banners(title,subtitle,ends_at,category_id) values('{"en":"Little discoveries. Big possibilities.","ar":"اكتشافات صغيرة. إمكانيات كبيرة.","ckb":"دۆزینەوەی بچووک. دەرفەتی گەورە."}','{"en":"Everyday favorites, delivered to your door.","ar":"منتجاتك المفضلة إلى بابك.","ckb":"دڵخوازە ڕۆژانەکانت بۆ بەردەرگاکەت."}','2027-12-31','10000000-0000-4000-8000-000000000001');
