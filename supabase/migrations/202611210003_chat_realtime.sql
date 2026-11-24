begin;
do $$ declare tbl text; begin
 foreach tbl in array array['product_messages','notifications','seller_notifications'] loop
  if not exists(select from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename=tbl) then
   execute format('alter publication supabase_realtime add table public.%I',tbl);
  end if;
 end loop;
end $$;
commit;
