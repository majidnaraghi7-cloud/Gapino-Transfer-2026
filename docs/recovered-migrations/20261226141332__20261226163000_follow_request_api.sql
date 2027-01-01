
CREATE OR REPLACE FUNCTION private.get_follow_requests()
RETURNS TABLE (
  follower_id uuid,
  username text,
  display_name text,
  avatar_path text,
  created_at timestamptz
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO 'pg_catalog', 'pg_temp'
AS $function$
  SELECT f.follower_id, p.username, p.display_name, p.avatar_path, f.created_at
  FROM public.follows f
  JOIN public.profiles p ON p.id = f.follower_id
  WHERE f.followed_id = (SELECT auth.uid())
    AND f.status = 'pending'
    AND NOT private.is_blocked_pair(f.follower_id, f.followed_id)
  ORDER BY f.created_at ASC
  LIMIT 100;
$function$;

CREATE OR REPLACE FUNCTION public.get_follow_requests()
RETURNS TABLE (
  follower_id uuid,
  username text,
  display_name text,
  avatar_path text,
  created_at timestamptz
)
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path TO ''
AS $function$
  SELECT * FROM private.get_follow_requests();
$function$;

GRANT USAGE ON SCHEMA private TO authenticated;
REVOKE ALL ON FUNCTION private.get_follow_requests() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.get_follow_requests() TO authenticated;
REVOKE ALL ON FUNCTION public.get_follow_requests() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_follow_requests() TO authenticated;
