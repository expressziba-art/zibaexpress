-- Existing campaigns retain the purple default. Images use the existing image_url.
alter table public.banners add column if not exists gradient text not null default 'purple';
alter table public.banners drop constraint if exists banners_gradient_check;
alter table public.banners add constraint banners_gradient_check
 check (gradient in ('purple','sunset','ocean','emerald','midnight','rose'));
