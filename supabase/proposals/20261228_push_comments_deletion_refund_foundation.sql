-- PROPOSAL ONLY: review and create a CLI-generated migration before applying.
-- This file is intentionally outside supabase/migrations; it has NOT been applied.
begin;

create table if not exists public.device_push_tokens (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  token text not null unique check (length(token) between 40 and 4096),
  platform text not null check (platform in ('android','ios','web')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  last_seen_at timestamptz not null default now(),
  disabled_at timestamptz
);
create index if not exists device_push_tokens_user_active_idx
  on public.device_push_tokens(user_id) where disabled_at is null;
alter table public.device_push_tokens enable row level security;
revoke all on public.device_push_tokens from anon, authenticated;
grant select on public.device_push_tokens to authenticated;
drop policy if exists device_push_tokens_select_own on public.device_push_tokens;
create policy device_push_tokens_select_own on public.device_push_tokens
  for select to authenticated using (user_id = (select auth.uid()));

create or replace function public.register_gapino_push_token(
  p_token text, p_platform text
) returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare v_user_id uuid := auth.uid();
begin
  if v_user_id is null then raise exception 'Authentication required' using errcode='42501'; end if;
  if p_token is null or length(p_token) not between 40 and 4096
     or p_platform not in ('android','ios','web') then
    raise exception 'Invalid device token';
  end if;
  insert into public.device_push_tokens(user_id, token, platform, updated_at, last_seen_at, disabled_at)
  values(v_user_id, p_token, p_platform, now(), now(), null)
  on conflict(token) do update set
    user_id = excluded.user_id,
    platform = excluded.platform,
    updated_at = now(),
    last_seen_at = now(),
    disabled_at = null;
end;
$function$;
revoke all on function public.register_gapino_push_token(text,text) from public, anon;
grant execute on function public.register_gapino_push_token(text,text) to authenticated;

create or replace function public.unregister_gapino_push_token(p_token text)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare v_user_id uuid := auth.uid();
begin
  if v_user_id is null then raise exception 'Authentication required' using errcode='42501'; end if;
  delete from public.device_push_tokens where user_id=v_user_id and token=p_token;
end;
$function$;
revoke all on function public.unregister_gapino_push_token(text) from public, anon;
grant execute on function public.unregister_gapino_push_token(text) to authenticated;

create table if not exists public.post_comments (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.posts(id) on delete cascade,
  author_id uuid not null references auth.users(id) on delete cascade,
  body text not null check (char_length(btrim(body)) between 1 and 2000),
  created_at timestamptz not null default now()
);
create index if not exists post_comments_post_created_idx
  on public.post_comments(post_id, created_at);
create index if not exists post_comments_author_created_idx
  on public.post_comments(author_id, created_at desc);
alter table public.post_comments enable row level security;
revoke all on public.post_comments from anon;
grant select, insert, delete on public.post_comments to authenticated;

drop policy if exists post_comments_select_visible_post on public.post_comments;
create policy post_comments_select_visible_post on public.post_comments
  for select to authenticated
  using (
    exists (
      select 1 from public.posts p
      where p.id = post_comments.post_id and p.comments_enabled = true
    )
  );

drop policy if exists post_comments_insert_self_visible_post on public.post_comments;
create policy post_comments_insert_self_visible_post on public.post_comments
  for insert to authenticated
  with check (
    author_id = (select auth.uid())
    and exists (
      select 1 from public.posts p
      where p.id = post_comments.post_id and p.comments_enabled = true
    )
  );

drop policy if exists post_comments_delete_author on public.post_comments;
create policy post_comments_delete_author on public.post_comments
  for delete to authenticated
  using (author_id = (select auth.uid()));

-- Account deletion: add a grace period and explicit worker outcomes.
alter table private.account_deletion_requests
  add column if not exists scheduled_for timestamptz,
  add column if not exists failure_reason text;
update private.account_deletion_requests
set scheduled_for = requested_at + interval '14 days'
where scheduled_for is null;
alter table private.account_deletion_requests
  alter column scheduled_for set default (now() + interval '14 days');
create index if not exists account_deletion_due_idx
  on private.account_deletion_requests(scheduled_for)
  where status = 'pending';

create or replace function public.claim_gapino_account_deletions(p_limit integer default 10)
returns table(request_id uuid, user_id uuid)
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if current_setting('request.jwt.claim.role', true) <> 'service_role' then
    raise exception 'Service role required' using errcode='42501';
  end if;
  return query
  with due as (
    select r.id
    from private.account_deletion_requests r
    where r.status='pending' and r.scheduled_for <= now()
      and not exists (
        select 1 from public.store_orders o
        where o.purchaser_id=r.user_id and o.status='pending'
      )
      and not exists (
        select 1 from private.payment_refund_requests rr
        where rr.requester_id=r.user_id
          and rr.status in ('requested','approved','processing')
      )
    order by r.scheduled_for
    for update skip locked
    limit least(greatest(coalesce(p_limit,10),1),25)
  ), claimed as (
    update private.account_deletion_requests r
    set status='processing', updated_at=now(), failure_reason=null
    from due where r.id=due.id
    returning r.id, r.user_id
  )
  select claimed.id, claimed.user_id from claimed;
end;
$function$;
revoke all on function public.claim_gapino_account_deletions(integer) from public, anon, authenticated;
grant execute on function public.claim_gapino_account_deletions(integer) to service_role;

create or replace function public.finish_gapino_account_deletion(
  p_request_id uuid, p_success boolean, p_failure_reason text default null
) returns void
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if current_setting('request.jwt.claim.role', true) <> 'service_role' then
    raise exception 'Service role required' using errcode='42501';
  end if;
  update private.account_deletion_requests
  set status = case when p_success then 'completed' else 'failed' end,
      processed_at = case when p_success then now() else null end,
      failure_reason = case when p_success then null else left(coalesce(p_failure_reason,'Processing failed'),500) end,
      updated_at = now()
  where id=p_request_id and status='processing';
  if not found then raise exception 'Deletion request is not processing'; end if;
end;
$function$;
revoke all on function public.finish_gapino_account_deletion(uuid,boolean,text) from public, anon, authenticated;
grant execute on function public.finish_gapino_account_deletion(uuid,boolean,text) to service_role;

-- Refund processing needs a verified ZarinPal payment-session ID; Authority/ref_id are not interchangeable.
alter table private.payment_receipts
  add column if not exists provider_session_id text;
alter table private.payment_refund_requests
  add column if not exists provider_refund_status text,
  add column if not exists provider_refund_payload_sha256 text;

commit;
