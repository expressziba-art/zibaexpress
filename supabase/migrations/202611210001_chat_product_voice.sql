begin;
alter table public.product_conversations add column product_snapshot jsonb not null default '{}';
create function public.capture_chat_product() returns trigger language plpgsql security definer set search_path='' as $$
begin
 select jsonb_build_object('name',p.name,'image_url',p.image_url,'product_id',p.id,'price',(select min(v.price) from public.product_variants v where v.product_id=p.id and v.active)) into new.product_snapshot from public.products p where p.id=new.product_id;
 return new;
end $$;
create trigger capture_chat_product before insert on public.product_conversations for each row execute function public.capture_chat_product();
update public.product_conversations c set product_snapshot=jsonb_build_object('name',p.name,'image_url',p.image_url,'product_id',p.id,'price',(select min(v.price) from public.product_variants v where v.product_id=p.id and v.active)) from public.products p where p.id=c.product_id;
alter table public.product_messages add column voice_path text, add column voice_seconds numeric check(voice_seconds>0 and voice_seconds<=120);
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types) values('chat-voice','chat-voice',false,3840044,array['audio/wav','audio/x-wav']);
create policy chat_voice_upload on storage.objects for insert to authenticated with check(bucket_id='chat-voice' and split_part(name,'/',2)=auth.uid()::text and exists(select from public.product_conversations c where c.id::text=split_part(name,'/',1) and public.can_read_conversation(c.id)));
create policy chat_voice_read on storage.objects for select to authenticated using(bucket_id='chat-voice' and exists(select from public.product_conversations c where c.id::text=split_part(name,'/',1) and public.can_read_conversation(c.id)));
create function public.send_product_voice(p_conversation uuid,p_client uuid,p_path text,p_seconds numeric) returns uuid language plpgsql security definer set search_path='' as $$
declare result uuid; prior public.product_messages;
begin
 if p_seconds is null or p_seconds<=0 or p_seconds>120 then raise exception 'Voice messages must be at most 120 seconds';end if;
 if not public.can_read_conversation(p_conversation) then raise exception 'Conversation unavailable';end if;
 if split_part(p_path,'/',1)<>p_conversation::text or split_part(p_path,'/',2)<>auth.uid()::text or not exists(select from storage.objects where bucket_id='chat-voice' and name=p_path) then raise exception 'Invalid attachment';end if;
 perform pg_advisory_xact_lock(hashtextextended(auth.uid()::text||p_client::text,0));
 select * into prior from public.product_messages where sender_id=auth.uid() and client_id=p_client;
 if found then
  if prior.conversation_id<>p_conversation or prior.voice_path is distinct from p_path or prior.voice_seconds is distinct from p_seconds then raise exception 'Retry payload changed';end if;
  return prior.id;
 end if;
 result:=public.send_product_message(p_conversation,p_client,'Voice message',null);
 update public.product_messages set voice_path=p_path,voice_seconds=p_seconds where id=result;
 return result;
end $$;
revoke all on function public.capture_chat_product(),public.send_product_voice(uuid,uuid,text,numeric) from public,anon;
grant execute on function public.send_product_voice(uuid,uuid,text,numeric) to authenticated;
commit;
