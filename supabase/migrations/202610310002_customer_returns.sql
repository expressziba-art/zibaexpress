-- Return requests do not automatically refund, cancel orders or restock inventory.
create table public.return_requests(
 id uuid primary key default gen_random_uuid(),
 order_id uuid not null unique references public.orders,
 user_id uuid not null references auth.users,
 reason text not null default '' check(length(reason)<=2000),
 status text not null default 'requested' check(status in ('requested','approved','rejected','received','refunded')),
 staff_note text not null default '',
 created_at timestamptz not null default now()
);
alter table public.return_requests enable row level security;
create policy returns_read on public.return_requests for select to authenticated using(user_id=auth.uid() or public.is_admin());
create policy returns_admin_update on public.return_requests for update to authenticated using(public.is_admin()) with check(public.is_admin());
grant select on public.return_requests to authenticated;
grant update(status,staff_note) on public.return_requests to authenticated;
create function public.request_return(p_order uuid,p_reason text default '') returns jsonb
language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); o public.orders; delivered timestamptz; existing public.return_requests;
begin
 if u is null then raise exception 'Sign in required'; end if;
 select * into o from public.orders where id=p_order and user_id=u for update;
 if not found then raise exception 'Order not found'; end if;
 select * into existing from public.return_requests where order_id=o.id;
 if found then return to_jsonb(existing)-'staff_note'; end if;
 if o.status<>'delivered' then raise exception 'Return requires a delivered order'; end if;
 select min(created_at) into delivered from public.order_status_history where order_id=o.id and status='delivered';
 if delivered is null then raise exception 'Delivery time unavailable'; end if;
 if now()<delivered or now()>=delivered+interval '24 hours' then raise exception 'Return window expired'; end if;
 if length(coalesce(p_reason,''))>2000 then raise exception 'Return reason too long'; end if;
 insert into public.return_requests(order_id,user_id,reason) values(o.id,u,trim(coalesce(p_reason,''))) returning * into existing;
 return to_jsonb(existing)-'staff_note';
end $$;
revoke all on function public.request_return(uuid,text) from public,anon;
grant execute on function public.request_return(uuid,text) to authenticated;
