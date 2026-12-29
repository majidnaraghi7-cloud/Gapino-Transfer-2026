ALTER POLICY groups_select_visible
ON public.groups
USING (
  owner_id = (SELECT auth.uid())
  OR visibility = 'public'
  OR private.is_group_member(id)
  OR EXISTS (
    SELECT 1
    FROM public.group_members gm
    WHERE gm.group_id = groups.id
      AND gm.user_id = (SELECT auth.uid())
      AND gm.status = 'invited'
  )
);

ALTER POLICY channels_select_visible
ON public.channels
USING (
  owner_id = (SELECT auth.uid())
  OR visibility = 'public'
  OR private.is_channel_member(id)
  OR EXISTS (
    SELECT 1
    FROM public.channel_members cm
    WHERE cm.channel_id = channels.id
      AND cm.user_id = (SELECT auth.uid())
      AND cm.status = 'invited'
  )
);

ALTER POLICY group_members_update_manager
ON public.group_members
USING (
  private.can_manage_group(group_id)
  OR (user_id = (SELECT auth.uid()) AND status = 'invited')
)
WITH CHECK (
  private.can_manage_group(group_id)
  OR (user_id = (SELECT auth.uid()) AND status = 'active')
);

ALTER POLICY channel_members_update_manager
ON public.channel_members
USING (
  private.can_manage_channel(channel_id)
  OR (user_id = (SELECT auth.uid()) AND status = 'invited')
)
WITH CHECK (
  private.can_manage_channel(channel_id)
  OR (user_id = (SELECT auth.uid()) AND status = 'active')
);

DROP POLICY groups_select_invited_members ON public.groups;
DROP POLICY channels_select_invited_members ON public.channels;
DROP POLICY group_members_accept_own_invitation ON public.group_members;
DROP POLICY channel_members_accept_own_invitation ON public.channel_members;
