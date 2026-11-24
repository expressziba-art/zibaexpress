-- Fictional headphones test listing only: demonstrate previous-price styling.
-- Current price remains 39,000 IQD. No real product is changed.
update public.product_variants v
set original_price=52000
from public.products p
where v.product_id=p.id
  and p.slug='test-grid-headphones'
  and v.sku='TEST-GRID-HEADPHONES'
  and v.price=39000;
select p.name,v.price,v.original_price
from public.products p join public.product_variants v on v.product_id=p.id
where p.slug='test-grid-headphones';
