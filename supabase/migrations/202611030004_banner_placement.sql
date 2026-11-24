alter table public.banners
  add column placement text not null default 'home'
  check (placement in ('home', 'empty_cart'));
