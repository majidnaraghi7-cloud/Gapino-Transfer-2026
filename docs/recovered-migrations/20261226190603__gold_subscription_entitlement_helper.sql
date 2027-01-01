create or replace function public.has_active_gold_subscription()
returns boolean
language sql
stable
security invoker
set search_path = ''
as $function$
  select exists (
    select 1
    from public.gold_subscriptions gs
    where gs.user_id = (select auth.uid())
      and gs.status = 'active'
      and gs.starts_at <= now()
      and gs.ends_at > now()
  );
$function$;

revoke all on function public.has_active_gold_subscription() from public, anon;
grant execute on function public.has_active_gold_subscription() to authenticated;