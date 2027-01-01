
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS discoverable_by_username boolean NOT NULL DEFAULT false;

CREATE OR REPLACE FUNCTION private.search_profiles(p_query text)
RETURNS TABLE (
  id uuid,
  username text,
  display_name text,
  avatar_path text,
  visibility text
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO 'pg_catalog', 'pg_temp'
AS $function$
DECLARE
  v_user_id uuid := (SELECT auth.uid());
  v_query text := lower(trim(coalesce(p_query, '')));
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;
  IF v_query !~ '^[a-z0-9_]{3,24}$' THEN
    RAISE EXCEPTION 'Invalid username search';
  END IF;

  RETURN QUERY
  SELECT p.id, p.username, p.display_name, p.avatar_path, p.visibility
  FROM public.profiles p
  WHERE p.id <> v_user_id
    AND p.discoverable_by_username = true
    AND p.username IS NOT NULL
    AND lower(p.username) LIKE ('%' || v_query || '%')
    AND NOT private.is_blocked_pair(v_user_id, p.id)
  ORDER BY
    CASE WHEN lower(p.username) = v_query THEN 0 ELSE 1 END,
    lower(p.username)
  LIMIT 20;
END;
$function$;

CREATE OR REPLACE FUNCTION public.search_profiles(p_query text)
RETURNS TABLE (
  id uuid,
  username text,
  display_name text,
  avatar_path text,
  visibility text
)
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path TO ''
AS $function$
  SELECT * FROM private.search_profiles(p_query);
$function$;

GRANT USAGE ON SCHEMA private TO authenticated;
REVOKE ALL ON FUNCTION private.search_profiles(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.search_profiles(text) TO authenticated;
REVOKE ALL ON FUNCTION public.search_profiles(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.search_profiles(text) TO authenticated;
