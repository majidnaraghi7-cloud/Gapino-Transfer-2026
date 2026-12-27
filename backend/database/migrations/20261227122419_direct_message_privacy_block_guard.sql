-- Applied to the live Supabase project as migration 20261227122419.
-- Original proposal retained for traceability; see matching migration file.
-- Purpose:
--   1) Enforce public + username-discoverable profile eligibility in the
--      transactional direct-conversation RPC, not only in Flutter.
--   2) Serialize direct conversation creation, direct message insertion and
--      block creation on the same pair-level transaction advisory lock.
--   3) Prevent new direct messages after either participant blocks the other.
-- Existing live trigger conversations_add_creator inserts the creator's
-- owner membership. This RPC intentionally inserts only the peer membership.

create or replace function private.lock_social_pair(
  p_user_a uuid,
  p_user_b uuid
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_pair_key text;
begin
  if p_user_a is null or p_user_b is null or p_user_a = p_user_b then
    return;
  end if;

  v_pair_key := least(p_user_a::text, p_user_b::text) || ':' ||
                greatest(p_user_a::text, p_user_b::text);
  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended(v_pair_key, 0)
  );
end;
$$;

revoke all on function private.lock_social_pair(uuid, uuid)
  from public, anon, authenticated;

create or replace function private.lock_block_pair_before_insert()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.lock_social_pair(new.blocker_id, new.blocked_id);
  return new;
end;
$$;

revoke all on function private.lock_block_pair_before_insert()
  from public, anon, authenticated;

drop trigger if exists blocks_lock_pair_before_insert on public.blocks;
create trigger blocks_lock_pair_before_insert
before insert on public.blocks
for each row execute function private.lock_block_pair_before_insert();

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
begin
  if v_user_id is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  if p_peer_id is null or p_peer_id = v_user_id then
    raise exception 'A different peer is required';
  end if;

  perform private.lock_social_pair(v_user_id, p_peer_id);

  -- Recheck eligibility and block state while holding the same pair lock
  -- used by the BEFORE INSERT block trigger.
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

create or replace function private.guard_direct_message_block()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_kind text;
  v_peer_id uuid;
begin
  if new.sender_id is distinct from auth.uid() then
    raise exception 'Message sender must match authenticated user'
      using errcode = '42501';
  end if;

  select c.kind, peer.user_id
    into v_kind, v_peer_id
  from public.conversations c
  join public.conversation_members peer
    on peer.conversation_id = c.id
   and peer.user_id <> new.sender_id
  where c.id = new.conversation_id
    and c.kind = 'direct'
  limit 1;

  if v_kind = 'direct' and v_peer_id is not null then
    perform private.lock_social_pair(new.sender_id, v_peer_id);
    if private.is_blocked_pair(new.sender_id, v_peer_id) then
      raise exception 'Direct messaging is unavailable due to block settings';
    end if;
  end if;

  return new;
end;
$$;

revoke all on function private.guard_direct_message_block()
  from public, anon, authenticated;

drop trigger if exists messages_guard_direct_block on public.messages;
-- Guard only new message creation. Existing message edits/deletes have their
-- own authorization rules and must not be coupled to auth.uid() in this trigger.
create trigger messages_guard_direct_block
before insert on public.messages
for each row execute function private.guard_direct_message_block();


-- Deployment note: the live public.get_or_create_direct_conversation(uuid)
-- SQL wrapper delegates to private.get_or_create_direct_conversation(uuid).
-- Replacing the private implementation therefore preserves the client RPC
-- contract; do not create a second public RPC or change the Flutter call name.

-- This proposal does not delete conversation membership or historical
-- messages. Product decision is still required on whether blocking should
-- hide old history, not merely prevent future direct messages.
