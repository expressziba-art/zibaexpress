begin;
create or replace function public.read_product_messages(p_ids uuid[]) returns void
language plpgsql security definer set search_path='' as $$
begin
 update public.product_messages set read_at=coalesce(read_at,now())
 where id=any(p_ids) and sender_id<>auth.uid() and public.can_read_conversation(conversation_id);
 update public.notifications n set read_at=coalesce(n.read_at,now())
 where n.user_id=auth.uid() and n.read_at is null and n.event_key='product_message'
 and n.conversation_id in(select conversation_id from public.product_messages where id=any(p_ids) and sender_id<>auth.uid() and public.can_read_conversation(conversation_id))
 and not exists(select from public.product_messages m where m.conversation_id=n.conversation_id and m.sender_id<>auth.uid() and m.read_at is null);
 update public.seller_notifications n set read_at=coalesce(n.read_at,now())
 where n.seller_id=auth.uid() and n.read_at is null and n.kind='question'
 and n.target_id in(select conversation_id from public.product_messages where id=any(p_ids) and sender_id<>auth.uid() and public.can_read_conversation(conversation_id))
 and not exists(select from public.product_messages m where m.conversation_id=n.target_id and m.sender_id<>auth.uid() and m.read_at is null);
end $$;
commit;
