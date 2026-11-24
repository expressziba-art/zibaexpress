-- TEST ONLY: mark order #ZE-1 delivered to test returns.
-- Runs in the trusted Supabase SQL Editor. No customer/admin role changes.
-- Refuses orders containing anything except the fictional checkout test item.
-- Re-running after delivery does not reset the 24-hour return clock.
begin;
do $$
declare target public.orders; next_status public.order_status; steps public.order_status[] := array['placed','confirmed','preparing','shipped','out_for_delivery','delivered']::public.order_status[]; pos integer;
begin
 select * into target from public.orders where number=1 for update;
 if not found then raise exception 'Test order #ZE-1 not found'; end if;
 if not exists(select 1 from public.order_items where order_id=target.id)
 or exists(select 1 from public.order_items i left join public.product_variants v on v.id=i.variant_id where i.order_id=target.id and v.sku is distinct from 'ZIBA-CHECKOUT-TEST') then
  raise exception 'Order #ZE-1 is not exclusively the fictional checkout test product';
 end if;
 if target.status='delivered' then return; end if;
 pos:=array_position(steps,target.status);
 if pos is null then raise exception 'Cannot deliver this test order from status %',target.status; end if;
 foreach next_status in array steps[pos+1:6] loop
  update public.orders set status=next_status where id=target.id;
  insert into public.order_status_history(order_id,status) values(target.id,next_status);
  insert into public.audit_log(operation,entity,record_id) values('test_delivery_simulation:'||next_status,'orders',target.id::text);
 end loop;
end $$;
commit;
select number,status from public.orders where number=1;
