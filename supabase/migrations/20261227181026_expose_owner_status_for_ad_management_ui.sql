-- Expose safe owner status for conditional management UI.
CREATE OR REPLACE FUNCTION public.is_gapino_owner()
 RETURNS boolean
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  select private.is_gapino_owner();
$function$
;
revoke all on function public.is_gapino_owner() from public;
grant execute on function public.is_gapino_owner() to authenticated;
