begin;
create table public.delivery_drivers(
 id uuid primary key default gen_random_uuid(),
 name text not null check(length(trim(name)) between 2 and 100),
 phone text not null default '' check(phone='' or phone ~ '^\+?[0-9]{10,15}$'),
 active boolean not null default true,
 created_at timestamptz not null default now()
);
alter table public.delivery_drivers enable row level security;
create policy drivers_admin on public.delivery_drivers for all to authenticated using(public.is_admin()) with check(public.is_admin());
grant select,insert,update on public.delivery_drivers to authenticated;
alter table public.orders add column delivery_driver_id uuid references public.delivery_drivers(id);
alter table public.orders add column delivery_details jsonb not null default '{}'::jsonb;
create or replace function public.set_delivery_details(p_order uuid,p_driver uuid default null,p_courier text default '',p_tracking text default '',p_eta date default null,p_note text default '') returns void
language plpgsql security definer set search_path='' as $$
declare o public.orders; d public.delivery_drivers; details jsonb;
begin
 if not public.is_admin() then raise exception 'Forbidden'; end if;
 if length(coalesce(p_courier,''))>100 or length(coalesce(p_tracking,''))>100 or length(coalesce(p_note,''))>1000 then raise exception 'Delivery details too long'; end if;
 select * into o from public.orders where id=p_order for update;
 if not found then raise exception 'Order not found'; end if;
 if o.status in ('cancelled','returned','refunded','delivered') then raise exception 'Delivery details are locked for completed orders'; end if;
 if p_eta is not null and (p_eta<current_date or p_eta>current_date+365) then raise exception 'Estimated delivery must be within the next year'; end if;
 if p_driver is not null then
  select * into d from public.delivery_drivers where id=p_driver for share;
  if not found or (not d.active and o.delivery_driver_id is distinct from p_driver) then raise exception 'Choose an active driver'; end if;
 end if;
 details:=jsonb_build_object('driver_name',coalesce(d.name,''),'driver_phone',coalesce(d.phone,''),'courier',trim(coalesce(p_courier,'')),'tracking_number',trim(coalesce(p_tracking,'')),'estimated_date',p_eta,'customer_note',trim(coalesce(p_note,'')));
 if o.delivery_driver_id is not distinct from p_driver and o.delivery_details=details then return; end if;
 update public.orders set delivery_driver_id=p_driver,delivery_details=details where id=p_order;
 insert into public.audit_log(actor,operation,entity,record_id) values(auth.uid(),'delivery:update','orders',p_order::text);
end $$;
revoke all on function public.set_delivery_details(uuid,uuid,text,text,date,text) from public,anon;
grant execute on function public.set_delivery_details(uuid,uuid,text,text,date,text) to authenticated;
commit;
