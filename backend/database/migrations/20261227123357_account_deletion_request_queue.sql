-- Applied live as migration 20261227123357.
CREATE TABLE IF NOT EXISTS private.account_deletion_requests (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  status text NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending','processing','cancelled','completed','failed')),
  requested_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  processed_at timestamptz
);
CREATE UNIQUE INDEX IF NOT EXISTS account_deletion_one_open_request_per_user
ON private.account_deletion_requests(user_id)
WHERE status IN ('pending','processing');
ALTER TABLE private.account_deletion_requests ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE private.account_deletion_requests FROM PUBLIC, anon, authenticated, service_role;
GRANT USAGE ON SCHEMA private TO authenticated;

CREATE OR REPLACE FUNCTION private.request_account_deletion()
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
  v_user_id uuid := auth.uid();
  v_existing private.account_deletion_requests%ROWTYPE;
  v_created private.account_deletion_requests%ROWTYPE;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Authentication required' USING errcode = '42501'; END IF;
  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended(v_user_id::text || ':account-deletion',0)
  );
  SELECT * INTO v_existing FROM private.account_deletion_requests r
  WHERE r.user_id=v_user_id AND r.status IN ('pending','processing')
  ORDER BY r.requested_at DESC LIMIT 1 FOR UPDATE;
  IF FOUND THEN
    RETURN jsonb_build_object('id',v_existing.id,'status',v_existing.status,
      'requested_at',v_existing.requested_at,'already_open',true);
  END IF;
  INSERT INTO private.account_deletion_requests(user_id)
  VALUES (v_user_id) RETURNING * INTO v_created;
  RETURN jsonb_build_object('id',v_created.id,'status',v_created.status,
    'requested_at',v_created.requested_at,'already_open',false);
END;
$function$;

CREATE OR REPLACE FUNCTION private.get_my_account_deletion_request()
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
  SELECT CASE WHEN r.id IS NULL THEN NULL ELSE jsonb_build_object(
    'id',r.id,'status',r.status,'requested_at',r.requested_at,
    'updated_at',r.updated_at,'processed_at',r.processed_at) END
  FROM (SELECT auth.uid() AS user_id) actor
  LEFT JOIN LATERAL (
    SELECT * FROM private.account_deletion_requests d
    WHERE d.user_id=actor.user_id ORDER BY d.requested_at DESC LIMIT 1
  ) r ON true
  WHERE actor.user_id IS NOT NULL;
$function$;

CREATE OR REPLACE FUNCTION private.cancel_account_deletion(p_request_id uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
  v_user_id uuid := auth.uid();
  v_row private.account_deletion_requests%ROWTYPE;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'Authentication required' USING errcode = '42501'; END IF;
  IF p_request_id IS NULL THEN RAISE EXCEPTION 'Request ID is required'; END IF;
  UPDATE private.account_deletion_requests
  SET status='cancelled',updated_at=now()
  WHERE id=p_request_id AND user_id=v_user_id AND status='pending'
  RETURNING * INTO v_row;
  IF NOT FOUND THEN RAISE EXCEPTION 'Pending deletion request not found'; END IF;
  RETURN jsonb_build_object('id',v_row.id,'status',v_row.status,'updated_at',v_row.updated_at);
END;
$function$;

REVOKE ALL ON FUNCTION private.request_account_deletion() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION private.get_my_account_deletion_request() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION private.cancel_account_deletion(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.request_account_deletion() TO authenticated;
GRANT EXECUTE ON FUNCTION private.get_my_account_deletion_request() TO authenticated;
GRANT EXECUTE ON FUNCTION private.cancel_account_deletion(uuid) TO authenticated;

CREATE OR REPLACE FUNCTION public.request_account_deletion()
RETURNS jsonb LANGUAGE sql SECURITY INVOKER SET search_path = ''
AS $function$ SELECT private.request_account_deletion(); $function$;
CREATE OR REPLACE FUNCTION public.get_my_account_deletion_request()
RETURNS jsonb LANGUAGE sql SECURITY INVOKER SET search_path = ''
AS $function$ SELECT private.get_my_account_deletion_request(); $function$;
CREATE OR REPLACE FUNCTION public.cancel_account_deletion(p_request_id uuid)
RETURNS jsonb LANGUAGE sql SECURITY INVOKER SET search_path = ''
AS $function$ SELECT private.cancel_account_deletion(p_request_id); $function$;

REVOKE ALL ON FUNCTION public.request_account_deletion() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.get_my_account_deletion_request() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.cancel_account_deletion(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.request_account_deletion() TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_my_account_deletion_request() TO authenticated;
GRANT EXECUTE ON FUNCTION public.cancel_account_deletion(uuid) TO authenticated;
