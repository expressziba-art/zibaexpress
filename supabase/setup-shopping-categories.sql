-- Main shopping departments. Keeps existing category IDs and product assignments.
-- Existing active/hidden settings are preserved. Safe to rerun.
begin;
insert into public.categories(slug,name,position) values
('electronics','{"en": "Electronics", "ar": "إلكترونيات", "ckb": "ئەلیکترۆنیات"}'::jsonb,1),
('phones','{"en": "Phones & Tablets", "ar": "هواتف وأجهزة لوحية", "ckb": "مۆبایل و تابلێت"}'::jsonb,2),
('computers','{"en": "Computers & Office Tech", "ar": "كمبيوتر وتقنية مكتبية", "ckb": "کۆمپیوتەر و تەکنەلۆژیای نووسینگە"}'::jsonb,3),
('gaming','{"en": "Gaming", "ar": "ألعاب الفيديو", "ckb": "یاریی ڤیدیۆیی"}'::jsonb,4),
('fashion','{"en": "Clothing", "ar": "ملابس", "ckb": "جلوبەرگ"}'::jsonb,5),
('shoes','{"en": "Shoes", "ar": "أحذية", "ckb": "پێڵاو"}'::jsonb,6),
('bags','{"en": "Bags & Luggage", "ar": "حقائب وأمتعة", "ckb": "جانتا و چەمەدان"}'::jsonb,7),
('accessories','{"en": "Watches & Accessories", "ar": "ساعات وإكسسوارات", "ckb": "کاتژمێر و پێداویستی"}'::jsonb,8),
('beauty','{"en": "Beauty & Personal Care", "ar": "جمال وعناية شخصية", "ckb": "جوانکاری و چاودێریی کەسی"}'::jsonb,9),
('home','{"en": "Home & Furniture", "ar": "منزل وأثاث", "ckb": "ماڵ و کەلوپەل"}'::jsonb,10),
('kitchen','{"en": "Kitchen & Dining", "ar": "مطبخ وأدوات مائدة", "ckb": "چێشتخانە و خواردن"}'::jsonb,11),
('appliances','{"en": "Home Appliances", "ar": "أجهزة منزلية", "ckb": "ئامێری ماڵەوە"}'::jsonb,12),
('kids','{"en": "Baby & Kids", "ar": "أطفال ورضع", "ckb": "منداڵ و ساوا"}'::jsonb,13),
('toys','{"en": "Toys & Hobbies", "ar": "ألعاب وهوايات", "ckb": "یاریکەرەوە و خولیا"}'::jsonb,14),
('sports','{"en": "Sports & Outdoors", "ar": "رياضة وأنشطة خارجية", "ckb": "وەرزش و چالاکیی دەرەوە"}'::jsonb,15),
('automotive','{"en": "Car & Motorcycle", "ar": "سيارات ودراجات نارية", "ckb": "ئۆتۆمبێل و ماتۆڕ"}'::jsonb,16),
('tools','{"en": "Tools & Home Improvement", "ar": "أدوات وتحسين المنزل", "ckb": "ئامراز و چاکسازیی ماڵ"}'::jsonb,17),
('garden','{"en": "Garden & Outdoor Living", "ar": "حديقة ومستلزمات خارجية", "ckb": "باخچە و پێداویستیی دەرەوە"}'::jsonb,18),
('office','{"en": "Office & School Supplies", "ar": "مستلزمات مكتب ومدرسة", "ckb": "پێداویستیی نووسینگە و قوتابخانە"}'::jsonb,19),
('books','{"en": "Books & Stationery", "ar": "كتب وقرطاسية", "ckb": "کتێب و قەرتاسیە"}'::jsonb,20),
('pets','{"en": "Pet Supplies", "ar": "مستلزمات حيوانات أليفة", "ckb": "پێداویستیی ئاژەڵی ماڵی"}'::jsonb,21),
('groceries','{"en": "Groceries & Household", "ar": "بقالة ومستلزمات يومية", "ckb": "خۆراک و پێداویستیی ڕۆژانە"}'::jsonb,22),
('health','{"en": "Health & Wellness", "ar": "صحة وعافية", "ckb": "تەندروستی و خۆشگوزەرانی"}'::jsonb,23),
('gifts','{"en": "Gifts & Celebrations", "ar": "هدايا ومناسبات", "ckb": "دیاری و بۆنەکان"}'::jsonb,24)
on conflict(slug) do update set name=excluded.name,position=excluded.position;
commit;
select slug,name,position,active from public.categories order by position,slug;
