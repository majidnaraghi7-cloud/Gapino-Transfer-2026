ALTER TABLE public.notifications
  DROP CONSTRAINT notifications_kind_check;

ALTER TABLE public.notifications
  ADD CONSTRAINT notifications_kind_check
  CHECK (
    kind = ANY (ARRAY[
      'follow', 'follow_request', 'like', 'comment', 'message',
      'group_invite', 'channel_invite', 'group_invite_accepted',
      'channel_invite_accepted', 'channel_post', 'system'
    ]::text[])
  );

CREATE OR REPLACE FUNCTION private.notify_social_membership_event()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_actor uuid;
  v_recipient uuid;
  v_owner uuid;
  v_resource_name text;
  v_kind text;
  v_title text;
  v_target_type text;
  v_target_id uuid;
BEGIN
  v_actor := auth.uid();

  IF TG_TABLE_NAME = 'group_members' THEN
    v_target_type := 'group';
    v_target_id := NEW.group_id;
    SELECT g.owner_id, g.name
      INTO v_owner, v_resource_name
    FROM public.groups g
    WHERE g.id = NEW.group_id;
  ELSIF TG_TABLE_NAME = 'channel_members' THEN
    v_target_type := 'channel';
    v_target_id := NEW.channel_id;
    SELECT c.owner_id, c.name
      INTO v_owner, v_resource_name
    FROM public.channels c
    WHERE c.id = NEW.channel_id;
  ELSE
    RETURN NEW;
  END IF;

  IF TG_OP = 'INSERT' AND NEW.status = 'invited' THEN
    v_recipient := NEW.user_id;
    v_kind := CASE WHEN v_target_type = 'group'
      THEN 'group_invite' ELSE 'channel_invite' END;
    v_title := CASE WHEN v_target_type = 'group'
      THEN 'دعوت به گروه' ELSE 'دعوت به کانال' END;
  ELSIF TG_OP = 'UPDATE'
        AND OLD.status = 'invited'
        AND NEW.status = 'active' THEN
    v_recipient := v_owner;
    v_actor := NEW.user_id;
    v_kind := CASE WHEN v_target_type = 'group'
      THEN 'group_invite_accepted' ELSE 'channel_invite_accepted' END;
    v_title := CASE WHEN v_target_type = 'group'
      THEN 'دعوت گروه پذیرفته شد' ELSE 'دعوت کانال پذیرفته شد' END;
  ELSE
    RETURN NEW;
  END IF;

  IF v_recipient IS NULL OR v_actor IS NULL OR v_recipient = v_actor THEN
    RETURN NEW;
  END IF;

  IF private.is_blocked_pair(v_recipient, v_actor) THEN
    RETURN NEW;
  END IF;

  INSERT INTO public.notifications(
    user_id, actor_id, kind, title, body, target_type, target_id
  ) VALUES (
    v_recipient,
    v_actor,
    v_kind,
    v_title,
    COALESCE(v_resource_name, 'گپینو'),
    v_target_type,
    v_target_id
  );

  RETURN NEW;
END;
$function$;

CREATE TRIGGER group_members_notify_invitation
AFTER INSERT OR UPDATE OF status
ON public.group_members
FOR EACH ROW
EXECUTE FUNCTION private.notify_social_membership_event();

CREATE TRIGGER channel_members_notify_invitation
AFTER INSERT OR UPDATE OF status
ON public.channel_members
FOR EACH ROW
EXECUTE FUNCTION private.notify_social_membership_event();

REVOKE ALL ON FUNCTION private.notify_social_membership_event() FROM PUBLIC, anon, authenticated;
