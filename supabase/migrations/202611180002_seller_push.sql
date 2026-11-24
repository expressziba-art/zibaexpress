begin;
create table public.seller_push_devices (
 token text primary key check(length(token) between 20 and 4096),
 seller_id uuid not null references public.seller_applications(user_id) on delete cascade,
 locale text not null default 'en' check(locale in ('en','ar','ckb')),
 updated_at timestamptz not null default now()
);
create table public.seller_push_outbox (
 id uuid primary key default gen_random_uuid(),
 notification_id uuid not null unique references public.seller_notifications(id) on delete cascade,
 attempts int not null default 0, available_at timestamptz not null default now(), sent_at timestamptz, last_error text
);
alter table public.seller_push_devices enable row level security;
alter table public.seller_push_outbox enable row level security;
revoke all on public.seller_push_devices,public.seller_push_outbox from public,anon,authenticated;
create function public.register_seller_push_device(p_token text,p_locale text default 'en') returns void
language plpgsql security definer set search_path='' as $$
begin
 if not exists(select from public.seller_applications where user_id=auth.uid() and status='approved') then raise exception 'Approved seller required'; end if;
 insert into public.seller_push_devices(token,seller_id,locale) values(p_token,auth.uid(),p_locale)
 on conflict(token) do update set seller_id=auth.uid(),locale=p_locale,updated_at=now();
end $$;
create function public.remove_seller_push_device(p_token text) returns void
language sql security definer set search_path='' as $$
 delete from public.seller_push_devices where token=p_token and seller_id=auth.uid();
$$;
create function public.queue_seller_push() returns trigger language plpgsql security definer set search_path='' as $$
begin
 insert into public.seller_push_outbox(notification_id) values(new.id) on conflict do nothing;
 return new;
end $$;
create trigger seller_push_queue after insert on public.seller_notifications for each row execute function public.queue_seller_push();
create function public.claim_seller_push_batch() returns setof public.seller_push_outbox
language sql security definer set search_path='' as $$
 with claimed as (select id from public.seller_push_outbox where sent_at is null and attempts<6 and available_at<=now() order by available_at limit 30 for update skip locked)
 update public.seller_push_outbox p set attempts=p.attempts+1,available_at=now()+interval '2 minutes' from claimed c where p.id=c.id returning p.*;
$$;
revoke all on function public.register_seller_push_device(text,text),public.remove_seller_push_device(text),public.queue_seller_push(),public.claim_seller_push_batch() from public,anon,authenticated;
grant execute on function public.register_seller_push_device(text,text),public.remove_seller_push_device(text) to authenticated;
grant execute on function public.claim_seller_push_batch() to service_role;
grant all on public.seller_push_devices,public.seller_push_outbox to service_role;
grant select on public.seller_notifications to service_role;
commit;
