-- Durable outbox for FCM delivery. The worker is deliberately fail-closed
-- until FCM_SERVICE_ACCOUNT_JSON and GAPINO_PUSH_WORKER_SECRET are configured.
create table if not exists private.push_notification_outbox (
  id uuid primary key default gen_random_uuid(),
  notification_id uuid not null unique references public.notifications(id) on delete cascade,
  status text not null default 'pending' check (status in ('pending','processing','sent','failed','dead')),
  attempts integer not null default 0 check (attempts >= 0),
  next_attempt_at timestamptz not null default now(),
  claimed_at timestamptz,
  sent_at timestamptz,
  last_error text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists push_notification_outbox_ready_idx
  on private.push_notification_outbox(status,next_attempt_at,created_at);
alter table private.push_notification_outbox enable row level security;
revoke all on private.push_notification_outbox from public,anon,authenticated;
grant select,insert,update,delete on private.push_notification_outbox to service_role;

create or replace function private.enqueue_gapino_push_notification()
returns trigger language plpgsql security definer set search_path=''
as $function$
begin
  insert into private.push_notification_outbox(notification_id)
  values (new.id) on conflict (notification_id) do nothing;
  return new;
end;
$function$;
revoke all on function private.enqueue_gapino_push_notification() from public,anon,authenticated;

drop trigger if exists notifications_enqueue_push on public.notifications;
create trigger notifications_enqueue_push
after insert on public.notifications
for each row execute function private.enqueue_gapino_push_notification();

create or replace function public.claim_gapino_push_outbox(p_limit integer default 25)
returns jsonb language plpgsql security definer set search_path=''
as $function$
declare v_result jsonb;
begin
  with picked as (
    select o.id from private.push_notification_outbox o
    where ((o.status in ('pending','failed') and o.next_attempt_at <= now())
       or (o.status='processing' and o.claimed_at < now() - interval '10 minutes'))
      and o.attempts < 6
    order by o.created_at
    for update skip locked
    limit least(greatest(coalesce(p_limit,25),1),50)
  ), claimed as (
    update private.push_notification_outbox o
      set status='processing', attempts=o.attempts+1,
          claimed_at=now(), updated_at=now()
    from picked p where o.id=p.id
    returning o.id,o.notification_id,o.attempts
  )
  select coalesce(jsonb_agg(jsonb_build_object(
    'outbox_id',c.id,'notification_id',n.id,'user_id',n.user_id,
    'title',n.title,'body',n.body,
    'data',jsonb_strip_nulls(jsonb_build_object(
      'kind',n.kind,'target_type',n.target_type,'target_id',n.target_id)),
    'attempts',c.attempts,
    'tokens',coalesce((select jsonb_agg(t.token)
      from private.device_push_tokens t where t.user_id=n.user_id),'[]'::jsonb)
  )),'[]'::jsonb)
  into v_result
  from claimed c join public.notifications n on n.id=c.notification_id;
  return v_result;
end;
$function$;

create or replace function public.finish_gapino_push_outbox(
  p_outbox_id uuid,p_success boolean,p_error text default null
) returns void language plpgsql security definer set search_path=''
as $function$
begin
  if p_outbox_id is null then raise exception 'Outbox ID required'; end if;
  update private.push_notification_outbox
  set status=case when p_success then 'sent' when attempts >= 6 then 'dead' else 'failed' end,
      sent_at=case when p_success then now() else sent_at end,
      next_attempt_at=case when p_success then next_attempt_at
        else now() + make_interval(secs => least(3600, 30 * power(2, least(attempts,7))::integer)) end,
      last_error=case when p_success then null else left(coalesce(p_error,'Delivery failed'),500) end,
      updated_at=now()
  where id=p_outbox_id and status='processing';
  if not found then raise exception 'Outbox item is not currently claimed'; end if;
end;
$function$;
revoke all on function public.claim_gapino_push_outbox(integer) from public,anon,authenticated;
revoke all on function public.finish_gapino_push_outbox(uuid,boolean,text) from public,anon,authenticated;
grant execute on function public.claim_gapino_push_outbox(integer) to service_role;
grant execute on function public.finish_gapino_push_outbox(uuid,boolean,text) to service_role;
