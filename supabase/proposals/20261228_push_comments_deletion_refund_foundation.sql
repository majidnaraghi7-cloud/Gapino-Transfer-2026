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
  author_id uuid not null references public.profiles(id) on delete cascade,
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
  add column if not exists failure_reason text,
  add column if not exists ready_to_delete boolean not null default false,
  add column if not exists retention_reviewed_at timestamptz,
  add column if not exists retention_review_note text;
update private.account_deletion_requests
set scheduled_for = requested_at + interval '14 days'
where scheduled_for is null;
alter table private.account_deletion_requests
  alter column scheduled_for set default (now() + interval '14 days');
create index if not exists account_deletion_due_idx
  on private.account_deletion_requests(scheduled_for)
  where status = 'pending';

-- Keep this worker's authorization strict even when a JWT role claim is absent.
create or replace function public.claim_gapino_account_deletions(p_limit integer default 10)
returns table(request_id uuid, user_id uuid)
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if current_setting('request.jwt.claim.role', true) IS DISTINCT FROM 'service_role' then
    raise exception 'Service role required' using errcode='42501';
  end if;
  return query
  with due as (
    select r.id
    from private.account_deletion_requests r
    where r.status='pending' and r.scheduled_for <= now() and r.ready_to_delete is true and r.retention_reviewed_at is not null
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
  if current_setting('request.jwt.claim.role', true) IS DISTINCT FROM 'service_role' then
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
alter table public.store_orders add column if not exists provider_session_id text;
alter table private.payment_refund_requests
  add column if not exists provider_refund_status text,
  add column if not exists provider_refund_payload_sha256 text;


-- Provider session IDs are attached only from a server-verified provider response.
create or replace function public.attach_gapino_provider_session(
  p_order_id uuid, p_session_id text
) returns void
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if current_setting('request.jwt.claim.role', true) IS DISTINCT FROM 'service_role' then
    raise exception 'Service role required' using errcode='42501';
  end if;
  if p_order_id is null or nullif(btrim(p_session_id),'') is null or length(p_session_id)>256 then
    raise exception 'Invalid provider session';
  end if;
  update public.store_orders set provider_session_id=btrim(p_session_id)
  where id=p_order_id and payment_provider='zarinpal';
  update private.payment_receipts set provider_session_id=btrim(p_session_id)
  where order_id=p_order_id and provider='zarinpal';
end;
$function$;
revoke all on function public.attach_gapino_provider_session(uuid,text) from public, anon, authenticated;
grant execute on function public.attach_gapino_provider_session(uuid,text) to service_role;

create or replace function public.claim_gapino_zarinpal_refunds(p_limit integer default 10)
returns table(request_id uuid, refund_amount_irr bigint, provider_session_id text, provider_refund_reference text)
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if current_setting('request.jwt.claim.role', true) IS DISTINCT FROM 'service_role' then
    raise exception 'Service role required' using errcode='42501';
  end if;
  return query
  with due as (
    select r.id
    from private.payment_refund_requests r
    join private.payment_receipts pr on pr.order_id=r.order_id
    join public.store_orders o on o.id=r.order_id
    where r.status in ('approved','processing')
      and o.payment_provider='zarinpal'
      and pr.provider='zarinpal'
      and pr.provider_session_id is not null
      and (r.status='approved' or r.provider_refund_reference is not null)
    order by r.updated_at
    for update of r skip locked
    limit least(greatest(coalesce(p_limit,10),1),25)
  ), claimed as (
    update private.payment_refund_requests r
    set status='processing', updated_at=now()
    from due where r.id=due.id
    returning r.id, r.order_id, r.refund_amount_irr, r.provider_refund_reference
  )
  select c.id, c.refund_amount_irr, pr.provider_session_id, c.provider_refund_reference
  from claimed c
  join private.payment_receipts pr on pr.order_id=c.order_id;
end;
$function$;
revoke all on function public.claim_gapino_zarinpal_refunds(integer) from public, anon, authenticated;
grant execute on function public.claim_gapino_zarinpal_refunds(integer) to service_role;

create or replace function public.record_gapino_refund_provider_result(
  p_request_id uuid,
  p_provider_refund_reference text,
  p_provider_refund_status text,
  p_payload_sha256 text
) returns void
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if current_setting('request.jwt.claim.role', true) IS DISTINCT FROM 'service_role' then
    raise exception 'Service role required' using errcode='42501';
  end if;
  if p_request_id is null or nullif(btrim(p_provider_refund_reference),'') is null
     or nullif(btrim(p_provider_refund_status),'') is null
     or p_payload_sha256 !~ '^[0-9a-fA-F]{64}
 then
    raise exception 'Invalid provider refund response';
  end if;
  update private.payment_refund_requests
  set provider_refund_reference=btrim(p_provider_refund_reference),
      provider_refund_status=left(btrim(p_provider_refund_status),80),
      provider_refund_payload_sha256=lower(p_payload_sha256),
      updated_at=now()
  where id=p_request_id and status='processing';
  if not found then raise exception 'Refund request is not processing'; end if;
end;
$function$;
revoke all on function public.record_gapino_refund_provider_result(uuid,text,text,text) from public, anon, authenticated;
grant execute on function public.record_gapino_refund_provider_result(uuid,text,text,text) to service_role;

-- Queue every in-app notification for push delivery; actual FCM sending remains server-only.
create table if not exists private.push_delivery_queue (
  id uuid primary key default gen_random_uuid(),
  notification_id uuid not null unique references public.notifications(id) on delete cascade,
  status text not null default 'pending' check (status in ('pending','processing','delivered','failed')),
  attempts integer not null default 0 check (attempts >= 0),
  next_attempt_at timestamptz not null default now(),
  last_error text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  processed_at timestamptz
);
create index if not exists push_delivery_due_idx
  on private.push_delivery_queue(next_attempt_at, created_at)
  where status in ('pending','processing');

create or replace function private.enqueue_gapino_notification_push()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  insert into private.push_delivery_queue(notification_id)
  values(new.id)
  on conflict(notification_id) do nothing;
  return new;
end;
$function$;

drop trigger if exists notifications_enqueue_gapino_push on public.notifications;
create trigger notifications_enqueue_gapino_push
after insert on public.notifications
for each row execute function private.enqueue_gapino_notification_push();

create or replace function public.claim_gapino_push_deliveries(p_limit integer default 50)
returns table(delivery_id uuid, notification_id uuid, user_id uuid, title text, body text, target_type text, target_id uuid)
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if current_setting('request.jwt.claim.role', true) IS DISTINCT FROM 'service_role' then
    raise exception 'Service role required' using errcode='42501';
  end if;
  return query
  with due as (
    select q.id, n.id as notification_id
    from private.push_delivery_queue q
    join public.notifications n on n.id=q.notification_id
    where (q.status='pending' and q.next_attempt_at<=now())
       or (q.status='processing' and q.updated_at < now()-interval '10 minutes')
    order by q.created_at
    for update of q skip locked
    limit least(greatest(coalesce(p_limit,50),1),100)
  ), claimed as (
    update private.push_delivery_queue q
    set status='processing', attempts=q.attempts+1, updated_at=now()
    from due where q.id=due.id
    returning q.id, q.notification_id
  )
  select c.id, c.notification_id, n.user_id, n.title, n.body, n.target_type, n.target_id
  from claimed c join public.notifications n on n.id=c.notification_id;
end;
$function$;
revoke all on function public.claim_gapino_push_deliveries(integer) from public, anon, authenticated;
grant execute on function public.claim_gapino_push_deliveries(integer) to service_role;

create or replace function public.finish_gapino_push_delivery(
  p_delivery_id uuid, p_success boolean, p_error text default null
) returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare v_attempts integer;
begin
  if current_setting('request.jwt.claim.role', true) IS DISTINCT FROM 'service_role' then
    raise exception 'Service role required' using errcode='42501';
  end if;
  select attempts into v_attempts from private.push_delivery_queue
  where id=p_delivery_id and status='processing' for update;
  if not found then raise exception 'Push delivery is not processing'; end if;
  update private.push_delivery_queue
  set status = case when p_success then 'delivered'
                    when v_attempts >= 5 then 'failed' else 'pending' end,
      next_attempt_at = case when p_success then next_attempt_at
                             else now() + make_interval(mins => least(60, power(2,v_attempts)::integer)) end,
      last_error = case when p_success then null else left(coalesce(p_error,'Delivery failed'),500) end,
      processed_at = case when p_success then now() else null end,
      updated_at=now()
  where id=p_delivery_id;
end;
$function$;
revoke all on function public.finish_gapino_push_delivery(uuid,boolean,text) from public, anon, authenticated;
grant execute on function public.finish_gapino_push_delivery(uuid,boolean,text) to service_role;


create or replace function public.record_verified_refund(
  p_request_id uuid,
  p_provider text,
  p_provider_refund_reference text,
  p_provider_event_id text,
  p_amount_irr bigint,
  p_payload_sha256 text
) returns jsonb
language sql
security definer
set search_path = ''
as $function$
  select private.record_verified_refund(
    p_request_id, p_provider, p_provider_refund_reference,
    p_provider_event_id, p_amount_irr, p_payload_sha256
  );
$function$;
revoke all on function public.record_verified_refund(uuid,text,text,text,bigint,text) from public, anon, authenticated;
grant execute on function public.record_verified_refund(uuid,text,text,text,bigint,text) to service_role;


-- Private-profile follow requests must not expose private profile rows to strangers.
-- The SECURITY DEFINER function reveals only the result state and uses the existing
-- follows trigger to enqueue the recipient's in-app notification.
create or replace function public.request_gapino_private_follow(p_username text)
returns text
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_follower uuid := auth.uid();
  v_followed uuid;
  v_visibility text;
  v_discoverable boolean;
  v_status text;
  v_username text := lower(btrim(coalesce(p_username,'')));
begin
  if v_follower is null then
    raise exception 'Authentication required' using errcode='42501';
  end if;
  if v_username !~ '^[a-z0-9_]{3,24}
 then
    raise exception 'Invalid username';
  end if;
  select p.id, p.visibility, p.discoverable_by_username into v_followed, v_visibility, v_discoverable
  from public.profiles p
  where lower(p.username)=v_username
  limit 1;
  if not found or v_followed is null or v_followed=v_follower then
    raise exception 'Account not found';
  end if;
  if v_visibility <> 'private' or v_discoverable is distinct from true then
    raise exception 'This account is not available for username discovery';
  end if;
  if private.is_blocked_pair(v_follower, v_followed) then
    raise exception 'Follow request is unavailable';
  end if;
  insert into public.follows(follower_id, followed_id, status)
  values(v_follower, v_followed, 'pending')
  on conflict(follower_id, followed_id) do nothing;
  select f.status into v_status
  from public.follows f
  where f.follower_id=v_follower and f.followed_id=v_followed;
  return coalesce(v_status, 'pending');
end;
$function$;
revoke all on function public.request_gapino_private_follow(text) from public, anon;
grant execute on function public.request_gapino_private_follow(text) to authenticated;

-- An operator must resolve financial/retention blockers and document the review
-- before the deletion worker is allowed to remove an Auth user.
create or replace function public.mark_gapino_account_deletion_ready(
  p_request_id uuid, p_review_note text
) returns void
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if current_setting('request.jwt.claim.role', true) IS DISTINCT FROM 'service_role' then
    raise exception 'Service role required' using errcode='42501';
  end if;
  if p_request_id is null or char_length(btrim(coalesce(p_review_note,''))) < 20 then
    raise exception 'A retention review note of at least 20 characters is required';
  end if;
  update private.account_deletion_requests
  set ready_to_delete=true,
      retention_reviewed_at=now(),
      retention_review_note=left(btrim(p_review_note),1000),
      updated_at=now()
  where id=p_request_id and status='pending' and scheduled_for<=now();
  if not found then raise exception 'Deletion request is not due or is not pending'; end if;
end;
$function$;
revoke all on function public.mark_gapino_account_deletion_ready(uuid,text) from public, anon, authenticated;
grant execute on function public.mark_gapino_account_deletion_ready(uuid,text) to service_role;

commit;
