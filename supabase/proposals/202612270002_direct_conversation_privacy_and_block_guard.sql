-- PROPOSAL ONLY — NOT APPLIED TO THE LIVE PROJECT.
-- Reconcile against all 26 deployed migrations and review policy semantics first.
-- Purpose:
--   1) Enforce public + username-discoverable profile eligibility in the
--      transactional direct-conversation RPC, not only in Flutter.
--   2) Prevent new messages in a direct conversation when either participant
--      has blocked the other.
-- Existing live trigger conversations_add_creator inserts the creator's
-- owner membership. This RPC intentionally inserts only the peer membership.

create or replace function private.get_or_create_direct_conversation(
  p_peer_id uuid
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_conversation_id uuid;
  v_pair_key text;
begin
  if v_user_id is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  if p_peer_id is null or p_peer_id = v_user_id then
    raise exception 'A different peer is required';
  end if;

  -- Enforce the same discovery contract as username lookup on the server.
  if not exists (
    select 1
    from public.profiles p
    where p.id = p_peer_id
      and p.visibility = 'public'
      and p.discoverable_by_username is true
  ) then
    raise exception 'Profile unavailable';
  end if;

  if private.is_blocked_pair(v_user_id, p_peer_id) then
    raise exception 'Conversation unavailable due to block settings';
  end if;

  v_pair_key := least(v_user_id::text, p_peer_id::text) || ':' ||
                greatest(v_user_id::text, p_peer_id::text);
  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended(v_pair_key, 0)
  );

  -- Recheck after obtaining the pair lock.
  if private.is_blocked_pair(v_user_id, p_peer_id) then
    raise exception 'Conversation unavailable due to block settings';
  end if;

  if not exists (
    select 1
    from public.profiles p
    where p.id = p_peer_id
      and p.visibility = 'public'
      and p.discoverable_by_username is true
  ) then
    raise exception 'Profile unavailable';
  end if;

  select c.id into v_conversation_id
  from public.conversations c
  join public.conversation_members mine
    on mine.conversation_id = c.id and mine.user_id = v_user_id
  join public.conversation_members peer
    on peer.conversation_id = c.id and peer.user_id = p_peer_id
  where c.kind = 'direct' and c.group_id is null
  order by c.created_at
  limit 1;

  if v_conversation_id is not null then
    return v_conversation_id;
  end if;

  insert into public.conversations(created_by, kind, group_id)
  values (v_user_id, 'direct', null)
  returning id into v_conversation_id;

  -- conversations_add_creator trigger creates the caller's owner membership.
  insert into public.conversation_members(conversation_id, user_id, role)
  values (v_conversation_id, p_peer_id, 'member');

  return v_conversation_id;
end;
$$;

revoke all on function private.get_or_create_direct_conversation(uuid)
  from public, anon;
grant execute on function private.get_or_create_direct_conversation(uuid)
  to authenticated;

-- The existing INSERT policy verifies sender identity and membership. Add
-- the direct-peer block condition so an already-created direct conversation
-- cannot continue accepting messages after a block. Group conversations
-- retain group semantics; pairwise blocks do not silence an entire group.
drop policy if exists messages_insert_member on public.messages;
create policy messages_insert_member
on public.messages
for insert
to authenticated
with check (
  sender_id = (select auth.uid())
  and private.is_conversation_member(conversation_id)
  and not exists (
    select 1
    from public.conversations c
    join public.conversation_members peer
      on peer.conversation_id = c.id
    where c.id = messages.conversation_id
      and c.kind = 'direct'
      and peer.user_id <> (select auth.uid())
      and private.is_blocked_pair((select auth.uid()), peer.user_id)
  )
);

-- This policy proposal intentionally does not delete conversation membership
-- or historical messages. Product decision is required before deciding whether
-- a block should also hide pre-existing history from either participant.
