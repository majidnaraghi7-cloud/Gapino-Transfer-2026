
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

  INSERT INTO public.conversation_members(conversation_id, user_id, role)
  VALUES (v_conversation_id, v_user_id, 'member')
  ON CONFLICT (conversation_id, user_id) DO NOTHING;

  RETURN v_conversation_id;
END;
$function$;

DROP POLICY IF EXISTS stories_update_self ON public.stories;
CREATE POLICY stories_update_self
ON public.stories
FOR UPDATE
TO authenticated
USING (author_id = (SELECT auth.uid()))
WITH CHECK (author_id = (SELECT auth.uid()));

CREATE OR REPLACE FUNCTION private.cleanup_social_links_on_block()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog', 'pg_temp'
AS $function$
BEGIN
  DELETE FROM public.follows
  WHERE (follower_id = NEW.blocker_id AND followed_id = NEW.blocked_id)
     OR (follower_id = NEW.blocked_id AND followed_id = NEW.blocker_id);
  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS blocks_cleanup_social_links ON public.blocks;
CREATE TRIGGER blocks_cleanup_social_links
AFTER INSERT ON public.blocks
FOR EACH ROW
EXECUTE FUNCTION private.cleanup_social_links_on_block();
