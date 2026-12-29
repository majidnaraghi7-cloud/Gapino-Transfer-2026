-- Applied live as migration 20261227123159.
GRANT USAGE ON SCHEMA private TO authenticated;
GRANT EXECUTE ON FUNCTION private.is_gapino_owner() TO authenticated;

CREATE OR REPLACE FUNCTION public.can_run_media_cleanup()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path = ''
AS $function$
  SELECT private.is_gapino_owner();
$function$;

REVOKE ALL ON FUNCTION public.can_run_media_cleanup() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.can_run_media_cleanup() TO authenticated;
