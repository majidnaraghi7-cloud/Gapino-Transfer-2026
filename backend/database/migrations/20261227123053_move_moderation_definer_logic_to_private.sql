-- Applied live as migration 20261227123053.
CREATE OR REPLACE FUNCTION private.list_gapino_reports(p_limit integer DEFAULT 50)
RETURNS TABLE (id uuid,target_type text,target_id uuid,target_user_id uuid,reason text,details text,status text,created_at timestamptz)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
BEGIN
  IF auth.uid() IS NULL OR NOT private.is_gapino_moderator() THEN
    RAISE EXCEPTION 'Moderator access required' USING errcode = '42501';
  END IF;
  RETURN QUERY
  SELECT r.id,r.target_type,r.target_id,r.target_user_id,r.reason,r.details,r.status,r.created_at
  FROM public.reports r ORDER BY r.created_at DESC
  LIMIT LEAST(GREATEST(COALESCE(p_limit,50),1),100);
END;
$function$;

CREATE OR REPLACE FUNCTION private.review_gapino_report(p_report_id uuid,p_status text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
  v_actor uuid := auth.uid();
  v_previous_status text;
  v_reviewed_at timestamptz := now();
BEGIN
  IF v_actor IS NULL OR NOT private.is_gapino_moderator() THEN
    RAISE EXCEPTION 'Moderator access required' USING errcode = '42501';
  END IF;
  IF p_report_id IS NULL OR p_status NOT IN ('reviewing','resolved','rejected') THEN
    RAISE EXCEPTION 'Invalid report review request';
  END IF;
  SELECT r.status INTO v_previous_status FROM public.reports r
  WHERE r.id=p_report_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Report not found'; END IF;
  UPDATE public.reports SET status=p_status,reviewed_by=v_actor,reviewed_at=v_reviewed_at
  WHERE id=p_report_id;
  INSERT INTO private.report_review_audit(report_id,actor_id,previous_status,new_status,created_at)
  VALUES (p_report_id,v_actor,v_previous_status,p_status,v_reviewed_at);
  RETURN jsonb_build_object('id',p_report_id,'status',p_status,'reviewed_at',v_reviewed_at);
END;
$function$;

GRANT USAGE ON SCHEMA private TO authenticated;
REVOKE ALL ON FUNCTION private.list_gapino_reports(integer) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION private.review_gapino_report(uuid,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.list_gapino_reports(integer) TO authenticated;
GRANT EXECUTE ON FUNCTION private.review_gapino_report(uuid,text) TO authenticated;

CREATE OR REPLACE FUNCTION public.list_gapino_reports(p_limit integer DEFAULT 50)
RETURNS TABLE (id uuid,target_type text,target_id uuid,target_user_id uuid,reason text,details text,status text,created_at timestamptz)
LANGUAGE sql SECURITY INVOKER SET search_path = ''
AS $function$ SELECT * FROM private.list_gapino_reports(p_limit); $function$;

CREATE OR REPLACE FUNCTION public.review_gapino_report(p_report_id uuid,p_status text)
RETURNS jsonb LANGUAGE sql SECURITY INVOKER SET search_path = ''
AS $function$ SELECT private.review_gapino_report(p_report_id,p_status); $function$;

REVOKE ALL ON FUNCTION public.list_gapino_reports(integer) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.review_gapino_report(uuid,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.list_gapino_reports(integer) TO authenticated;
GRANT EXECUTE ON FUNCTION public.review_gapino_report(uuid,text) TO authenticated;
