alter table public.delivery_zones
  add column eta_min_days integer,
  add column eta_max_days integer,
  add constraint delivery_zone_estimate_range check (
    (eta_min_days is null and eta_max_days is null) or
    (eta_min_days is not null and eta_max_days is not null and
     eta_min_days between 0 and 365 and eta_max_days between eta_min_days and 365)
  );
