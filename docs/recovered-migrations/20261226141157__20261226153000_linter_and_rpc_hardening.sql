
ALTER TABLE public.conversations
  DROP CONSTRAINT IF EXISTS conversations_group_id_unique;

CREATE OR REPLACE FUNCTION private.get_or_create_direct_conversation(p_peer_id uuid)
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

CREATE OR REPLACE FUNCTION private.get_or_create_group_conversation(p_group_id uuid)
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

  INSERT INTO public.conversation_members(conversation_id, user_id, role)
  VALUES (v_conversation_id, v_user_id, 'member')
  ON CONFLICT (conversation_id, user_id) DO NOTHING;

  RETURN v_conversation_id;
END;
$function$;

CREATE OR REPLACE FUNCTION public.get_or_create_direct_conversation(p_peer_id uuid)
RETURNS uuid
LANGUAGE sql
SECURITY INVOKER
SET search_path TO ''
AS $function$
  SELECT private.get_or_create_direct_conversation(p_peer_id);
$function$;

CREATE OR REPLACE FUNCTION public.get_or_create_group_conversation(p_group_id uuid)
RETURNS uuid
LANGUAGE sql
SECURITY INVOKER
SET search_path TO ''
AS $function$
  SELECT private.get_or_create_group_conversation(p_group_id);
$function$;

GRANT USAGE ON SCHEMA private TO authenticated;
REVOKE ALL ON FUNCTION private.get_or_create_direct_conversation(uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION private.get_or_create_group_conversation(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.get_or_create_direct_conversation(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION private.get_or_create_group_conversation(uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.get_or_create_direct_conversation(uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.get_or_create_group_conversation(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_or_create_direct_conversation(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_or_create_group_conversation(uuid) TO authenticated;

DROP POLICY IF EXISTS reports_select_moderator ON public.reports;
DROP POLICY IF EXISTS reports_select_own ON public.reports;
CREATE POLICY reports_select_visible
ON public.reports
FOR SELECT
TO authenticated
USING (
  reporter_id = (SELECT auth.uid())
  OR private.is_gapino_moderator()
);
