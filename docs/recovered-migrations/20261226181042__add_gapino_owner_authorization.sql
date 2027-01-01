CREATE OR REPLACE FUNCTION private.is_gapino_owner()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $function$
  SELECT EXISTS (
    SELECT 1
    FROM private.app_owner ao
    WHERE ao.singleton IS TRUE
      AND ao.auth_user_id = (SELECT auth.uid())
      AND ao.owner_name = 'Majid Naraghizadeh'
  );
$function$;

REVOKE ALL ON FUNCTION private.is_gapino_owner() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.is_gapino_owner() TO authenticated;

CREATE OR REPLACE FUNCTION private.is_gapino_moderator()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $function$
  SELECT private.is_gapino_owner()
    OR COALESCE(
      (auth.jwt() -> 'app_metadata' ->> 'role') IN ('admin', 'moderator'),
      false
    );
$function$;

REVOKE ALL ON FUNCTION private.is_gapino_moderator() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.is_gapino_moderator() TO authenticated;