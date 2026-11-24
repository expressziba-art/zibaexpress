-- Development delivery areas: provisional fees in IQD.
-- Run in the Supabase SQL Editor. Existing areas/prices are preserved.
insert into public.delivery_zones (governorate, city, fee, active)
values ('Erbil', 'Erbil', 5000, true),
       ('Sulaymaniyah', 'Sulaymaniyah', 5000, true),
       ('Duhok', 'Duhok', 6000, true)
on conflict (governorate, city) do nothing;

select governorate, city, fee, active
from public.delivery_zones
order by city;
