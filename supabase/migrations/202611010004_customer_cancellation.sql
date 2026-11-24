-- A customer may cancel their own order until the store confirms it.
create or replace function public.cancel_customer_order(p_order uuid) returns void
language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); o public.orders;
begin
 if u is null then raise exception 'Sign in required'; end if;
 select * into o from public.orders where id=p_order and user_id=u for update;
 if not found then raise exception 'Order not found'; end if;
 if o.status='cancelled' then return; end if;
 if o.status<>'placed' then raise exception 'Order already processed; cancellation unavailable'; end if;
 perform 1 from public.product_variants
 where id in (select variant_id from public.order_items where order_id=o.id)
 order by id for update;
 update public.product_variants v set stock=v.stock+i.quantity
 from (select variant_id,sum(quantity)::int as quantity from public.order_items where order_id=o.id group by variant_id) i
 where v.id=i.variant_id;
 update public.orders set status='cancelled' where id=o.id;
 insert into public.order_status_history(order_id,status,actor) values(o.id,'cancelled',u);
 insert into public.audit_log(actor,operation,entity,record_id) values(u,'customer_cancel','orders',o.id::text);
end $$;
revoke all on function public.cancel_customer_order(uuid) from public,anon;
grant execute on function public.cancel_customer_order(uuid) to authenticated;
