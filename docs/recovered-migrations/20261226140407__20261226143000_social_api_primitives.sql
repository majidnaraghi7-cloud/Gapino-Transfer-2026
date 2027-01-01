
ALTER TABLE public.conversations
  ADD CONSTRAINT conversations_group_id_unique UNIQUE (group_id);

ALTER TABLE public.messages
  ADD COLUMN client_message_id text;

ALTER TABLE public.messages
  ADD CONSTRAINT messages_client_message_id_length
  CHECK (client_message_id IS NULL OR char_length(client_message_id) BETWEEN 1 AND 100);

ALTER TABLE public.messages
  ADD CONSTRAINT messages_sender_client_message_id_unique
  UNIQUE (sender_id, client_message_id);

CREATE OR REPLACE FUNCTION public.get_or_create_direct_conversation(p_peer_id uuid)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_user_id uuid := auth.uid();
  v_conversation_id uuid;
  v_pair_key text;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;
  IF p_peer_id IS NULL OR p_peer_id = v_user_id THEN
    RAISE EXCEPTION 'A different peer is required';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = p_peer_id) THEN
    RAISE EXCEPTION 'Profile not found';
  END IF;
  IF private.is_blocked_pair(v_user_id, p_peer_id) THEN
    RAISE EXCEPTION 'Conversation unavailable due to block settings';
  END IF;

  v_pair_key := LEAST(v_user_id::text, p_peer_id::text) || ':' ||
                GREATEST(v_user_id::text, p_peer_id::text);
  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended(v_pair_key, 0)
  );

  SELECT c.id INTO v_conversation_id
  FROM public.conversations c
  JOIN public.conversation_members mine
    ON mine.conversation_id = c.id AND mine.user_id = v_user_id
  JOIN public.conversation_members peer
    ON peer.conversation_id = c.id AND peer.user_id = p_peer_id
  WHERE c.kind = 'direct' AND c.group_id IS NULL
  ORDER BY c.created_at
  LIMIT 1;

  IF v_conversation_id IS NOT NULL THEN
    RETURN v_conversation_id;
  END IF;

  INSERT INTO public.conversations(created_by, kind, group_id)
  VALUES (v_user_id, 'direct', NULL)
  RETURNING id INTO v_conversation_id;

  INSERT INTO public.conversation_members(conversation_id, user_id, role)
  VALUES (v_conversation_id, p_peer_id, 'member');

  RETURN v_conversation_id;
END;
$function$;

CREATE OR REPLACE FUNCTION public.get_or_create_group_conversation(p_group_id uuid)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_user_id uuid := auth.uid();
  v_visibility text;
  v_conversation_id uuid;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;
  IF p_group_id IS NULL THEN
    RAISE EXCEPTION 'Group is required';
  END IF;

  SELECT g.visibility INTO v_visibility
  FROM public.groups g
  WHERE g.id = p_group_id;

  IF v_visibility IS NULL THEN
    RAISE EXCEPTION 'Group not found';
  END IF;

  IF v_visibility = 'public' THEN
    INSERT INTO public.group_members(group_id, user_id, role, status)
    VALUES (p_group_id, v_user_id, 'member', 'active')
    ON CONFLICT (group_id, user_id) DO NOTHING;
  ELSIF NOT EXISTS (
    SELECT 1
    FROM public.group_members gm
    WHERE gm.group_id = p_group_id
      AND gm.user_id = v_user_id
      AND gm.status = 'active'
  ) THEN
    RAISE EXCEPTION 'Group membership required';
  END IF;

  INSERT INTO public.conversations(created_by, kind, group_id)
  VALUES (v_user_id, 'group', p_group_id)
  ON CONFLICT (group_id) DO NOTHING;

  SELECT c.id INTO v_conversation_id
  FROM public.conversations c
  WHERE c.group_id = p_group_id;

  IF v_conversation_id IS NULL THEN
    RAISE EXCEPTION 'Group conversation could not be created';
  END IF;

  RETURN v_conversation_id;
END;
$function$;

CREATE OR REPLACE FUNCTION private.is_gapino_moderator()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO 'pg_catalog', 'pg_temp'
AS $function$
  SELECT COALESCE(
    (auth.jwt() -> 'app_metadata' ->> 'role') IN ('admin', 'moderator'),
    false
  );
$function$;

ALTER TABLE public.reports
  ADD COLUMN reviewed_by uuid REFERENCES public.profiles(id),
  ADD COLUMN reviewed_at timestamptz;

CREATE TABLE public.moderation_audit (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  report_id uuid NOT NULL REFERENCES public.reports(id) ON DELETE CASCADE,
  actor_id uuid REFERENCES public.profiles(id),
  old_status text NOT NULL,
  new_status text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.moderation_audit ENABLE ROW LEVEL SECURITY;
GRANT SELECT ON public.moderation_audit TO authenticated;

DROP POLICY IF EXISTS reports_select_moderator ON public.reports;
CREATE POLICY reports_select_moderator
ON public.reports
FOR SELECT
TO authenticated
USING (private.is_gapino_moderator());

DROP POLICY IF EXISTS reports_update_moderator ON public.reports;
CREATE POLICY reports_update_moderator
ON public.reports
FOR UPDATE
TO authenticated
USING (private.is_gapino_moderator())
WITH CHECK (private.is_gapino_moderator());

CREATE POLICY moderation_audit_select_moderator
ON public.moderation_audit
FOR SELECT
TO authenticated
USING (private.is_gapino_moderator());

CREATE OR REPLACE FUNCTION private.set_report_review_metadata()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog', 'pg_temp'
AS $function$
BEGIN
  IF NEW.status IS DISTINCT FROM OLD.status THEN
    IF NOT (
      (OLD.status = 'pending' AND NEW.status IN ('reviewing', 'resolved', 'rejected'))
      OR (OLD.status = 'reviewing' AND NEW.status IN ('resolved', 'rejected'))
    ) THEN
      RAISE EXCEPTION 'Invalid report status transition';
    END IF;
    NEW.reviewed_by := (SELECT auth.uid());
    NEW.reviewed_at := now();
  END IF;
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION private.audit_report_status_change()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog', 'pg_temp'
AS $function$
BEGIN
  IF NEW.status IS DISTINCT FROM OLD.status THEN
    INSERT INTO public.moderation_audit(
      report_id, actor_id, old_status, new_status
    ) VALUES (
      NEW.id, (SELECT auth.uid()), OLD.status, NEW.status
    );
  END IF;
  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS reports_set_review_metadata ON public.reports;
CREATE TRIGGER reports_set_review_metadata
BEFORE UPDATE ON public.reports
FOR EACH ROW
EXECUTE FUNCTION private.set_report_review_metadata();

DROP TRIGGER IF EXISTS reports_audit_status_change ON public.reports;
CREATE TRIGGER reports_audit_status_change
AFTER UPDATE ON public.reports
FOR EACH ROW
EXECUTE FUNCTION private.audit_report_status_change();

REVOKE ALL ON FUNCTION public.get_or_create_direct_conversation(uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.get_or_create_group_conversation(uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION private.is_gapino_moderator() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_or_create_direct_conversation(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_or_create_group_conversation(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION private.is_gapino_moderator() TO authenticated;
