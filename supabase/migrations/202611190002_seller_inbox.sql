begin;
alter table public.buyer_questions add column seller_read_at timestamptz, add column answer_image text;
create function public.read_seller_questions(p_ids uuid[]) returns void language sql security definer set search_path='' as $$
 update public.buyer_questions set seller_read_at=coalesce(seller_read_at,now()) where seller_id=auth.uid() and id=any(p_ids);
$$;
create function public.answer_seller_question(p_id uuid,p_answer text,p_image text default null) returns void language plpgsql security definer set search_path='' as $$
begin
 if p_image is not null and (split_part(p_image,'/',1)<>p_id::text or split_part(p_image,'/',2)<>auth.uid()::text or not exists(select from storage.objects where bucket_id='conversation-photos' and name=p_image)) then raise exception 'Invalid attachment';end if;
 perform public.answer_buyer_question(p_id,p_answer);
 update public.buyer_questions set answer_image=p_image where id=p_id;
end $$;
revoke all on function public.read_seller_questions(uuid[]),public.answer_seller_question(uuid,text,text) from public,anon;
grant execute on function public.read_seller_questions(uuid[]),public.answer_seller_question(uuid,text,text) to authenticated;
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types) values('conversation-photos','conversation-photos',false,5242880,array['image/jpeg','image/png','image/webp']);
create policy conversation_photo_upload on storage.objects for insert to authenticated with check(
 bucket_id='conversation-photos' and split_part(name,'/',2)=auth.uid()::text and exists(select from public.buyer_questions q where q.id::text=split_part(name,'/',1) and q.seller_id=auth.uid() and q.answer is null));
create policy conversation_photo_read on storage.objects for select to authenticated using(
 bucket_id='conversation-photos' and exists(select from public.buyer_questions q where q.id::text=split_part(name,'/',1) and (q.buyer_id=auth.uid() or q.seller_id=auth.uid())));
commit;
