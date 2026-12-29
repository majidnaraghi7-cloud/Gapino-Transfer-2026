-- Applied live as migration 20261227124004.
CREATE TABLE IF NOT EXISTS private.support_requests (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  category text NOT NULL CHECK (category IN ('account','payments','privacy','safety','technical','other')),
  subject text NOT NULL CHECK (char_length(subject) BETWEEN 3 AND 120),
  status text NOT NULL DEFAULT 'open' CHECK (status IN ('open','in_progress','resolved','closed')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  closed_at timestamptz
);
CREATE TABLE IF NOT EXISTS private.support_request_messages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  request_id uuid NOT NULL REFERENCES private.support_requests(id) ON DELETE CASCADE,
  author_id uuid NOT NULL,
  body text NOT NULL CHECK (char_length(body) BETWEEN 1 AND 3000),
  is_internal boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE IF NOT EXISTS private.support_request_audit (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  request_id uuid NOT NULL,
  actor_id uuid NOT NULL,
  previous_status text NOT NULL,
  new_status text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS support_requests_user_created_idx
ON private.support_requests(user_id,created_at DESC);
CREATE INDEX IF NOT EXISTS support_messages_request_created_idx
ON private.support_request_messages(request_id,created_at);
CREATE INDEX IF NOT EXISTS support_requests_status_created_idx
ON private.support_requests(status,created_at);
ALTER TABLE private.support_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.support_request_messages ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.support_request_audit ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE private.support_requests,private.support_request_messages,
  private.support_request_audit FROM PUBLIC,anon,authenticated,service_role;
GRANT USAGE ON SCHEMA private TO authenticated;

CREATE OR REPLACE FUNCTION private.create_support_request(p_category text,p_subject text,p_body text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_request private.support_requests%ROWTYPE;
  v_open_count integer;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Authentication required' USING errcode = '42501'; END IF;
  IF p_category NOT IN ('account','payments','privacy','safety','technical','other')
     OR char_length(btrim(coalesce(p_subject,''))) NOT BETWEEN 3 AND 120
     OR char_length(btrim(coalesce(p_body,''))) NOT BETWEEN 10 AND 3000 THEN
    RAISE EXCEPTION 'Invalid support request';
  END IF;
  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended(v_user::text || ':support',0)
  );
  SELECT count(*) INTO v_open_count FROM private.support_requests s
  WHERE s.user_id=v_user AND s.status IN ('open','in_progress');
  IF v_open_count >= 5 THEN RAISE EXCEPTION 'Too many open support requests'; END IF;
  INSERT INTO private.support_requests(user_id,category,subject)
  VALUES(v_user,p_category,btrim(p_subject)) RETURNING * INTO v_request;
  INSERT INTO private.support_request_messages(request_id,author_id,body,is_internal)
  VALUES(v_request.id,v_user,btrim(p_body),false);
  RETURN jsonb_build_object('id',v_request.id,'category',v_request.category,
    'subject',v_request.subject,'status',v_request.status,'created_at',v_request.created_at);
END;
$function$;

CREATE OR REPLACE FUNCTION private.list_my_support_requests()
RETURNS TABLE(id uuid,category text,subject text,status text,created_at timestamptz,updated_at timestamptz)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
  SELECT s.id,s.category,s.subject,s.status,s.created_at,s.updated_at
  FROM private.support_requests s WHERE s.user_id=auth.uid()
  ORDER BY s.created_at DESC LIMIT 50;
$function$;

CREATE OR REPLACE FUNCTION private.get_support_thread(p_request_id uuid)
RETURNS TABLE(message_id uuid,author_id uuid,body text,is_internal boolean,created_at timestamptz)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_is_moderator boolean;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Authentication required' USING errcode = '42501'; END IF;
  SELECT private.is_gapino_moderator() INTO v_is_moderator;
  IF NOT EXISTS (
    SELECT 1 FROM private.support_requests s
    WHERE s.id=p_request_id AND (s.user_id=v_user OR v_is_moderator)
  ) THEN RAISE EXCEPTION 'Support request not found' USING errcode = '42501'; END IF;
  RETURN QUERY
  SELECT m.id,m.author_id,m.body,m.is_internal,m.created_at
  FROM private.support_request_messages m
  WHERE m.request_id=p_request_id AND (v_is_moderator OR m.is_internal=false)
  ORDER BY m.created_at;
END;
$function$;

CREATE OR REPLACE FUNCTION private.reply_support_request(
  p_request_id uuid,p_body text,p_is_internal boolean DEFAULT false
)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_is_moderator boolean;
  v_request private.support_requests%ROWTYPE;
  v_message private.support_request_messages%ROWTYPE;
  v_internal boolean := false;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Authentication required' USING errcode = '42501'; END IF;
  IF p_request_id IS NULL OR char_length(btrim(coalesce(p_body,''))) NOT BETWEEN 1 AND 3000 THEN
    RAISE EXCEPTION 'Invalid support reply';
  END IF;
  v_is_moderator := private.is_gapino_moderator();
  SELECT * INTO v_request FROM private.support_requests WHERE id=p_request_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Support request not found'; END IF;
  IF NOT v_is_moderator AND v_request.user_id <> v_user THEN
    RAISE EXCEPTION 'Support request access denied' USING errcode = '42501';
  END IF;
  IF v_request.status='closed' THEN RAISE EXCEPTION 'Support request is closed'; END IF;
  IF v_is_moderator THEN v_internal := coalesce(p_is_internal,false); END IF;
  INSERT INTO private.support_request_messages(request_id,author_id,body,is_internal)
  VALUES(p_request_id,v_user,btrim(p_body),v_internal) RETURNING * INTO v_message;
  UPDATE private.support_requests
  SET status=CASE WHEN status='open' THEN 'in_progress' ELSE status END,updated_at=now()
  WHERE id=p_request_id;
  RETURN jsonb_build_object('message_id',v_message.id,'request_id',p_request_id,
    'created_at',v_message.created_at);
END;
$function$;

CREATE OR REPLACE FUNCTION private.list_support_requests(p_limit integer DEFAULT 50)
RETURNS TABLE(id uuid,user_id uuid,category text,subject text,status text,created_at timestamptz,updated_at timestamptz)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
BEGIN
  IF auth.uid() IS NULL OR NOT private.is_gapino_moderator() THEN
    RAISE EXCEPTION 'Moderator access required' USING errcode = '42501';
  END IF;
  RETURN QUERY
  SELECT s.id,s.user_id,s.category,s.subject,s.status,s.created_at,s.updated_at
  FROM private.support_requests s ORDER BY s.created_at DESC
  LIMIT LEAST(GREATEST(COALESCE(p_limit,50),1),100);
END;
$function$;

CREATE OR REPLACE FUNCTION private.update_support_request_status(p_request_id uuid,p_status text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_row private.support_requests%ROWTYPE;
  v_previous text;
BEGIN
  IF v_user IS NULL OR NOT private.is_gapino_moderator() THEN
    RAISE EXCEPTION 'Moderator access required' USING errcode = '42501';
  END IF;
  IF p_request_id IS NULL OR p_status NOT IN ('in_progress','resolved','closed') THEN
    RAISE EXCEPTION 'Invalid support status';
  END IF;
  SELECT * INTO v_row FROM private.support_requests WHERE id=p_request_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Support request not found'; END IF;
  v_previous := v_row.status;
  UPDATE private.support_requests
  SET status=p_status,updated_at=now(),closed_at=CASE WHEN p_status='closed' THEN now() ELSE NULL END
  WHERE id=p_request_id RETURNING * INTO v_row;
  INSERT INTO private.support_request_audit(request_id,actor_id,previous_status,new_status)
  VALUES(p_request_id,v_user,v_previous,p_status);
  RETURN jsonb_build_object('id',v_row.id,'status',v_row.status);
END;
$function$;

REVOKE ALL ON FUNCTION private.create_support_request(text,text,text) FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION private.list_my_support_requests() FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION private.get_support_thread(uuid) FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION private.reply_support_request(uuid,text,boolean) FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION private.list_support_requests(integer) FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION private.update_support_request_status(uuid,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION private.create_support_request(text,text,text) TO authenticated;
GRANT EXECUTE ON FUNCTION private.list_my_support_requests() TO authenticated;
GRANT EXECUTE ON FUNCTION private.get_support_thread(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION private.reply_support_request(uuid,text,boolean) TO authenticated;
GRANT EXECUTE ON FUNCTION private.list_support_requests(integer) TO authenticated;
GRANT EXECUTE ON FUNCTION private.update_support_request_status(uuid,text) TO authenticated;

CREATE OR REPLACE FUNCTION public.create_support_request(p_category text,p_subject text,p_body text)
RETURNS jsonb LANGUAGE sql SECURITY INVOKER SET search_path = ''
AS $function$ SELECT private.create_support_request(p_category,p_subject,p_body); $function$;
CREATE OR REPLACE FUNCTION public.list_my_support_requests()
RETURNS TABLE(id uuid,category text,subject text,status text,created_at timestamptz,updated_at timestamptz)
LANGUAGE sql SECURITY INVOKER SET search_path = ''
AS $function$ SELECT * FROM private.list_my_support_requests(); $function$;
CREATE OR REPLACE FUNCTION public.get_support_thread(p_request_id uuid)
RETURNS TABLE(message_id uuid,author_id uuid,body text,is_internal boolean,created_at timestamptz)
LANGUAGE sql SECURITY INVOKER SET search_path = ''
AS $function$ SELECT * FROM private.get_support_thread(p_request_id); $function$;
CREATE OR REPLACE FUNCTION public.reply_support_request(p_request_id uuid,p_body text,p_is_internal boolean DEFAULT false)
RETURNS jsonb LANGUAGE sql SECURITY INVOKER SET search_path = ''
AS $function$ SELECT private.reply_support_request(p_request_id,p_body,p_is_internal); $function$;
CREATE OR REPLACE FUNCTION public.list_support_requests(p_limit integer DEFAULT 50)
RETURNS TABLE(id uuid,user_id uuid,category text,subject text,status text,created_at timestamptz,updated_at timestamptz)
LANGUAGE sql SECURITY INVOKER SET search_path = ''
AS $function$ SELECT * FROM private.list_support_requests(p_limit); $function$;
CREATE OR REPLACE FUNCTION public.update_support_request_status(p_request_id uuid,p_status text)
RETURNS jsonb LANGUAGE sql SECURITY INVOKER SET search_path = ''
AS $function$ SELECT private.update_support_request_status(p_request_id,p_status); $function$;

REVOKE ALL ON FUNCTION public.create_support_request(text,text,text) FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.list_my_support_requests() FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.get_support_thread(uuid) FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.reply_support_request(uuid,text,boolean) FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.list_support_requests(integer) FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.update_support_request_status(uuid,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.create_support_request(text,text,text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.list_my_support_requests() TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_support_thread(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.reply_support_request(uuid,text,boolean) TO authenticated;
GRANT EXECUTE ON FUNCTION public.list_support_requests(integer) TO authenticated;
GRANT EXECUTE ON FUNCTION public.update_support_request_status(uuid,text) TO authenticated;
