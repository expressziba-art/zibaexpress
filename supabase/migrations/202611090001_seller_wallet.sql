begin;
-- IQD whole units. Seller shipping debit is separate from customer delivery fees.
create table public.seller_wallet_settings (
 id boolean primary key default true check(id), commission_bps integer not null default 0 check(commission_bps between 0 and 10000),
 shipping_fee bigint not null default 0 check(shipping_fee between 0 and 100000000), updated_at timestamptz not null default now()
);
insert into public.seller_wallet_settings(id) values(true);
create table public.seller_wallet_terms (
 order_id uuid primary key references public.orders, commission_bps integer not null, shipping_fee bigint not null
);
create table public.seller_wallet_items (
 item_id uuid primary key references public.order_items, seller_id uuid references public.seller_applications(user_id)
);
-- Snapshot ownership and rates; later product edits cannot transfer earnings.
insert into public.seller_wallet_terms select id,0,0 from public.orders;
insert into public.seller_wallet_items select i.id,p.seller_id from public.order_items i join public.product_variants v on v.id=i.variant_id join public.products p on p.id=v.product_id;
create function public.wallet_capture_item() returns trigger language plpgsql security definer set search_path='' as $$
begin
 insert into public.seller_wallet_terms select new.order_id,commission_bps,shipping_fee from public.seller_wallet_settings where id on conflict do nothing;
 insert into public.seller_wallet_items select new.id,p.seller_id from public.product_variants v join public.products p on p.id=v.product_id where v.id=new.variant_id;
 return new;
end $$;
create trigger wallet_capture_item after insert on public.order_items for each row execute function public.wallet_capture_item();
create table public.seller_cod_receipts (
 order_id uuid primary key references public.orders, amount bigint not null check(amount>=0), reference text not null check(length(trim(reference)) between 3 and 200), actor uuid not null, created_at timestamptz not null default now()
);
create table public.seller_wallet_ledger (
 id uuid primary key default gen_random_uuid(), seller_id uuid not null references public.seller_applications(user_id), order_id uuid not null references public.orders,
 kind text not null check(kind in ('settlement','reversal')), gross bigint not null, discount bigint not null, commission bigint not null, shipping bigint not null,
 net bigint generated always as (gross-discount-commission-shipping) stored, created_at timestamptz not null default now(), actor uuid,
 unique(order_id,seller_id,kind)
);
create table public.seller_withdrawals (
 id uuid primary key default gen_random_uuid(), seller_id uuid not null references public.seller_applications(user_id), amount bigint not null check(amount>0),
 request_key uuid not null unique, destination text not null check(length(trim(destination)) between 5 and 500),
 status text not null default 'requested' check(status in ('requested','paid','rejected','cancelled')), reference text not null default '', note text not null default '',
 created_at timestamptz not null default now(), resolved_at timestamptz, actor uuid
);
create index wallet_seller_date on public.seller_wallet_ledger(seller_id,created_at);
create index withdrawals_seller_date on public.seller_withdrawals(seller_id,created_at);
alter table public.seller_wallet_settings enable row level security;
alter table public.seller_wallet_terms enable row level security;
alter table public.seller_wallet_items enable row level security;
alter table public.seller_cod_receipts enable row level security;
alter table public.seller_wallet_ledger enable row level security;
alter table public.seller_withdrawals enable row level security;
revoke all on public.seller_wallet_settings,public.seller_wallet_terms,public.seller_wallet_items,public.seller_cod_receipts,public.seller_wallet_ledger,public.seller_withdrawals from public,anon,authenticated;
grant select on public.seller_wallet_settings,public.seller_wallet_ledger,public.seller_withdrawals,public.seller_cod_receipts to authenticated;
create policy wallet_settings_read on public.seller_wallet_settings for select to authenticated using(true);
create policy wallet_ledger_read on public.seller_wallet_ledger for select to authenticated using(seller_id=auth.uid() or public.is_admin());
create policy wallet_withdrawals_read on public.seller_withdrawals for select to authenticated using(seller_id=auth.uid() or public.is_admin());
create policy wallet_receipts_admin on public.seller_cod_receipts for select to authenticated using(public.is_admin());
-- Allocate coupon discount across sellers plus platform items, with exact remainder on last group.
create function public.wallet_order_amounts(p_order uuid) returns table(seller_id uuid,gross bigint,discount bigint,commission bigint,shipping bigint,net bigint)
language sql stable security definer set search_path='' as $$
 with g as (select w.seller_id,sum(i.unit_price*i.quantity)::bigint gross from public.order_items i join public.seller_wallet_items w on w.item_id=i.id where i.order_id=p_order group by w.seller_id),
 a as (select g.*,o.discount od, floor(g.gross::numeric*o.discount/nullif(o.subtotal,0))::bigint d,row_number() over(order by g.seller_id nulls last) rn,count(*) over() cnt from g join public.orders o on o.id=p_order),
 b as(select a.*,coalesce(d,0)+case when rn=cnt then od-coalesce(sum(d) over(),0) else 0 end disc from a),
 c as(select b.seller_id,b.gross,b.disc::bigint discount,floor((b.gross-b.disc)::numeric*t.commission_bps/10000)::bigint commission,t.shipping_fee shipping from b join public.seller_wallet_terms t on t.order_id=p_order)
 select c.*,c.gross-c.discount-c.commission-c.shipping from c where c.seller_id is not null
$$;
create function public.wallet_available(p_seller uuid) returns bigint language sql stable security definer set search_path='' as $$
 select coalesce((select sum(net) from public.seller_wallet_ledger where seller_id=p_seller),0)::bigint-coalesce((select sum(amount) from public.seller_withdrawals where seller_id=p_seller and status in ('requested','paid')),0)::bigint
$$;
create function public.admin_wallet_settings(p_commission_bps integer,p_shipping bigint) returns void language plpgsql security definer set search_path='' as $$
begin
 if not public.is_admin() then raise exception 'Admin required'; end if;
 update public.seller_wallet_settings set commission_bps=p_commission_bps,shipping_fee=p_shipping,updated_at=now() where id;
 insert into public.audit_log(actor,operation,entity,record_id) values(auth.uid(),'wallet:settings','seller_wallet_settings','true');
end $$;
create function public.admin_reconcile_cod(p_order uuid,p_amount bigint,p_reference text) returns void language plpgsql security definer set search_path='' as $$
declare o public.orders;
begin
 if not public.is_admin() then raise exception 'Admin required'; end if;
 select * into o from public.orders where id=p_order for update;
 if not found or o.payment_method<>'cod' or o.status<>'delivered' then raise exception 'Delivered COD order required'; end if;
 if p_amount is null or p_amount<>o.total then raise exception 'Received amount must equal the full customer order total, including delivery'; end if;
 insert into public.seller_cod_receipts(order_id,amount,reference,actor) values(p_order,p_amount,trim(p_reference),auth.uid());
 insert into public.audit_log(actor,operation,entity,record_id) values(auth.uid(),'wallet:cod_reconciled','orders',p_order::text);
end $$;
create function public.admin_settle_seller(p_order uuid,p_seller uuid) returns void language plpgsql security definer set search_path='' as $$
declare o public.orders; delivered timestamptz; a record;
begin
 if not public.is_admin() then raise exception 'Admin required'; end if;
 select * into o from public.orders where id=p_order for update;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_seller::text,194));
 if o.status is distinct from 'delivered' then raise exception 'Delivered order required'; end if;
 select min(created_at) into delivered from public.order_status_history where order_id=p_order and status='delivered';
 if delivered is null or now()<delivered+interval '24 hours' then raise exception 'The 24-hour return window has not ended'; end if;
 if exists(select 1 from public.return_requests where order_id=p_order and status<>'rejected') then raise exception 'Resolve the return before settlement'; end if;
 if not exists(select 1 from public.seller_cod_receipts where order_id=p_order and amount=o.total) then raise exception 'Reconcile the collected COD payment first'; end if;
 select * into a from public.wallet_order_amounts(p_order) where seller_id=p_seller;
 if not found then raise exception 'Seller has no items in this order'; end if;
 insert into public.seller_wallet_ledger(seller_id,order_id,kind,gross,discount,commission,shipping,actor) values(p_seller,p_order,'settlement',a.gross,a.discount,a.commission,a.shipping,auth.uid());
 insert into public.audit_log(actor,operation,entity,record_id) values(auth.uid(),'wallet:settled','orders',p_order::text);
end $$;
-- Full-order returns reverse the original seller credit and all its deductions exactly once.
create function public.wallet_reverse_order() returns trigger language plpgsql security definer set search_path='' as $$
declare oid uuid; e record;
begin
 if tg_table_name='orders' then
  if new.status::text not in ('returned','refunded') then return new; end if; oid:=new.id;
 else
  if new.status<>'refunded' then return new; end if; oid:=new.order_id;
 end if;
 for e in select * from public.seller_wallet_ledger where order_id=oid and kind='settlement' order by seller_id loop
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(e.seller_id::text,194));
  insert into public.seller_wallet_ledger(seller_id,order_id,kind,gross,discount,commission,shipping,actor) values(e.seller_id,oid,'reversal',-e.gross,-e.discount,-e.commission,-e.shipping,auth.uid()) on conflict do nothing;
  if public.wallet_available(e.seller_id)<0 then
   update public.seller_withdrawals set status='cancelled',note='Cancelled after a returned/refunded order changed the available balance',resolved_at=now(),actor=auth.uid() where seller_id=e.seller_id and status='requested';
  end if;
 end loop;
 return new;
end $$;
create trigger wallet_reverse_order after update of status on public.orders for each row execute function public.wallet_reverse_order();
create trigger wallet_reverse_return after update of status on public.return_requests for each row execute function public.wallet_reverse_order();
create function public.seller_request_withdrawal(p_amount bigint,p_destination text,p_key uuid) returns uuid language plpgsql security definer set search_path='' as $$
declare wid uuid;
begin
 if not exists(select 1 from public.seller_applications where user_id=auth.uid() and status='approved') then raise exception 'Approved seller required'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(auth.uid()::text,194));
 select id into wid from public.seller_withdrawals where request_key=p_key and seller_id=auth.uid();
 if found then return wid; end if;
 if p_amount is null or p_amount<=0 or p_amount>public.wallet_available(auth.uid()) then raise exception 'Amount exceeds available funds'; end if;
 insert into public.seller_withdrawals(seller_id,amount,destination,request_key) values(auth.uid(),p_amount,trim(p_destination),p_key) returning id into wid;
 return wid;
end $$;
create function public.admin_resolve_withdrawal(p_id uuid,p_action text,p_reference text default '',p_note text default '') returns void language plpgsql security definer set search_path='' as $$
declare w public.seller_withdrawals; sid uuid;
begin
 if not public.is_admin() then raise exception 'Admin required'; end if;
 select seller_id into sid from public.seller_withdrawals where id=p_id;
 if sid is null then raise exception 'Withdrawal unavailable'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(sid::text,194));
 select * into w from public.seller_withdrawals where id=p_id for update;
 if w.status<>'requested' then raise exception 'Already resolved'; end if;
 if p_action is null or p_action not in ('paid','rejected') then raise exception 'Invalid action'; end if;
 if length(coalesce(p_reference,''))>200 or length(coalesce(p_note,''))>500 then raise exception 'Reference or note too long'; end if;
 if p_action='paid' and (length(trim(coalesce(p_reference,'')))<3 or public.wallet_available(sid)<0) then raise exception 'Payment reference and sufficient balance required'; end if;
 if p_action='rejected' and length(trim(coalesce(p_note,'')))<3 then raise exception 'Rejection reason required'; end if;
 update public.seller_withdrawals set status=p_action,reference=trim(coalesce(p_reference,'')),note=trim(coalesce(p_note,'')),resolved_at=now(),actor=auth.uid() where id=p_id;
 insert into public.audit_log(actor,operation,entity,record_id) values(auth.uid(),'wallet:withdrawal_'||p_action,'seller_withdrawals',p_id::text);
end $$;
create function public.seller_wallet() returns jsonb language plpgsql stable security definer set search_path='' as $$
declare u uuid:=auth.uid(); pending jsonb; entries jsonb; withdrawals jsonb;
begin
 if u is null then raise exception 'Sign in required'; end if;
 select coalesce(jsonb_agg(to_jsonb(q) order by q.created_at desc),'[]') into pending from (
 select o.id order_id,o.number,o.status,o.created_at,a.*,exists(select 1 from public.seller_cod_receipts r where r.order_id=o.id) cod_received,
 (select min(h.created_at)+interval '24 hours' from public.order_status_history h where h.order_id=o.id and h.status='delivered') release_after,
 exists(select 1 from public.return_requests r where r.order_id=o.id and r.status<>'rejected') return_hold
 from public.orders o cross join lateral public.wallet_order_amounts(o.id) a
 where a.seller_id=u and o.status not in ('cancelled','returned','refunded') and not exists(select 1 from public.seller_wallet_ledger l where l.order_id=o.id and l.seller_id=u and l.kind='settlement')
 ) q;
 select coalesce(jsonb_agg(to_jsonb(q) order by q.created_at desc),'[]') into entries from(select l.*,o.number from public.seller_wallet_ledger l join public.orders o on o.id=l.order_id where l.seller_id=u) q;
 select coalesce(jsonb_agg(to_jsonb(w) order by w.created_at desc),'[]') into withdrawals from public.seller_withdrawals w where w.seller_id=u;
 return jsonb_build_object('available',public.wallet_available(u),'pending',pending,'entries',entries,'withdrawals',withdrawals,'settings',(select to_jsonb(s) from public.seller_wallet_settings s where id));
end $$;
create function public.admin_wallet_queue() returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 if not public.is_admin() then raise exception 'Admin required'; end if;
 return (select coalesce(jsonb_agg(to_jsonb(q) order by q.created_at),'[]') from (
 select o.id order_id,o.number,o.status,o.total,o.created_at,a.*,s.store_name,exists(select 1 from public.seller_cod_receipts r where r.order_id=o.id) cod_received,
 (select min(h.created_at)+interval '24 hours' from public.order_status_history h where h.order_id=o.id and h.status='delivered') release_after,
 exists(select 1 from public.return_requests r where r.order_id=o.id and r.status<>'rejected') return_hold
 from public.orders o cross join lateral public.wallet_order_amounts(o.id) a join public.seller_applications s on s.user_id=a.seller_id
 where o.status='delivered' and not exists(select 1 from public.seller_wallet_ledger l where l.order_id=o.id and l.seller_id=a.seller_id and l.kind='settlement')
 ) q);
end $$;
revoke all on function public.wallet_capture_item(),public.wallet_order_amounts(uuid),public.wallet_available(uuid),public.wallet_reverse_order() from public,anon,authenticated;
revoke all on function public.admin_wallet_settings(integer,bigint),public.admin_reconcile_cod(uuid,bigint,text),public.admin_settle_seller(uuid,uuid),public.seller_request_withdrawal(bigint,text,uuid),public.admin_resolve_withdrawal(uuid,text,text,text),public.seller_wallet(),public.admin_wallet_queue() from public,anon;
grant execute on function public.admin_wallet_settings(integer,bigint),public.admin_reconcile_cod(uuid,bigint,text),public.admin_settle_seller(uuid,uuid),public.seller_request_withdrawal(bigint,text,uuid),public.admin_resolve_withdrawal(uuid,text,text,text),public.seller_wallet(),public.admin_wallet_queue() to authenticated;
commit;
