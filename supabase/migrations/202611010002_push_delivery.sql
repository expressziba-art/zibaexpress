-- Server-only push outbox. Dispatch requires Firebase server configuration.
begin;
create table if not exists public.push_devices(
 token text primary key check(length(token) between 20 and 4096),
 user_id uuid not null references auth.users(id) on delete cascade,
 updated_at timestamptz not null default now()
);
alter table public.push_devices enable row level security;
revoke all on public.push_devices from anon,authenticated;
create table if not exists public.push_outbox(
 id uuid primary key default gen_random_uuid(),notification_id uuid not null unique references public.notifications(id),
 attempts int not null default 0,available_at timestamptz not null default now(),sent_at timestamptz,last_error text
);
alter table public.push_outbox enable row level security;
revoke all on public.push_outbox from anon,authenticated;
create or replace function public.register_push_device(p_token text) returns void
language plpgsql security definer set search_path='' as $$
begin
 if auth.uid() is null then raise exception 'Sign in required'; end if;
 insert into public.push_devices(token,user_id) values(p_token,auth.uid())
 on conflict(token) do update set user_id=auth.uid(),updated_at=now();
end; $$;
create or replace function public.remove_push_device(p_token text) returns void
language plpgsql security definer set search_path='' as $$
begin
 if auth.uid() is null then raise exception 'Sign in required'; end if;
 delete from public.push_devices where token=p_token and user_id=auth.uid();
end; $$;
revoke all on function public.register_push_device(text),public.remove_push_device(text) from public;
grant execute on function public.register_push_device(text),public.remove_push_device(text) to authenticated;
create or replace function public.queue_order_push() returns trigger
language plpgsql security definer set search_path='' as $$
begin
 if new.order_id is not null then insert into public.push_outbox(notification_id) values(new.id) on conflict do nothing; end if;
 return new;
end; $$;
revoke all on function public.queue_order_push() from public;
drop trigger if exists notification_push_queue on public.notifications;
create trigger notification_push_queue after insert on public.notifications for each row execute function public.queue_order_push();
-- Atomic leasing prevents overlapping schedulers from processing the same batch.
create or replace function public.claim_order_push_batch() returns setof public.push_outbox
language sql security definer set search_path='' as $$
 with claimed as (select id from public.push_outbox where sent_at is null and attempts<6 and available_at<=now() order by available_at limit 30 for update skip locked)
 update public.push_outbox p set attempts=p.attempts+1,available_at=now()+interval '2 minutes' from claimed c where p.id=c.id returning p.*;
$$;
revoke all on function public.claim_order_push_batch() from public;
do $$ begin
 if exists(select 1 from pg_roles where rolname='service_role') then
  grant execute on function public.claim_order_push_batch() to service_role;
  grant all on public.push_outbox,public.push_devices to service_role;
 end if;
end $$;
commit;
