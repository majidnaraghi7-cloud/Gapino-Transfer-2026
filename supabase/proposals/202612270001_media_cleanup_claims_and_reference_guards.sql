-- PROPOSAL ONLY — NOT APPLIED TO THE LIVE PROJECT.
-- Add a transactional tombstone/lock so an orphan cannot be re-referenced
-- between the reference check and Storage deletion.
-- Review against the complete migration history before applying.

create schema if not exists private;

create table if not exists private.media_cleanup_claims (
  bucket_id text not null check (bucket_id in ('avatars', 'chat-attachments')),
  object_path text not null,
  claimed_at timestamptz not null default now(),
  primary key (bucket_id, object_path)
);

-- Preserve existing private-schema grants; add only the usage needed by the RLS helper.
grant usage on schema private to authenticated, service_role;
revoke all on table private.media_cleanup_claims from public, anon, authenticated;
grant all on table private.media_cleanup_claims to service_role;

create or replace function private.media_path_available(
  p_bucket text,
  p_object_path text
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
begin
  if p_object_path is null then
    return true;
  end if;

  if p_bucket not in ('avatars', 'chat-attachments') then
    return false;
  end if;

  -- Do not use ordinary remove() when bucket versioning is enabled or
  -- suspended; that may create a delete marker instead of freeing the bytes.
  if not exists (
    select 1 from storage.buckets b
    where b.id = p_bucket
      and b.public = false
      and b.versioning_status = 'DISABLED'
  ) then
    return false;
  end if;

  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended(p_bucket || ':' || p_object_path, 0)
  );

  return not exists (
    select 1
    from private.media_cleanup_claims c
    where c.bucket_id = p_bucket
      and c.object_path = p_object_path
  );
end;
$$;

revoke all on function private.media_path_available(text, text) from public, anon;
grant execute on function private.media_path_available(text, text) to authenticated, service_role;

create or replace function public.claim_media_cleanup_path(
  p_bucket text,
  p_object_path text,
  p_older_than timestamptz
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
begin
  if p_bucket = 'avatars' then
    if p_object_path !~ '^[0-9a-fA-F-]{36}/avatar_[0-9]+[.](jpg|png|webp)$' then
      return false;
    end if;
  elsif p_bucket = 'chat-attachments' then
    if p_object_path !~ '^[0-9a-fA-F-]{36}/[0-9a-fA-F-]{36}/[0-9]+[.](jpg|png|webp)$' then
      return false;
    end if;
  else
    return false;
  end if;

  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended(p_bucket || ':' || p_object_path, 0)
  );

  -- A previous run may have claimed this object but failed during Storage
  -- deletion. Reuse that durable claim so the next run can retry safely.
  if exists (
    select 1 from private.media_cleanup_claims c
    where c.bucket_id = p_bucket and c.object_path = p_object_path
  ) then
    return exists (
      select 1 from storage.objects o
      where o.bucket_id = p_bucket
        and o.name = p_object_path
        and o.created_at < p_older_than
        and o.is_delete_marker = false
        and o.is_versioned = false
    );
  end if;

  if not exists (
    select 1 from storage.objects o
    where o.bucket_id = p_bucket
      and o.name = p_object_path
      and o.created_at < p_older_than
      and o.is_delete_marker = false
      and o.is_versioned = false
  ) then
    return false;
  end if;

  if p_bucket = 'avatars' then
    if exists (select 1 from public.profiles p where p.avatar_path = p_object_path) then
      return false;
    end if;
  else
    if exists (select 1 from public.messages m where m.media_path = p_object_path) then
      return false;
    end if;
  end if;

  insert into private.media_cleanup_claims(bucket_id, object_path)
  values (p_bucket, p_object_path)
  on conflict (bucket_id, object_path) do nothing;

  return true;
end;
$$;

revoke all on function public.claim_media_cleanup_path(text, text, timestamptz) from public, anon, authenticated;
grant execute on function public.claim_media_cleanup_path(text, text, timestamptz) to service_role;

-- Preserve the existing self-update rule, but prevent a profile from being
-- changed to a path that has been claimed for deletion or belongs to another
-- user's avatar directory.
alter policy profiles_update_self on public.profiles
with check (
  id = (select auth.uid())
  and (
    avatar_path is null
    or (
      split_part(avatar_path, '/', 1) = id::text
      and private.media_path_available('avatars', avatar_path)
      and exists (
        select 1 from storage.objects o
        where o.bucket_id = 'avatars'
          and o.name = avatar_path
          and o.owner = (select auth.uid())
      )
    )
  )
);

-- A message may reference only an existing image object uploaded by its
-- sender into this same conversation. The lock prevents a concurrent cleanup
-- claim from racing a new message reference.
alter policy messages_insert_member on public.messages
with check (
  sender_id = (select auth.uid())
  and private.is_conversation_member(conversation_id)
  and (
    media_path is null
    or (
      message_type = 'image'
      and split_part(media_path, '/', 1) = conversation_id::text
      and split_part(media_path, '/', 2) = sender_id::text
      and private.media_path_available('chat-attachments', media_path)
      and exists (
        select 1 from storage.objects o
        where o.bucket_id = 'chat-attachments'
          and o.name = media_path
          and o.owner = (select auth.uid())
      )
    )
  )
);

-- Apply the same guard to profile creation so no new profile can point at a
-- foreign or already-claimed avatar object.
alter policy profiles_insert_self on public.profiles
with check (
  id = (select auth.uid())
  and (
    avatar_path is null
    or (
      split_part(avatar_path, '/', 1) = id::text
      and private.media_path_available('avatars', avatar_path)
      and exists (
        select 1 from storage.objects o
        where o.bucket_id = 'avatars'
          and o.name = avatar_path
          and o.owner = (select auth.uid())
      )
    )
  )
);

-- Also guard edits to an existing message so an image path cannot be
-- reintroduced after its cleanup claim has committed.
alter policy messages_update_sender on public.messages
with check (
  sender_id = (select auth.uid())
  and private.is_conversation_member(conversation_id)
  and (
    media_path is null
    or (
      message_type = 'image'
      and split_part(media_path, '/', 1) = conversation_id::text
      and split_part(media_path, '/', 2) = sender_id::text
      and private.media_path_available('chat-attachments', media_path)
      and exists (
        select 1 from storage.objects o
        where o.bucket_id = 'chat-attachments'
          and o.name = media_path
          and o.owner = (select auth.uid())
      )
    )
  )
);
