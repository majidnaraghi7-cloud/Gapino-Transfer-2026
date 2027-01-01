
CREATE OR REPLACE FUNCTION private.notify_follow_event()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog', 'pg_temp'
AS $function$
DECLARE
  v_actor_name text;
  v_recipient uuid;
  v_kind text;
  v_title text;
  v_target uuid;
BEGIN
  IF TG_OP = 'INSERT' THEN
    v_recipient := NEW.followed_id;
    v_target := NEW.follower_id;
    IF NEW.status = 'pending' THEN
      v_kind := 'follow_request';
      v_title := 'درخواست دنبال‌کردن';
    ELSIF NEW.status = 'accepted' THEN
      v_kind := 'new_follower';
      v_title := 'دنبال‌کنندهٔ جدید';
    ELSE
      RETURN NEW;
    END IF;
  ELSIF TG_OP = 'UPDATE' AND OLD.status IS DISTINCT FROM NEW.status
        AND NEW.status = 'accepted' THEN
    v_recipient := NEW.follower_id;
    v_target := NEW.followed_id;
    v_kind := 'follow_accepted';
    v_title := 'درخواست دنبال‌کردن پذیرفته شد';
  ELSE
    RETURN NEW;
  END IF;

  IF private.is_blocked_pair(NEW.follower_id, NEW.followed_id) THEN
    RETURN NEW;
  END IF;

  SELECT COALESCE(NULLIF(p.display_name, ''), 'عضو گپینو')
    INTO v_actor_name
  FROM public.profiles p
  WHERE p.id = v_target;

  INSERT INTO public.notifications(
    user_id, actor_id, kind, title, body, target_type, target_id
  ) VALUES (
    v_recipient,
    v_target,
    v_kind,
    v_title,
    COALESCE(v_actor_name, 'عضو گپینو'),
    'profile',
    v_target
  );

  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS follows_notify_event ON public.follows;
CREATE TRIGGER follows_notify_event
AFTER INSERT OR UPDATE OF status ON public.follows
FOR EACH ROW
EXECUTE FUNCTION private.notify_follow_event();
