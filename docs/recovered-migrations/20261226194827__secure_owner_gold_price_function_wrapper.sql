begin;

alter function public.admin_set_gold_plan_price(text, bigint, text)
  set schema private;

revoke all on function private.admin_set_gold_plan_price(text, bigint, text)
  from public, anon, authenticated;
grant usage on schema private to authenticated;
grant execute on function private.admin_set_gold_plan_price(text, bigint, text)
  to authenticated;

create or replace function public.admin_set_gold_plan_price(
  p_plan_key text,
  p_new_price_minor_units bigint,
  p_change_reason text default 'Owner price update'
)
returns jsonb
language sql
security invoker
set search_path = pg_catalog, pg_temp
as $function$
  select private.admin_set_gold_plan_price(
    p_plan_key,
    p_new_price_minor_units,
    p_change_reason
  );
$function$;

revoke all on function public.admin_set_gold_plan_price(text, bigint, text)
  from public, anon;
grant execute on function public.admin_set_gold_plan_price(text, bigint, text)
  to authenticated;

commit;