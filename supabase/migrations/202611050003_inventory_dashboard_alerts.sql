-- Keep dashboard alerts consistent with each variant's configured threshold.
do $$ begin execute replace(pg_get_functiondef('public.seller_business_dashboard()'::regprocedure),'v.stock<=5','v.stock<=coalesce((select threshold from public.seller_stock_settings ss where ss.variant_id=v.id),5)'); end $$;
