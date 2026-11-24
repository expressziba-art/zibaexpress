begin;
alter table public.banners
 add column eyebrow jsonb not null default '{}' check(jsonb_typeof(eyebrow)='object'),
 add column cta_label jsonb not null default '{}' check(jsonb_typeof(cta_label)='object'),
 add column destination text not null default 'catalog' check(destination in ('catalog','offers')),
 add column layout text not null default 'split' check(layout in ('split','background')),
 add column image_fit text not null default 'cover' check(image_fit in ('cover','contain')),
 add column image_position_x integer not null default 50 check(image_position_x between 0 and 100),
 add column image_position_y integer not null default 50 check(image_position_y between 0 and 100);
commit;
