CREATE POLICY groups_select_invited_members
ON public.groups
FOR SELECT
TO authenticated
USING (
  EXISTS (
    SELECT 1
    FROM public.group_members gm
    WHERE gm.group_id = groups.id
      AND gm.user_id = (SELECT auth.uid())
      AND gm.status = 'invited'
  )
);

CREATE POLICY channels_select_invited_members
ON public.channels
FOR SELECT
TO authenticated
USING (
  EXISTS (
    SELECT 1
    FROM public.channel_members cm
    WHERE cm.channel_id = channels.id
      AND cm.user_id = (SELECT auth.uid())
      AND cm.status = 'invited'
  )
);

CREATE POLICY group_members_accept_own_invitation
ON public.group_members
FOR UPDATE
TO authenticated
USING (
  user_id = (SELECT auth.uid())
  AND status = 'invited'
)
WITH CHECK (
  user_id = (SELECT auth.uid())
  AND status = 'active'
);

CREATE POLICY channel_members_accept_own_invitation
ON public.channel_members
FOR UPDATE
TO authenticated
USING (
  user_id = (SELECT auth.uid())
  AND status = 'invited'
)
WITH CHECK (
  user_id = (SELECT auth.uid())
  AND status = 'active'
);

GRANT UPDATE (status) ON TABLE public.group_members TO authenticated;
GRANT UPDATE (status) ON TABLE public.channel_members TO authenticated;
