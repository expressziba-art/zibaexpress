begin;
alter table public.buyer_questions add column buyer_read_at timestamptz;
create function public.buyer_inbox() returns table(target uuid,is_order boolean,subject text,recipient text,preview text,latest timestamptz,unread bigint)
language sql stable security definer set search_path='' as $$
 with messages as (
 select coalesce(q.order_id,q.product_id) target,q.order_id is not null is_order,q.subject,
 coalesce(s.store_name,'ZibaExpress') recipient,coalesce(q.answer,q.question) preview,
 coalesce(q.answered_at,q.created_at) latest,q.answer is not null and q.buyer_read_at is null unseen,q.id
 from public.buyer_questions q left join public.seller_applications s on s.user_id=q.seller_id where q.buyer_id=auth.uid())
 select target,is_order,subject,recipient,preview,latest,unread from (
 select distinct on (is_order,target) *,count(*) filter(where unseen) over(partition by is_order,target) unread
 from messages order by is_order,target,latest desc,id desc) t order by latest desc,target;
$$;
create function public.read_buyer_replies(p_ids uuid[]) returns void language sql security definer set search_path='' as $$
 update public.buyer_questions set buyer_read_at=now() where buyer_id=auth.uid() and id=any(p_ids) and answer is not null and buyer_read_at is null;
$$;
revoke all on function public.buyer_inbox(),public.read_buyer_replies(uuid[]) from public,anon;
grant execute on function public.buyer_inbox(),public.read_buyer_replies(uuid[]) to authenticated;
commit;
