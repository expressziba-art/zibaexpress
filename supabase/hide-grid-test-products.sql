-- Hide only these three fictional listings; preserve order history.
update public.products set active=false where slug in ('test-grid-headphones','test-grid-sneakers','test-grid-backpack');
