alter function public.bind_gapino_owner_once()
  set schema private;

alter function private.bind_gapino_owner_once()
  rename to bind_gapino_owner_once_internal;

revoke all on function private.bind_gapino_owner_once_internal() from public, anon;
grant usage on schema private to authenticated;
grant execute on function private.bind_gapino_owner_once_internal() to authenticated;

create or replace function public.bind_gapino_owner_once()
returns boolean
language sql
security invoker
set search_path = ''
as $function$
  select private.bind_gapino_owner_once_internal();
$function$;

revoke all on function public.bind_gapino_owner_once() from public, anon;
grant execute on function public.bind_gapino_owner_once() to authenticated;

revoke all on table public.gold_plans from public, anon, authenticated, service_role;
grant select on table public.gold_plans to authenticated;

create index if not exists moderation_audit_actor_id_idx
  on public.moderation_audit (actor_id);
create index if not exists moderation_audit_report_id_idx
  on public.moderation_audit (report_id);
create index if not exists reports_reviewed_by_idx
  on public.reports (reviewed_by);
create index if not exists reward_claims_reward_id_idx
  on public.reward_claims (reward_id);