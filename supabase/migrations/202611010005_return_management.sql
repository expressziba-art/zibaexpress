begin;
alter table public.return_requests add column if not exists customer_note text not null default '' check(length(customer_note)<=2000);
alter table public.return_requests add column if not exists updated_at timestamptz not null default now();
alter table public.return_requests drop constraint if exists return_requests_status_check;
alter table public.return_requests add constraint return_requests_status_check check(status in ('requested','approved','rejected','collection_scheduled','received','refunded'));
-- All staff status changes now pass through the transition RPC.
revoke update on public.return_requests from authenticated;
revoke update(status,staff_note) on public.return_requests from authenticated;
alter table public.notifications add column if not exists return_status text;

create or replace function public.manage_return(p_id uuid,p_status text,p_note text default '') returns void
language plpgsql security definer set search_path='' as $$
declare r public.return_requests; o public.orders; oid uuid;
begin
 if not public.is_admin() then raise exception 'Forbidden'; end if;
 if length(coalesce(p_note,''))>2000 then raise exception 'Note too long'; end if;
 select order_id into oid from public.return_requests where id=p_id;
 if not found then raise exception 'Return request not found'; end if;
 -- Same lock order as customer request/cancellation and admin fulfillment.
 select * into o from public.orders where id=oid for update;
 select * into r from public.return_requests where id=p_id for update;
 if p_status<>r.status and not (
  (r.status='requested' and p_status in ('approved','rejected')) or
  (r.status='approved' and p_status in ('collection_scheduled','received')) or
  (r.status='collection_scheduled' and p_status='received') or
  (r.status='received' and p_status='refunded')
 ) then raise exception 'Invalid return transition. Refresh the request.'; end if;
 if p_status='rejected' and length(trim(coalesce(p_note,'')))=0 then raise exception 'Explain the decision to the customer'; end if;
 if p_status='collection_scheduled' and length(trim(coalesce(p_note,'')))=0 then raise exception 'Enter collection arrangements'; end if;
 if p_status<>r.status and p_status='received' then
  if o.status='delivered' then perform public.set_order_status(o.id,'returned');
  elsif o.status<>'returned' then raise exception 'Order is not ready to receive a return'; end if;
 end if;
 if p_status<>r.status and p_status='refunded' then
  if o.status='returned' then perform public.set_order_status(o.id,'refunded');
  elsif o.status<>'refunded' then raise exception 'Receive the product before recording a refund'; end if;
 end if;
 if p_status=r.status and coalesce(p_note,'')=r.customer_note then return; end if;
 update public.return_requests set status=p_status,customer_note=trim(coalesce(p_note,'')),updated_at=now() where id=r.id;
 insert into public.audit_log(actor,operation,entity,record_id) values(auth.uid(),'return:'||p_status,'return_requests',r.id::text);
end $$;
revoke all on function public.manage_return(uuid,text,text) from public,anon;
grant execute on function public.manage_return(uuid,text,text) to authenticated;

create or replace function public.notify_return_status() returns trigger
language plpgsql security definer set search_path='' as $$
declare n bigint; fulfilled public.order_status;
begin
 if new.status=old.status or not exists(select 1 from public.profiles where id=new.user_id and order_updates) then return new; end if;
 -- Receiving/refunding already emits the corresponding fulfillment update.
 fulfilled:=case new.status when 'received' then 'returned'::public.order_status when 'refunded' then 'refunded'::public.order_status else null end;
 if fulfilled is not null and exists(select 1 from public.notifications where order_id=new.order_id and order_status=fulfilled and created_at=now()) then return new; end if;
 select number into n from public.orders where id=new.order_id;
 insert into public.notifications(user_id,order_id,order_number,return_status,title)
 values(new.user_id,new.order_id,n,new.status,jsonb_build_object('en',format('Return for #ZE-%s updated',n)));
 return new;
end $$;
revoke all on function public.notify_return_status() from public;
drop trigger if exists return_status_notification on public.return_requests;
create trigger return_status_notification after update of status on public.return_requests for each row execute function public.notify_return_status();
commit;
