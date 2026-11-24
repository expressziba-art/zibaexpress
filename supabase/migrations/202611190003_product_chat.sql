begin;
create table public.product_conversations(
 id uuid primary key default gen_random_uuid(), buyer_id uuid not null references auth.users,
 seller_id uuid not null references public.seller_applications(user_id), product_id uuid not null references public.products,
 subject text not null, created_at timestamptz not null default now(), unique(buyer_id,seller_id,product_id)
);
create table public.product_messages(
 id uuid primary key default gen_random_uuid(), conversation_id uuid not null references public.product_conversations,
 sender_id uuid not null references auth.users, client_id uuid not null,
 body text not null default '' check(length(body)<=2000), image text,
 created_at timestamptz not null default now(), read_at timestamptz,
 check(length(trim(body))>0 or image is not null), unique(sender_id,client_id)
);
create index product_messages_thread on public.product_messages(conversation_id,created_at,id);
create function public.can_read_conversation(p_id uuid) returns boolean language sql stable security definer set search_path='' as $$
 select exists(select from public.product_conversations c where c.id=p_id and
 (c.buyer_id=auth.uid() or (c.seller_id=auth.uid() and exists(select from public.seller_applications s where s.user_id=c.seller_id and s.status='approved'))));
$$;
alter table public.product_conversations enable row level security;
alter table public.product_messages enable row level security;
revoke all on public.product_conversations,public.product_messages from public,anon,authenticated;
grant select on public.product_conversations,public.product_messages to authenticated;
create policy conversation_participant on public.product_conversations for select to authenticated using(public.can_read_conversation(id));
create policy message_participant on public.product_messages for select to authenticated using(public.can_read_conversation(conversation_id));

-- Preserve every previous question and answer, including their read timestamps.
insert into public.product_conversations(buyer_id,seller_id,product_id,subject)
 select distinct on(buyer_id,seller_id,product_id) buyer_id,seller_id,product_id,subject from public.buyer_questions where seller_id is not null order by buyer_id,seller_id,product_id,created_at;
insert into public.product_messages(id,conversation_id,sender_id,client_id,body,created_at,read_at)
 select q.id,c.id,q.buyer_id,q.id,q.question,q.created_at,q.seller_read_at from public.buyer_questions q join public.product_conversations c using(buyer_id,seller_id,product_id);
insert into public.product_messages(conversation_id,sender_id,client_id,body,image,created_at,read_at)
 select c.id,q.seller_id,q.id,q.answer,q.answer_image,q.answered_at,q.buyer_read_at from public.buyer_questions q join public.product_conversations c using(buyer_id,seller_id,product_id) where q.answer is not null;

create function public.open_product_conversation(p_product uuid default null,p_conversation uuid default null) returns uuid language plpgsql security definer set search_path='' as $$
declare result uuid; seller uuid; title text;
begin
 if auth.uid() is null then raise exception 'Sign in required'; end if;
 if p_conversation is not null then
  select c.id into result from public.product_conversations c where c.id=p_conversation;
  if result is null then select c.id into result from public.buyer_questions q join public.product_conversations c using(buyer_id,seller_id,product_id) where q.id=p_conversation; end if;
  if result is null or not public.can_read_conversation(result) then raise exception 'Conversation unavailable';end if;
  return result;
 end if;
 select p.seller_id,coalesce(p.name->>'en',p.slug) into seller,title from public.products p join public.seller_applications s on s.user_id=p.seller_id where p.id=p_product and p.active and s.status='approved';
 if seller is null or seller=auth.uid() then raise exception 'Store unavailable';end if;
 insert into public.product_conversations(buyer_id,seller_id,product_id,subject) values(auth.uid(),seller,p_product,title) on conflict(buyer_id,seller_id,product_id) do update set subject=excluded.subject returning id into result;
 return result;
end $$;

create function public.send_product_message(p_conversation uuid,p_client uuid,p_body text,p_image text default null) returns uuid language plpgsql security definer set search_path='' as $$
declare existing public.product_messages; result uuid;
begin
 if not public.can_read_conversation(p_conversation) then raise exception 'Conversation unavailable';end if;
 if not exists(select from public.product_conversations c join public.seller_applications s on s.user_id=c.seller_id where c.id=p_conversation and s.status='approved') then raise exception 'Store unavailable';end if;
 -- Serialize retries of the same client operation, including a lost successful response.
 perform pg_advisory_xact_lock(hashtextextended(auth.uid()::text||p_client::text,0));
 select * into existing from public.product_messages where sender_id=auth.uid() and client_id=p_client;
 if found then
  if existing.conversation_id<>p_conversation or existing.body<>trim(coalesce(p_body,'')) or existing.image is distinct from p_image then raise exception 'Retry payload changed';end if;
  return existing.id;
 end if;
 if p_image is not null and (split_part(p_image,'/',1)<>p_conversation::text or split_part(p_image,'/',2)<>auth.uid()::text or not exists(select from storage.objects where bucket_id='chat-photos' and name=p_image)) then raise exception 'Invalid attachment';end if;
 insert into public.product_messages(conversation_id,sender_id,client_id,body,image) values(p_conversation,auth.uid(),p_client,trim(coalesce(p_body,'')),p_image) returning id into result;
 return result;
end $$;
create function public.read_product_messages(p_ids uuid[]) returns void language sql security definer set search_path='' as $$
 update public.product_messages set read_at=coalesce(read_at,now()) where id=any(p_ids) and sender_id<>auth.uid() and public.can_read_conversation(conversation_id);
$$;
create function public.product_chat_inbox() returns table(id uuid,product_id uuid,subject text,preview text,latest timestamptz,unread bigint) language sql stable security definer set search_path='' as $$
 select c.id,c.product_id,c.subject,m.body,m.created_at,(select count(*) from public.product_messages x where x.conversation_id=c.id and x.sender_id<>auth.uid() and x.read_at is null)
 from public.product_conversations c cross join lateral(select body,created_at from public.product_messages where conversation_id=c.id order by created_at desc,id desc limit 1)m
 where public.can_read_conversation(c.id) order by m.created_at desc,c.id;
$$;
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types) values('chat-photos','chat-photos',false,5242880,array['image/jpeg','image/png','image/webp']);
create policy chat_photo_upload on storage.objects for insert to authenticated with check(bucket_id='chat-photos' and split_part(name,'/',2)=auth.uid()::text and exists(select from public.product_conversations c where c.id::text=split_part(name,'/',1) and public.can_read_conversation(c.id)));
create policy chat_photo_read on storage.objects for select to authenticated using(bucket_id='chat-photos' and exists(select from public.product_conversations c where c.id::text=split_part(name,'/',1) and public.can_read_conversation(c.id)));

create table public.chat_reports(id uuid primary key default gen_random_uuid(),message_id uuid not null references public.product_messages,reporter_id uuid not null references auth.users,reason text not null check(length(trim(reason)) between 1 and 500),created_at timestamptz not null default now(),resolved_at timestamptz,unique(message_id,reporter_id));
alter table public.chat_reports enable row level security;
revoke all on public.chat_reports from public,anon,authenticated;
grant select on public.chat_reports to authenticated;
create policy chat_reports_admin on public.chat_reports for select to authenticated using(public.is_admin());
create function public.report_product_message(p_message uuid,p_reason text) returns void language plpgsql security definer set search_path='' as $$
begin
 if not exists(select from public.product_messages where id=p_message and sender_id<>auth.uid() and public.can_read_conversation(conversation_id)) then raise exception 'Message unavailable';end if;
 insert into public.chat_reports(message_id,reporter_id,reason) values(p_message,auth.uid(),trim(p_reason)) on conflict(message_id,reporter_id) do nothing;
end $$;
create function public.resolve_chat_report(p_id uuid) returns void language plpgsql security definer set search_path='' as $$
begin
 if not public.is_admin() then raise exception 'Admin required';end if;
 update public.chat_reports set resolved_at=now() where id=p_id;
end $$;
create function public.admin_chat_reports() returns table(id uuid,reason text,body text,created_at timestamptz,subject text,image text,bucket text) language sql stable security definer set search_path='' as $$
 select r.id,r.reason,m.body,r.created_at,c.subject,m.image,case when split_part(m.image,'/',1)=c.id::text then 'chat-photos' else 'conversation-photos' end from public.chat_reports r join public.product_messages m on m.id=r.message_id join public.product_conversations c on c.id=m.conversation_id where public.is_admin() and r.resolved_at is null order by r.created_at limit 100;
$$;

insert into public.customer_notification_settings(event_key,label,description,sort_order) values('product_message','Seller messages','A seller sends a message in a product conversation.',190);
alter table public.notifications add column conversation_id uuid references public.product_conversations;
create function public.product_message_notification() returns trigger language plpgsql security definer set search_path='' as $$
declare c public.product_conversations;
begin
 select * into c from public.product_conversations where id=new.conversation_id;
 if new.sender_id=c.buyer_id then
 insert into public.seller_notifications(seller_id,kind,target_id,title) values(c.seller_id,'question',c.id,'New product question');
 else
 insert into public.notifications(user_id,conversation_id,event_key,title) values(c.buyer_id,c.id,'product_message','{"en":"New message from your seller","ar":"رسالة جديدة من البائع","ckb":"نامەیەکی نوێ لە فرۆشیارەکەت"}');
 end if;
 return new;
end $$;
create trigger product_message_notification after insert on public.product_messages for each row execute function public.product_message_notification();
create or replace function public.queue_order_push() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if new.order_id is not null or new.conversation_id is not null then insert into public.push_outbox(notification_id) values(new.id) on conflict do nothing;end if;return new;
end $$;

-- Old clients remain readable: mirror their questions and single replies into chat.
create function public.mirror_legacy_question() returns trigger language plpgsql security definer set search_path='' as $$
declare cid uuid;
begin
 if new.seller_id is null then return new;end if;
 insert into public.product_conversations(buyer_id,seller_id,product_id,subject) values(new.buyer_id,new.seller_id,new.product_id,new.subject) on conflict(buyer_id,seller_id,product_id) do update set subject=excluded.subject returning id into cid;
 insert into public.product_messages(id,conversation_id,sender_id,client_id,body,created_at,read_at) values(new.id,cid,new.buyer_id,new.id,new.question,new.created_at,new.seller_read_at) on conflict(sender_id,client_id) do update set read_at=excluded.read_at;
 if new.answer is not null then insert into public.product_messages(conversation_id,sender_id,client_id,body,image,created_at,read_at) values(cid,new.seller_id,new.id,new.answer,new.answer_image,new.answered_at,new.buyer_read_at) on conflict(sender_id,client_id) do update set image=excluded.image,read_at=excluded.read_at;end if;
 return new;
end $$;
drop trigger seller_notification_question on public.buyer_questions;
create trigger mirror_legacy_question after insert or update on public.buyer_questions for each row execute function public.mirror_legacy_question();

revoke all on function public.can_read_conversation(uuid),public.open_product_conversation(uuid,uuid),public.send_product_message(uuid,uuid,text,text),public.read_product_messages(uuid[]),public.product_chat_inbox(),public.report_product_message(uuid,text),public.resolve_chat_report(uuid),public.admin_chat_reports(),public.product_message_notification(),public.mirror_legacy_question() from public,anon;
grant execute on function public.can_read_conversation(uuid),public.open_product_conversation(uuid,uuid),public.send_product_message(uuid,uuid,text,text),public.read_product_messages(uuid[]),public.product_chat_inbox(),public.report_product_message(uuid,text),public.resolve_chat_report(uuid),public.admin_chat_reports() to authenticated;
create policy reported_message_admin on public.product_messages for select to authenticated using(public.is_admin() and exists(select from public.chat_reports r where r.message_id=product_messages.id));
create policy reported_photo_admin on storage.objects for select to authenticated using(public.is_admin() and bucket_id in('chat-photos','conversation-photos') and exists(select from public.product_messages m join public.chat_reports r on r.message_id=m.id where m.image=name));
commit;
