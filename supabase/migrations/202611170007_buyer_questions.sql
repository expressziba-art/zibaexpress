begin;
create table public.buyer_questions(
 id uuid primary key default gen_random_uuid(),
 buyer_id uuid not null references auth.users,
 seller_id uuid references public.seller_applications(user_id),
 product_id uuid references public.products,
 order_id uuid references public.orders,
 subject text not null,
 topic text not null check(topic in ('product','pickup','delivery','refund','other')),
 question text not null check(length(trim(question)) between 1 and 2000),
 answer text check(length(trim(answer)) between 1 and 2000),
 created_at timestamptz not null default now(), answered_at timestamptz,
 check((topic='product' and product_id is not null and order_id is null) or
 (topic<>'product' and order_id is not null and product_id is null and seller_id is null))
);
create index buyer_question_product on public.buyer_questions(buyer_id,product_id,created_at desc);
create index buyer_question_order on public.buyer_questions(buyer_id,order_id,created_at desc);
create index buyer_question_queue on public.buyer_questions(seller_id,answered_at,created_at desc);
alter table public.buyer_questions enable row level security;
revoke all on public.buyer_questions from public,anon,authenticated;
grant select on public.buyer_questions to authenticated;
create policy question_read on public.buyer_questions for select to authenticated using(
 buyer_id=auth.uid() or
 (seller_id=auth.uid() and exists(select 1 from public.seller_applications s where s.user_id=auth.uid() and s.status='approved')) or
 (seller_id is null and public.is_admin())
);
create function public.ask_buyer_question(p_target uuid,p_topic text,p_question text) returns uuid
language plpgsql security definer set search_path='' as $$
declare buyer uuid:=auth.uid(); seller uuid; title text; result uuid;
begin
 if buyer is null then raise exception 'Sign in required'; end if;
 if p_topic='product' then
 select p.seller_id,coalesce(p.name->>'en',p.slug) into seller,title from public.products p where p.id=p_target and p.active
 and (p.seller_id is null or exists(select 1 from public.seller_applications s where s.user_id=p.seller_id and s.status='approved'));
 if not found then raise exception 'Product unavailable'; end if;
 insert into public.buyer_questions(buyer_id,seller_id,product_id,subject,topic,question)
 values(buyer,seller,p_target,title,p_topic,trim(p_question)) returning id into result;
 else
 select '#ZE-'||o.number into title from public.orders o where o.id=p_target and o.user_id=buyer;
 if not found then raise exception 'Order unavailable'; end if;
 insert into public.buyer_questions(buyer_id,order_id,subject,topic,question)
 values(buyer,p_target,title,p_topic,trim(p_question)) returning id into result;
 end if;
 return result;
end $$;
create function public.answer_buyer_question(p_id uuid,p_answer text) returns void
language plpgsql security definer set search_path='' as $$
begin
 if auth.uid() is null or nullif(trim(p_answer),'') is null then raise exception 'Reply required'; end if;
 update public.buyer_questions q set answer=trim(p_answer),answered_at=now()
 where q.id=p_id and q.answer is null and
 ((q.seller_id=auth.uid() and exists(select 1 from public.seller_applications s where s.user_id=auth.uid() and s.status='approved'))
 or (q.seller_id is null and public.is_admin()));
 if not found then raise exception 'Question unavailable or already answered'; end if;
end $$;
revoke all on function public.ask_buyer_question(uuid,text,text),public.answer_buyer_question(uuid,text) from public,anon;
grant execute on function public.ask_buyer_question(uuid,text,text),public.answer_buyer_question(uuid,text) to authenticated;
commit;
