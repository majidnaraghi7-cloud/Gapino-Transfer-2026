
CREATE OR REPLACE FUNCTION private.is_blocked_pair(p_user_a uuid, p_user_b uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO 'pg_catalog', 'pg_temp'
AS $function$
  SELECT CASE
    WHEN p_user_a IS NULL OR p_user_b IS NULL OR p_user_a = p_user_b THEN false
    ELSE EXISTS (
      SELECT 1
      FROM public.blocks b
      WHERE (b.blocker_id = p_user_a AND b.blocked_id = p_user_b)
         OR (b.blocker_id = p_user_b AND b.blocked_id = p_user_a)
    )
  END;
$function$;

CREATE OR REPLACE FUNCTION private.is_conversation_member(p_conversation_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO 'pg_catalog', 'pg_temp'
AS $function$
  SELECT
    EXISTS (
      SELECT 1
      FROM public.conversation_members cm
      WHERE cm.conversation_id = p_conversation_id
        AND cm.user_id = (SELECT auth.uid())
    )
    AND EXISTS (
      SELECT 1
      FROM public.conversations c
      WHERE c.id = p_conversation_id
        AND (
          (
            c.group_id IS NULL
            AND NOT EXISTS (
              SELECT 1
              FROM public.conversation_members peer
              WHERE peer.conversation_id = c.id
                AND peer.user_id <> (SELECT auth.uid())
                AND private.is_blocked_pair((SELECT auth.uid()), peer.user_id)
            )
          )
          OR (
            c.group_id IS NOT NULL
            AND private.is_group_member(c.group_id)
          )
        )
    );
$function$;

CREATE OR REPLACE FUNCTION private.notify_conversation_message()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog', 'pg_temp'
AS $function$
DECLARE
  sender_label text;
BEGIN
  SELECT COALESCE(NULLIF(p.display_name, ''), 'کاربر گپینو')
    INTO sender_label
  FROM public.profiles p
  WHERE p.id = new.sender_id;

  INSERT INTO public.notifications(
    user_id, actor_id, kind, title, body, target_type, target_id
  )
  SELECT
    cm.user_id,
    new.sender_id,
    'message',
    'پیام جدید',
    sender_label,
    'conversation',
    new.conversation_id
  FROM public.conversation_members cm
  JOIN public.conversations c ON c.id = cm.conversation_id
  WHERE cm.conversation_id = new.conversation_id
    AND cm.user_id <> new.sender_id
    AND (
      c.group_id IS NULL
      OR EXISTS (
        SELECT 1
        FROM public.group_members gm
        WHERE gm.group_id = c.group_id
          AND gm.user_id = cm.user_id
          AND gm.status = 'active'
      )
    )
    AND NOT private.is_blocked_pair(cm.user_id, new.sender_id)
    AND NOT (
      cm.muted_until IS NOT NULL
      AND cm.muted_until > now()
    );

  RETURN new;
END;
$function$;

DROP POLICY IF EXISTS stories_select_visible ON public.stories;
CREATE POLICY stories_select_visible
ON public.stories
FOR SELECT
TO authenticated
USING (
  expires_at > now()
  AND (
    author_id = (SELECT auth.uid())
    OR (
      NOT private.is_blocked_pair(author_id, (SELECT auth.uid()))
      AND (
        (
          visibility = 'public'
          AND EXISTS (
            SELECT 1
            FROM public.profiles pr
            WHERE pr.id = stories.author_id
              AND pr.visibility = 'public'
          )
        )
        OR (
          visibility = 'followers'
          AND EXISTS (
            SELECT 1
            FROM public.follows f
            WHERE f.follower_id = (SELECT auth.uid())
              AND f.followed_id = stories.author_id
              AND f.status = 'accepted'
          )
        )
      )
    )
  )
);

DROP POLICY IF EXISTS posts_select_visible ON public.posts;
CREATE POLICY posts_select_visible
ON public.posts
FOR SELECT
TO authenticated
USING (
  author_id = (SELECT auth.uid())
  OR (
    page_id IS NOT NULL
    AND EXISTS (
      SELECT 1
      FROM public.pages pg
      WHERE pg.id = posts.page_id
        AND pg.visibility = 'public'
        AND posts.visibility = 'public'
    )
  )
  OR (
    page_id IS NULL
    AND NOT private.is_blocked_pair(author_id, (SELECT auth.uid()))
    AND (
      (
        visibility = 'public'
        AND EXISTS (
          SELECT 1
          FROM public.profiles pr
          WHERE pr.id = posts.author_id
            AND pr.visibility = 'public'
        )
      )
      OR (
        visibility = 'followers'
        AND EXISTS (
          SELECT 1
          FROM public.follows f
          WHERE f.follower_id = (SELECT auth.uid())
            AND f.followed_id = posts.author_id
            AND f.status = 'accepted'
        )
      )
    )
  )
  OR (
    page_id IS NOT NULL
    AND private.is_page_member(page_id)
  )
);

DROP POLICY IF EXISTS follows_update_recipient ON public.follows;
CREATE POLICY follows_update_recipient
ON public.follows
FOR UPDATE
TO authenticated
USING (
  followed_id = (SELECT auth.uid())
  AND NOT private.is_blocked_pair(follower_id, followed_id)
)
WITH CHECK (
  followed_id = (SELECT auth.uid())
  AND NOT private.is_blocked_pair(follower_id, followed_id)
);

DROP POLICY IF EXISTS notifications_select_self ON public.notifications;
CREATE POLICY notifications_select_self
ON public.notifications
FOR SELECT
TO authenticated
USING (
  user_id = (SELECT auth.uid())
  AND (
    actor_id IS NULL
    OR NOT private.is_blocked_pair(actor_id, user_id)
  )
);

CREATE OR REPLACE FUNCTION private.can_view_story_media(p_object_path text)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO 'pg_catalog', 'pg_temp'
AS $function$
  SELECT EXISTS (
    SELECT 1
    FROM public.stories s
    JOIN public.profiles pr ON pr.id = s.author_id
    WHERE s.media_path = p_object_path
      AND s.expires_at > now()
      AND (
        s.author_id = (SELECT auth.uid())
        OR (
          NOT private.is_blocked_pair(s.author_id, (SELECT auth.uid()))
          AND (
            (s.visibility = 'public' AND pr.visibility = 'public')
            OR (
              s.visibility = 'followers'
              AND EXISTS (
                SELECT 1
                FROM public.follows f
                WHERE f.follower_id = (SELECT auth.uid())
                  AND f.followed_id = s.author_id
                  AND f.status = 'accepted'
              )
            )
          )
        )
      )
  );
$function$;

CREATE OR REPLACE FUNCTION private.can_view_post_media(p_object_path text)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO 'pg_catalog', 'pg_temp'
AS $function$
  SELECT EXISTS (
    SELECT 1
    FROM public.posts p
    LEFT JOIN public.profiles pr ON pr.id = p.author_id
    LEFT JOIN public.pages pg ON pg.id = p.page_id
    WHERE p.media_path = p_object_path
      AND (
        p.author_id = (SELECT auth.uid())
        OR (
          p.page_id IS NOT NULL
          AND (
            (pg.visibility = 'public' AND p.visibility = 'public')
            OR private.is_page_member(p.page_id)
          )
        )
        OR (
          p.page_id IS NULL
          AND NOT private.is_blocked_pair(p.author_id, (SELECT auth.uid()))
          AND (
            (p.visibility = 'public' AND pr.visibility = 'public')
            OR (
              p.visibility = 'followers'
              AND EXISTS (
                SELECT 1
                FROM public.follows f
                WHERE f.follower_id = (SELECT auth.uid())
                  AND f.followed_id = p.author_id
                  AND f.status = 'accepted'
              )
            )
          )
        )
      )
  );
$function$;

CREATE OR REPLACE FUNCTION private.can_view_avatar_media(p_object_path text)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO 'pg_catalog', 'pg_temp'
AS $function$
  SELECT EXISTS (
    SELECT 1
    FROM public.profiles p
    WHERE p.avatar_path = p_object_path
      AND (
        p.id = (SELECT auth.uid())
        OR (
          NOT private.is_blocked_pair(p.id, (SELECT auth.uid()))
          AND (
            p.visibility = 'public'
            OR EXISTS (
              SELECT 1
              FROM public.follows f
              WHERE f.follower_id = (SELECT auth.uid())
                AND f.followed_id = p.id
                AND f.status = 'accepted'
            )
          )
        )
      )
  );
$function$;

DROP POLICY IF EXISTS avatars_read_visible_profile ON storage.objects;
CREATE POLICY avatars_read_visible_profile
ON storage.objects
FOR SELECT
TO authenticated
USING (
  bucket_id = 'avatars'
  AND private.can_view_avatar_media(name)
);

DROP POLICY IF EXISTS story_media_read_visible ON storage.objects;
CREATE POLICY story_media_read_visible
ON storage.objects
FOR SELECT
TO authenticated
USING (
  bucket_id = 'story-media'
  AND private.can_view_story_media(name)
);

DROP POLICY IF EXISTS post_media_read_visible ON storage.objects;
CREATE POLICY post_media_read_visible
ON storage.objects
FOR SELECT
TO authenticated
USING (
  bucket_id = 'post-media'
  AND private.can_view_post_media(name)
);

REVOKE ALL ON FUNCTION private.is_blocked_pair(uuid, uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION private.is_conversation_member(uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION private.can_view_story_media(text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION private.can_view_post_media(text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION private.can_view_avatar_media(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.is_blocked_pair(uuid, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION private.is_conversation_member(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION private.can_view_story_media(text) TO authenticated;
GRANT EXECUTE ON FUNCTION private.can_view_post_media(text) TO authenticated;
GRANT EXECUTE ON FUNCTION private.can_view_avatar_media(text) TO authenticated;

CREATE INDEX IF NOT EXISTS stories_active_feed_idx
  ON public.stories (expires_at DESC, created_at DESC);
CREATE INDEX IF NOT EXISTS posts_feed_visibility_idx
  ON public.posts (visibility, created_at DESC);
CREATE INDEX IF NOT EXISTS messages_conversation_cursor_idx
  ON public.messages (conversation_id, created_at DESC, id DESC);
CREATE INDEX IF NOT EXISTS notifications_user_cursor_idx
  ON public.notifications (user_id, created_at DESC, id DESC);

DO $publication$
DECLARE
  target_table text;
BEGIN
  FOREACH target_table IN ARRAY ARRAY[
    'public.profiles',
    'public.follows',
    'public.blocks',
    'public.stories',
    'public.posts',
    'public.groups',
    'public.group_members',
    'public.conversations',
    'public.conversation_members'
  ]
  LOOP
    IF NOT EXISTS (
      SELECT 1
      FROM pg_publication_tables
      WHERE pubname = 'supabase_realtime'
        AND schemaname = split_part(target_table, '.', 1)
        AND tablename = split_part(target_table, '.', 2)
    ) THEN
      EXECUTE format(
        'ALTER PUBLICATION supabase_realtime ADD TABLE %s',
        target_table
      );
    END IF;
  END LOOP;
END;
$publication$;
