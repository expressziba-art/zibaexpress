begin;
create function public.product_chat_inbox_details() returns jsonb language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(row_data order by latest desc,id),'[]'::jsonb) from (
 select c.id,m.created_at latest,jsonb_build_object(
 'id',c.id,'product_id',c.product_id,'subject',c.subject,'preview',m.body,'latest',m.created_at,
 'unread',(select count(*) from public.product_messages x where x.conversation_id=c.id and x.sender_id<>auth.uid() and x.read_at is null),
 'store_name',s.store_name,'avatar_url',case when auth.uid()=c.buyer_id then s.shop_logo_url else '' end,
 'display_name',case when auth.uid()=c.buyer_id then s.store_name else coalesce(nullif(u.raw_user_meta_data->>'full_name',''),'Customer') end,
 'product_name',c.product_snapshot->'name','voice_seconds',m.voice_seconds,'has_photo',m.image is not null) row_data
 from public.product_conversations c join public.seller_applications s on s.user_id=c.seller_id
 join auth.users u on u.id=c.buyer_id
 cross join lateral(select * from public.product_messages where conversation_id=c.id order by created_at desc,id desc limit 1)m
 where public.can_read_conversation(c.id)
 )q;
$$;
revoke all on function public.product_chat_inbox_details() from public,anon;
grant execute on function public.product_chat_inbox_details() to authenticated;
commit;
