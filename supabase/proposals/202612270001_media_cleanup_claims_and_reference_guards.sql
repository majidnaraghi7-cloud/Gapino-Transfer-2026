-- PROPOSAL ONLY — NOT APPLIED TO THE LIVE PROJECT.
-- This proposal is based on a read-only audit of current policies and schemas.
-- Reconcile against the complete migration history before applying.
--
-- It covers every current public media reference discovered on 2026-12-27:
-- avatars: profiles/channels/groups/pages
-- chat-attachments: messages
-- post-media: channel_posts/posts
-- story-media: stories

create schema if not exists private;

create table if not exists private.media_cleanup_claims (
  bucket_id text not null check (
    bucket_id in ('avatars', 'chat-attachments', 'post-media', 'story-media')
  ),
  object_path text not null,
  claimed_at timestamptz not null default now(),
  primary key (bucket_id, object_path)
);

-- Preserve existing private-schema grants; add only the usage needed by helpers.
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

  if p_bucket not in ('avatars', 'chat-attachments', 'post-media', 'story-media') then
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

-- Centralized path ownership, object-existence and tombstone check used by
-- every RLS policy that can create or change a media reference.
create or replace function private.media_path_is_owned_and_available(
  p_bucket text,
  p_object_path text,
  p_owner uuid
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_parts text[];
begin
  if p_object_path is null then
    return true;
  end if;
  if p_owner is null then
    return false;
  end if;

  v_parts := pg_catalog.string_to_array(p_object_path, '/');

  if p_bucket = 'chat-attachments' then
    if pg_catalog.array_length(v_parts, 1) <> 3
       or v_parts[2] <> p_owner::text
       or v_parts[1] !~ '^[0-9a-fA-F-]{36}$'
       or v_parts[3] !~ '^[0-9]+[.](jpg|png|webp)$' then
      return false;
    end if;
  elsif p_bucket = 'avatars' then
    if pg_catalog.array_length(v_parts, 1) <> 2
       or v_parts[1] <> p_owner::text
       or v_parts[2] !~* '^[A-Za-z0-9_-][A-Za-z0-9._-]*[.](jpg|jpeg|png|webp) then
      return false;
    end if;
  elsif p_bucket in ('post-media', 'story-media') then
    if pg_catalog.array_length(v_parts, 1) < 2
       or v_parts[1] <> p_owner::text
       or p_object_path ~ '(^|/)\.\.?(/|$)'
       or p_object_path ~ '[^A-Za-z0-9_./-]'
       or p_object_path !~ '[.](jpg|jpeg|png|webp|mp4)$' then
      return false;
    end if;
  else
    return false;
  end if;

  if not private.media_path_available(p_bucket, p_object_path) then
    return false;
  end if;

  return exists (
    select 1
    from storage.objects o
    where o.bucket_id = p_bucket
      and o.name = p_object_path
      and o.owner = p_owner
      and o.is_delete_marker = false
  );
end;
$$;

revoke all on function private.media_path_is_owned_and_available(text, text, uuid) from public, anon;
grant execute on function private.media_path_is_owned_and_available(text, text, uuid) to authenticated, service_role;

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
    if p_object_path !~* '^[0-9a-fA-F-]{36}/[A-Za-z0-9_-][A-Za-z0-9._-]*[.](jpg|jpeg|png|webp) then
      return false;
    end if;
  elsif p_bucket = 'chat-attachments' then
    if p_object_path !~ '^[0-9a-fA-F-]{36}/[0-9a-fA-F-]{36}/[0-9]+[.](jpg|png|webp)$' then
      return false;
    end if;
  elsif p_bucket in ('post-media', 'story-media') then
    if pg_catalog.split_part(p_object_path, '/', 1) !~ '^[0-9a-fA-F-]{36}$'
       or p_object_path ~ '(^|/)\.\.?(/|$)'
       or p_object_path ~ '[^A-Za-z0-9_./-]'
       or p_object_path !~ '[.](jpg|jpeg|png|webp|mp4)$' then
      return false;
    end if;
  else
    return false;
  end if;

  -- Never treat a delete marker as permanent cleanup. These buckets must
  -- remain private and versioning-disabled for the Storage remove() call.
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

  -- Reuse a previous durable claim after a transient Storage API failure.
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
    if exists (
      select 1 from public.profiles p where p.avatar_path = p_object_path
      union all
      select 1 from public.channels c where c.avatar_path = p_object_path
      union all
      select 1 from public.groups g where g.avatar_path = p_object_path
      union all
      select 1 from public.pages pg where pg.avatar_path = p_object_path
    ) then
      return false;
    end if;
  elsif p_bucket = 'chat-attachments' then
    if exists (select 1 from public.messages m where m.media_path = p_object_path) then
      return false;
    end if;
  elsif p_bucket = 'post-media' then
    if exists (
      select 1 from public.channel_posts cp where cp.media_path = p_object_path
      union all
      select 1 from public.posts p where p.media_path = p_object_path
    ) then
      return false;
    end if;
  elsif p_bucket = 'story-media' then
    if exists (select 1 from public.stories s where s.media_path = p_object_path) then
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

-- Profile avatar references.
alter policy profiles_insert_self on public.profiles
with check (
  id = (select auth.uid())
  and private.media_path_is_owned_and_available('avatars', avatar_path, (select auth.uid()))
);
alter policy profiles_update_self on public.profiles
with check (
  id = (select auth.uid())
  and private.media_path_is_owned_and_available('avatars', avatar_path, (select auth.uid()))
);

-- Channel, group and page avatars share the private avatars bucket.
alter policy channels_insert_owner on public.channels
with check (
  owner_id = (select auth.uid())
  and private.media_path_is_owned_and_available('avatars', avatar_path, (select auth.uid()))
);
alter policy channels_update_owner on public.channels
with check (
  owner_id = (select auth.uid())
  and private.media_path_is_owned_and_available('avatars', avatar_path, (select auth.uid()))
);

alter policy groups_insert_owner on public.groups
with check (
  owner_id = (select auth.uid())
  and private.media_path_is_owned_and_available('avatars', avatar_path, (select auth.uid()))
);
alter policy groups_update_manager on public.groups
with check (
  private.can_manage_group(id)
  and private.media_path_is_owned_and_available('avatars', avatar_path, (select auth.uid()))
);

alter policy pages_insert_owner on public.pages
with check (
  owner_id = (select auth.uid())
  and private.media_path_is_owned_and_available('avatars', avatar_path, (select auth.uid()))
);
alter policy pages_update_owner on public.pages
with check (
  owner_id = (select auth.uid())
  and private.media_path_is_owned_and_available('avatars', avatar_path, (select auth.uid()))
);

-- Chat attachment references.
alter policy messages_insert_member on public.messages
with check (
  sender_id = (select auth.uid())
  and private.is_conversation_member(conversation_id)
  and (
    media_path is null
    or (
      message_type = 'image'
      and pg_catalog.split_part(media_path, '/', 1) = conversation_id::text
      and private.media_path_is_owned_and_available('chat-attachments', media_path, (select auth.uid()))
    )
  )
);
alter policy messages_update_sender on public.messages
with check (
  sender_id = (select auth.uid())
  and private.is_conversation_member(conversation_id)
  and (
    media_path is null
    or (
      message_type = 'image'
      and pg_catalog.split_part(media_path, '/', 1) = conversation_id::text
      and private.media_path_is_owned_and_available('chat-attachments', media_path, (select auth.uid()))
    )
  )
);

-- Channel posts and regular posts share post-media.
alter policy channel_posts_insert_manager on public.channel_posts
with check (
  author_id = (select auth.uid())
  and private.can_manage_channel(channel_id)
  and private.media_path_is_owned_and_available('post-media', media_path, (select auth.uid()))
);
alter policy channel_posts_update_author_or_manager on public.channel_posts
with check (
  (
    author_id = (select auth.uid())
    or private.can_manage_channel(channel_id)
  )
  and private.media_path_is_owned_and_available('post-media', media_path, (select auth.uid()))
);

alter policy posts_insert_author_or_page_member on public.posts
with check (
  author_id = (select auth.uid())
  and ((page_id is null) or private.is_page_member(page_id))
  and private.media_path_is_owned_and_available('post-media', media_path, (select auth.uid()))
);
alter policy posts_update_author on public.posts
with check (
  author_id = (select auth.uid())
  and private.media_path_is_owned_and_available('post-media', media_path, (select auth.uid()))
);

-- Stories use their own private bucket.
alter policy stories_insert_self on public.stories
with check (
  author_id = (select auth.uid())
  and expires_at > now()
  and expires_at <= (now() + interval '7 days')
  and private.media_path_is_owned_and_available('story-media', media_path, (select auth.uid()))
);
alter policy stories_update_self on public.stories
with check (
  author_id = (select auth.uid())
  and private.media_path_is_owned_and_available('story-media', media_path, (select auth.uid()))
);

-- Existing visibility helpers were profile/post-only. Extend them so entity
-- avatars and channel-post media can be viewed according to the same visibility
-- and membership rules already used by the corresponding table SELECT policies.
create or replace function private.can_view_avatar_media(p_object_path text)
returns boolean
language sql
stable
security definer
set search_path = pg_catalog, pg_temp
as $$
  select
    exists (
      select 1 from public.profiles p
      where p.avatar_path = p_object_path
        and (
          p.id = (select auth.uid())
          or (
            not private.is_blocked_pair(p.id, (select auth.uid()))
            and (
              p.visibility = 'public'
              or exists (
                select 1 from public.follows f
                where f.follower_id = (select auth.uid())
                  and f.followed_id = p.id
                  and f.status = 'accepted'
              )
            )
          )
        )
    )
    or exists (
      select 1 from public.channels c
      where c.avatar_path = p_object_path
        and (c.owner_id = (select auth.uid())
          or c.visibility = 'public'
          or private.is_channel_member(c.id))
    )
    or exists (
      select 1 from public.groups g
      where g.avatar_path = p_object_path
        and (g.owner_id = (select auth.uid())
          or g.visibility = 'public'
          or private.is_group_member(g.id))
    )
    or exists (
      select 1 from public.pages pg
      where pg.avatar_path = p_object_path
        and (pg.owner_id = (select auth.uid())
          or pg.visibility = 'public'
          or private.is_page_member(pg.id))
    );
$$;

create or replace function private.can_view_post_media(p_object_path text)
returns boolean
language sql
stable
security definer
set search_path = pg_catalog, pg_temp
as $$
  select
    exists (
      select 1
      from public.posts p
      left join public.profiles pr on pr.id = p.author_id
      left join public.pages pg on pg.id = p.page_id
      where p.media_path = p_object_path
        and (
          p.author_id = (select auth.uid())
          or (
            p.page_id is not null
            and (
              (pg.visibility = 'public' and p.visibility = 'public')
              or private.is_page_member(p.page_id)
            )
          )
          or (
            p.page_id is null
            and not private.is_blocked_pair(p.author_id, (select auth.uid()))
            and (
              (p.visibility = 'public' and pr.visibility = 'public')
              or (
                p.visibility = 'followers'
                and exists (
                  select 1 from public.follows f
                  where f.follower_id = (select auth.uid())
                    and f.followed_id = p.author_id
                    and f.status = 'accepted'
                )
              )
            )
          )
        )
    )
    or exists (
      select 1
      from public.channel_posts cp
      join public.channels c on c.id = cp.channel_id
      where cp.media_path = p_object_path
        and (
          c.visibility = 'public'
          or private.is_channel_member(cp.channel_id)
        )
    );
$$;
 then
      return false;
    end if;
  elsif p_bucket in ('post-media', 'story-media') then
    if pg_catalog.array_length(v_parts, 1) < 2
       or v_parts[1] <> p_owner::text
       or p_object_path ~ '(^|/)\.\.?(/|$)'
       or p_object_path ~ '[^A-Za-z0-9_./-]'
       or p_object_path !~ '[.](jpg|jpeg|png|webp|mp4)$' then
      return false;
    end if;
  else
    return false;
  end if;

  if not private.media_path_available(p_bucket, p_object_path) then
    return false;
  end if;

  return exists (
    select 1
    from storage.objects o
    where o.bucket_id = p_bucket
      and o.name = p_object_path
      and o.owner = p_owner
      and o.is_delete_marker = false
  );
end;
$$;

revoke all on function private.media_path_is_owned_and_available(text, text, uuid) from public, anon;
grant execute on function private.media_path_is_owned_and_available(text, text, uuid) to authenticated, service_role;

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
  elsif p_bucket in ('post-media', 'story-media') then
    if pg_catalog.split_part(p_object_path, '/', 1) !~ '^[0-9a-fA-F-]{36}$'
       or p_object_path ~ '(^|/)\.\.?(/|$)'
       or p_object_path ~ '[^A-Za-z0-9_./-]'
       or p_object_path !~ '[.](jpg|jpeg|png|webp|mp4)$' then
      return false;
    end if;
  else
    return false;
  end if;

  -- Never treat a delete marker as permanent cleanup. These buckets must
  -- remain private and versioning-disabled for the Storage remove() call.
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

  -- Reuse a previous durable claim after a transient Storage API failure.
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
    if exists (
      select 1 from public.profiles p where p.avatar_path = p_object_path
      union all
      select 1 from public.channels c where c.avatar_path = p_object_path
      union all
      select 1 from public.groups g where g.avatar_path = p_object_path
      union all
      select 1 from public.pages pg where pg.avatar_path = p_object_path
    ) then
      return false;
    end if;
  elsif p_bucket = 'chat-attachments' then
    if exists (select 1 from public.messages m where m.media_path = p_object_path) then
      return false;
    end if;
  elsif p_bucket = 'post-media' then
    if exists (
      select 1 from public.channel_posts cp where cp.media_path = p_object_path
      union all
      select 1 from public.posts p where p.media_path = p_object_path
    ) then
      return false;
    end if;
  elsif p_bucket = 'story-media' then
    if exists (select 1 from public.stories s where s.media_path = p_object_path) then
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

-- Profile avatar references.
alter policy profiles_insert_self on public.profiles
with check (
  id = (select auth.uid())
  and private.media_path_is_owned_and_available('avatars', avatar_path, (select auth.uid()))
);
alter policy profiles_update_self on public.profiles
with check (
  id = (select auth.uid())
  and private.media_path_is_owned_and_available('avatars', avatar_path, (select auth.uid()))
);

-- Channel, group and page avatars share the private avatars bucket.
alter policy channels_insert_owner on public.channels
with check (
  owner_id = (select auth.uid())
  and private.media_path_is_owned_and_available('avatars', avatar_path, (select auth.uid()))
);
alter policy channels_update_owner on public.channels
with check (
  owner_id = (select auth.uid())
  and private.media_path_is_owned_and_available('avatars', avatar_path, (select auth.uid()))
);

alter policy groups_insert_owner on public.groups
with check (
  owner_id = (select auth.uid())
  and private.media_path_is_owned_and_available('avatars', avatar_path, (select auth.uid()))
);
alter policy groups_update_manager on public.groups
with check (
  private.can_manage_group(id)
  and private.media_path_is_owned_and_available('avatars', avatar_path, (select auth.uid()))
);

alter policy pages_insert_owner on public.pages
with check (
  owner_id = (select auth.uid())
  and private.media_path_is_owned_and_available('avatars', avatar_path, (select auth.uid()))
);
alter policy pages_update_owner on public.pages
with check (
  owner_id = (select auth.uid())
  and private.media_path_is_owned_and_available('avatars', avatar_path, (select auth.uid()))
);

-- Chat attachment references.
alter policy messages_insert_member on public.messages
with check (
  sender_id = (select auth.uid())
  and private.is_conversation_member(conversation_id)
  and (
    media_path is null
    or (
      message_type = 'image'
      and pg_catalog.split_part(media_path, '/', 1) = conversation_id::text
      and private.media_path_is_owned_and_available('chat-attachments', media_path, (select auth.uid()))
    )
  )
);
alter policy messages_update_sender on public.messages
with check (
  sender_id = (select auth.uid())
  and private.is_conversation_member(conversation_id)
  and (
    media_path is null
    or (
      message_type = 'image'
      and pg_catalog.split_part(media_path, '/', 1) = conversation_id::text
      and private.media_path_is_owned_and_available('chat-attachments', media_path, (select auth.uid()))
    )
  )
);

-- Channel posts and regular posts share post-media.
alter policy channel_posts_insert_manager on public.channel_posts
with check (
  author_id = (select auth.uid())
  and private.can_manage_channel(channel_id)
  and private.media_path_is_owned_and_available('post-media', media_path, (select auth.uid()))
);
alter policy channel_posts_update_author_or_manager on public.channel_posts
with check (
  (
    author_id = (select auth.uid())
    or private.can_manage_channel(channel_id)
  )
  and private.media_path_is_owned_and_available('post-media', media_path, (select auth.uid()))
);

alter policy posts_insert_author_or_page_member on public.posts
with check (
  author_id = (select auth.uid())
  and ((page_id is null) or private.is_page_member(page_id))
  and private.media_path_is_owned_and_available('post-media', media_path, (select auth.uid()))
);
alter policy posts_update_author on public.posts
with check (
  author_id = (select auth.uid())
  and private.media_path_is_owned_and_available('post-media', media_path, (select auth.uid()))
);

-- Stories use their own private bucket.
alter policy stories_insert_self on public.stories
with check (
  author_id = (select auth.uid())
  and expires_at > now()
  and expires_at <= (now() + interval '7 days')
  and private.media_path_is_owned_and_available('story-media', media_path, (select auth.uid()))
);
alter policy stories_update_self on public.stories
with check (
  author_id = (select auth.uid())
  and private.media_path_is_owned_and_available('story-media', media_path, (select auth.uid()))
);

-- Existing visibility helpers were profile/post-only. Extend them so entity
-- avatars and channel-post media can be viewed according to the same visibility
-- and membership rules already used by the corresponding table SELECT policies.
create or replace function private.can_view_avatar_media(p_object_path text)
returns boolean
language sql
stable
security definer
set search_path = pg_catalog, pg_temp
as $$
  select
    exists (
      select 1 from public.profiles p
      where p.avatar_path = p_object_path
        and (
          p.id = (select auth.uid())
          or (
            not private.is_blocked_pair(p.id, (select auth.uid()))
            and (
              p.visibility = 'public'
              or exists (
                select 1 from public.follows f
                where f.follower_id = (select auth.uid())
                  and f.followed_id = p.id
                  and f.status = 'accepted'
              )
            )
          )
        )
    )
    or exists (
      select 1 from public.channels c
      where c.avatar_path = p_object_path
        and (c.owner_id = (select auth.uid())
          or c.visibility = 'public'
          or private.is_channel_member(c.id))
    )
    or exists (
      select 1 from public.groups g
      where g.avatar_path = p_object_path
        and (g.owner_id = (select auth.uid())
          or g.visibility = 'public'
          or private.is_group_member(g.id))
    )
    or exists (
      select 1 from public.pages pg
      where pg.avatar_path = p_object_path
        and (pg.owner_id = (select auth.uid())
          or pg.visibility = 'public'
          or private.is_page_member(pg.id))
    );
$$;

create or replace function private.can_view_post_media(p_object_path text)
returns boolean
language sql
stable
security definer
set search_path = pg_catalog, pg_temp
as $$
  select
    exists (
      select 1
      from public.posts p
      left join public.profiles pr on pr.id = p.author_id
      left join public.pages pg on pg.id = p.page_id
      where p.media_path = p_object_path
        and (
          p.author_id = (select auth.uid())
          or (
            p.page_id is not null
            and (
              (pg.visibility = 'public' and p.visibility = 'public')
              or private.is_page_member(p.page_id)
            )
          )
          or (
            p.page_id is null
            and not private.is_blocked_pair(p.author_id, (select auth.uid()))
            and (
              (p.visibility = 'public' and pr.visibility = 'public')
              or (
                p.visibility = 'followers'
                and exists (
                  select 1 from public.follows f
                  where f.follower_id = (select auth.uid())
                    and f.followed_id = p.author_id
                    and f.status = 'accepted'
                )
              )
            )
          )
        )
    )
    or exists (
      select 1
      from public.channel_posts cp
      join public.channels c on c.id = cp.channel_id
      where cp.media_path = p_object_path
        and (
          c.visibility = 'public'
          or private.is_channel_member(cp.channel_id)
        )
    );
$$;
 then
      return false;
    end if;
  elsif p_bucket = 'chat-attachments' then
    if p_object_path !~ '^[0-9a-fA-F-]{36}/[0-9a-fA-F-]{36}/[0-9]+[.](jpg|png|webp)$' then
      return false;
    end if;
  elsif p_bucket in ('post-media', 'story-media') then
    if pg_catalog.split_part(p_object_path, '/', 1) !~ '^[0-9a-fA-F-]{36}$'
       or p_object_path ~ '(^|/)\.\.?(/|$)'
       or p_object_path ~ '[^A-Za-z0-9_./-]'
       or p_object_path !~ '[.](jpg|jpeg|png|webp|mp4)$' then
      return false;
    end if;
  else
    return false;
  end if;

  -- Never treat a delete marker as permanent cleanup. These buckets must
  -- remain private and versioning-disabled for the Storage remove() call.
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

  -- Reuse a previous durable claim after a transient Storage API failure.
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
    if exists (
      select 1 from public.profiles p where p.avatar_path = p_object_path
      union all
      select 1 from public.channels c where c.avatar_path = p_object_path
      union all
      select 1 from public.groups g where g.avatar_path = p_object_path
      union all
      select 1 from public.pages pg where pg.avatar_path = p_object_path
    ) then
      return false;
    end if;
  elsif p_bucket = 'chat-attachments' then
    if exists (select 1 from public.messages m where m.media_path = p_object_path) then
      return false;
    end if;
  elsif p_bucket = 'post-media' then
    if exists (
      select 1 from public.channel_posts cp where cp.media_path = p_object_path
      union all
      select 1 from public.posts p where p.media_path = p_object_path
    ) then
      return false;
    end if;
  elsif p_bucket = 'story-media' then
    if exists (select 1 from public.stories s where s.media_path = p_object_path) then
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

-- Profile avatar references.
alter policy profiles_insert_self on public.profiles
with check (
  id = (select auth.uid())
  and private.media_path_is_owned_and_available('avatars', avatar_path, (select auth.uid()))
);
alter policy profiles_update_self on public.profiles
with check (
  id = (select auth.uid())
  and private.media_path_is_owned_and_available('avatars', avatar_path, (select auth.uid()))
);

-- Channel, group and page avatars share the private avatars bucket.
alter policy channels_insert_owner on public.channels
with check (
  owner_id = (select auth.uid())
  and private.media_path_is_owned_and_available('avatars', avatar_path, (select auth.uid()))
);
alter policy channels_update_owner on public.channels
with check (
  owner_id = (select auth.uid())
  and private.media_path_is_owned_and_available('avatars', avatar_path, (select auth.uid()))
);

alter policy groups_insert_owner on public.groups
with check (
  owner_id = (select auth.uid())
  and private.media_path_is_owned_and_available('avatars', avatar_path, (select auth.uid()))
);
alter policy groups_update_manager on public.groups
with check (
  private.can_manage_group(id)
  and private.media_path_is_owned_and_available('avatars', avatar_path, (select auth.uid()))
);

alter policy pages_insert_owner on public.pages
with check (
  owner_id = (select auth.uid())
  and private.media_path_is_owned_and_available('avatars', avatar_path, (select auth.uid()))
);
alter policy pages_update_owner on public.pages
with check (
  owner_id = (select auth.uid())
  and private.media_path_is_owned_and_available('avatars', avatar_path, (select auth.uid()))
);

-- Chat attachment references.
alter policy messages_insert_member on public.messages
with check (
  sender_id = (select auth.uid())
  and private.is_conversation_member(conversation_id)
  and (
    media_path is null
    or (
      message_type = 'image'
      and pg_catalog.split_part(media_path, '/', 1) = conversation_id::text
      and private.media_path_is_owned_and_available('chat-attachments', media_path, (select auth.uid()))
    )
  )
);
alter policy messages_update_sender on public.messages
with check (
  sender_id = (select auth.uid())
  and private.is_conversation_member(conversation_id)
  and (
    media_path is null
    or (
      message_type = 'image'
      and pg_catalog.split_part(media_path, '/', 1) = conversation_id::text
      and private.media_path_is_owned_and_available('chat-attachments', media_path, (select auth.uid()))
    )
  )
);

-- Channel posts and regular posts share post-media.
alter policy channel_posts_insert_manager on public.channel_posts
with check (
  author_id = (select auth.uid())
  and private.can_manage_channel(channel_id)
  and private.media_path_is_owned_and_available('post-media', media_path, (select auth.uid()))
);
alter policy channel_posts_update_author_or_manager on public.channel_posts
with check (
  (
    author_id = (select auth.uid())
    or private.can_manage_channel(channel_id)
  )
  and private.media_path_is_owned_and_available('post-media', media_path, (select auth.uid()))
);

alter policy posts_insert_author_or_page_member on public.posts
with check (
  author_id = (select auth.uid())
  and ((page_id is null) or private.is_page_member(page_id))
  and private.media_path_is_owned_and_available('post-media', media_path, (select auth.uid()))
);
alter policy posts_update_author on public.posts
with check (
  author_id = (select auth.uid())
  and private.media_path_is_owned_and_available('post-media', media_path, (select auth.uid()))
);

-- Stories use their own private bucket.
alter policy stories_insert_self on public.stories
with check (
  author_id = (select auth.uid())
  and expires_at > now()
  and expires_at <= (now() + interval '7 days')
  and private.media_path_is_owned_and_available('story-media', media_path, (select auth.uid()))
);
alter policy stories_update_self on public.stories
with check (
  author_id = (select auth.uid())
  and private.media_path_is_owned_and_available('story-media', media_path, (select auth.uid()))
);

-- Existing visibility helpers were profile/post-only. Extend them so entity
-- avatars and channel-post media can be viewed according to the same visibility
-- and membership rules already used by the corresponding table SELECT policies.
create or replace function private.can_view_avatar_media(p_object_path text)
returns boolean
language sql
stable
security definer
set search_path = pg_catalog, pg_temp
as $$
  select
    exists (
      select 1 from public.profiles p
      where p.avatar_path = p_object_path
        and (
          p.id = (select auth.uid())
          or (
            not private.is_blocked_pair(p.id, (select auth.uid()))
            and (
              p.visibility = 'public'
              or exists (
                select 1 from public.follows f
                where f.follower_id = (select auth.uid())
                  and f.followed_id = p.id
                  and f.status = 'accepted'
              )
            )
          )
        )
    )
    or exists (
      select 1 from public.channels c
      where c.avatar_path = p_object_path
        and (c.owner_id = (select auth.uid())
          or c.visibility = 'public'
          or private.is_channel_member(c.id))
    )
    or exists (
      select 1 from public.groups g
      where g.avatar_path = p_object_path
        and (g.owner_id = (select auth.uid())
          or g.visibility = 'public'
          or private.is_group_member(g.id))
    )
    or exists (
      select 1 from public.pages pg
      where pg.avatar_path = p_object_path
        and (pg.owner_id = (select auth.uid())
          or pg.visibility = 'public'
          or private.is_page_member(pg.id))
    );
$$;

create or replace function private.can_view_post_media(p_object_path text)
returns boolean
language sql
stable
security definer
set search_path = pg_catalog, pg_temp
as $$
  select
    exists (
      select 1
      from public.posts p
      left join public.profiles pr on pr.id = p.author_id
      left join public.pages pg on pg.id = p.page_id
      where p.media_path = p_object_path
        and (
          p.author_id = (select auth.uid())
          or (
            p.page_id is not null
            and (
              (pg.visibility = 'public' and p.visibility = 'public')
              or private.is_page_member(p.page_id)
            )
          )
          or (
            p.page_id is null
            and not private.is_blocked_pair(p.author_id, (select auth.uid()))
            and (
              (p.visibility = 'public' and pr.visibility = 'public')
              or (
                p.visibility = 'followers'
                and exists (
                  select 1 from public.follows f
                  where f.follower_id = (select auth.uid())
                    and f.followed_id = p.author_id
                    and f.status = 'accepted'
                )
              )
            )
          )
        )
    )
    or exists (
      select 1
      from public.channel_posts cp
      join public.channels c on c.id = cp.channel_id
      where cp.media_path = p_object_path
        and (
          c.visibility = 'public'
          or private.is_channel_member(cp.channel_id)
        )
    );
$$;
 then
      return false;
    end if;
  elsif p_bucket in ('post-media', 'story-media') then
    if pg_catalog.array_length(v_parts, 1) < 2
       or v_parts[1] <> p_owner::text
       or p_object_path ~ '(^|/)\.\.?(/|$)'
       or p_object_path ~ '[^A-Za-z0-9_./-]'
       or p_object_path !~ '[.](jpg|jpeg|png|webp|mp4)$' then
      return false;
    end if;
  else
    return false;
  end if;

  if not private.media_path_available(p_bucket, p_object_path) then
    return false;
  end if;

  return exists (
    select 1
    from storage.objects o
    where o.bucket_id = p_bucket
      and o.name = p_object_path
      and o.owner = p_owner
      and o.is_delete_marker = false
  );
end;
$$;

revoke all on function private.media_path_is_owned_and_available(text, text, uuid) from public, anon;
grant execute on function private.media_path_is_owned_and_available(text, text, uuid) to authenticated, service_role;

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
  elsif p_bucket in ('post-media', 'story-media') then
    if pg_catalog.split_part(p_object_path, '/', 1) !~ '^[0-9a-fA-F-]{36}$'
       or p_object_path ~ '(^|/)\.\.?(/|$)'
       or p_object_path ~ '[^A-Za-z0-9_./-]'
       or p_object_path !~ '[.](jpg|jpeg|png|webp|mp4)$' then
      return false;
    end if;
  else
    return false;
  end if;

  -- Never treat a delete marker as permanent cleanup. These buckets must
  -- remain private and versioning-disabled for the Storage remove() call.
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

  -- Reuse a previous durable claim after a transient Storage API failure.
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
    if exists (
      select 1 from public.profiles p where p.avatar_path = p_object_path
      union all
      select 1 from public.channels c where c.avatar_path = p_object_path
      union all
      select 1 from public.groups g where g.avatar_path = p_object_path
      union all
      select 1 from public.pages pg where pg.avatar_path = p_object_path
    ) then
      return false;
    end if;
  elsif p_bucket = 'chat-attachments' then
    if exists (select 1 from public.messages m where m.media_path = p_object_path) then
      return false;
    end if;
  elsif p_bucket = 'post-media' then
    if exists (
      select 1 from public.channel_posts cp where cp.media_path = p_object_path
      union all
      select 1 from public.posts p where p.media_path = p_object_path
    ) then
      return false;
    end if;
  elsif p_bucket = 'story-media' then
    if exists (select 1 from public.stories s where s.media_path = p_object_path) then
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

-- Profile avatar references.
alter policy profiles_insert_self on public.profiles
with check (
  id = (select auth.uid())
  and private.media_path_is_owned_and_available('avatars', avatar_path, (select auth.uid()))
);
alter policy profiles_update_self on public.profiles
with check (
  id = (select auth.uid())
  and private.media_path_is_owned_and_available('avatars', avatar_path, (select auth.uid()))
);

-- Channel, group and page avatars share the private avatars bucket.
alter policy channels_insert_owner on public.channels
with check (
  owner_id = (select auth.uid())
  and private.media_path_is_owned_and_available('avatars', avatar_path, (select auth.uid()))
);
alter policy channels_update_owner on public.channels
with check (
  owner_id = (select auth.uid())
  and private.media_path_is_owned_and_available('avatars', avatar_path, (select auth.uid()))
);

alter policy groups_insert_owner on public.groups
with check (
  owner_id = (select auth.uid())
  and private.media_path_is_owned_and_available('avatars', avatar_path, (select auth.uid()))
);
alter policy groups_update_manager on public.groups
with check (
  private.can_manage_group(id)
  and private.media_path_is_owned_and_available('avatars', avatar_path, (select auth.uid()))
);

alter policy pages_insert_owner on public.pages
with check (
  owner_id = (select auth.uid())
  and private.media_path_is_owned_and_available('avatars', avatar_path, (select auth.uid()))
);
alter policy pages_update_owner on public.pages
with check (
  owner_id = (select auth.uid())
  and private.media_path_is_owned_and_available('avatars', avatar_path, (select auth.uid()))
);

-- Chat attachment references.
alter policy messages_insert_member on public.messages
with check (
  sender_id = (select auth.uid())
  and private.is_conversation_member(conversation_id)
  and (
    media_path is null
    or (
      message_type = 'image'
      and pg_catalog.split_part(media_path, '/', 1) = conversation_id::text
      and private.media_path_is_owned_and_available('chat-attachments', media_path, (select auth.uid()))
    )
  )
);
alter policy messages_update_sender on public.messages
with check (
  sender_id = (select auth.uid())
  and private.is_conversation_member(conversation_id)
  and (
    media_path is null
    or (
      message_type = 'image'
      and pg_catalog.split_part(media_path, '/', 1) = conversation_id::text
      and private.media_path_is_owned_and_available('chat-attachments', media_path, (select auth.uid()))
    )
  )
);

-- Channel posts and regular posts share post-media.
alter policy channel_posts_insert_manager on public.channel_posts
with check (
  author_id = (select auth.uid())
  and private.can_manage_channel(channel_id)
  and private.media_path_is_owned_and_available('post-media', media_path, (select auth.uid()))
);
alter policy channel_posts_update_author_or_manager on public.channel_posts
with check (
  (
    author_id = (select auth.uid())
    or private.can_manage_channel(channel_id)
  )
  and private.media_path_is_owned_and_available('post-media', media_path, (select auth.uid()))
);

alter policy posts_insert_author_or_page_member on public.posts
with check (
  author_id = (select auth.uid())
  and ((page_id is null) or private.is_page_member(page_id))
  and private.media_path_is_owned_and_available('post-media', media_path, (select auth.uid()))
);
alter policy posts_update_author on public.posts
with check (
  author_id = (select auth.uid())
  and private.media_path_is_owned_and_available('post-media', media_path, (select auth.uid()))
);

-- Stories use their own private bucket.
alter policy stories_insert_self on public.stories
with check (
  author_id = (select auth.uid())
  and expires_at > now()
  and expires_at <= (now() + interval '7 days')
  and private.media_path_is_owned_and_available('story-media', media_path, (select auth.uid()))
);
alter policy stories_update_self on public.stories
with check (
  author_id = (select auth.uid())
  and private.media_path_is_owned_and_available('story-media', media_path, (select auth.uid()))
);

-- Existing visibility helpers were profile/post-only. Extend them so entity
-- avatars and channel-post media can be viewed according to the same visibility
-- and membership rules already used by the corresponding table SELECT policies.
create or replace function private.can_view_avatar_media(p_object_path text)
returns boolean
language sql
stable
security definer
set search_path = pg_catalog, pg_temp
as $$
  select
    exists (
      select 1 from public.profiles p
      where p.avatar_path = p_object_path
        and (
          p.id = (select auth.uid())
          or (
            not private.is_blocked_pair(p.id, (select auth.uid()))
            and (
              p.visibility = 'public'
              or exists (
                select 1 from public.follows f
                where f.follower_id = (select auth.uid())
                  and f.followed_id = p.id
                  and f.status = 'accepted'
              )
            )
          )
        )
    )
    or exists (
      select 1 from public.channels c
      where c.avatar_path = p_object_path
        and (c.owner_id = (select auth.uid())
          or c.visibility = 'public'
          or private.is_channel_member(c.id))
    )
    or exists (
      select 1 from public.groups g
      where g.avatar_path = p_object_path
        and (g.owner_id = (select auth.uid())
          or g.visibility = 'public'
          or private.is_group_member(g.id))
    )
    or exists (
      select 1 from public.pages pg
      where pg.avatar_path = p_object_path
        and (pg.owner_id = (select auth.uid())
          or pg.visibility = 'public'
          or private.is_page_member(pg.id))
    );
$$;

create or replace function private.can_view_post_media(p_object_path text)
returns boolean
language sql
stable
security definer
set search_path = pg_catalog, pg_temp
as $$
  select
    exists (
      select 1
      from public.posts p
      left join public.profiles pr on pr.id = p.author_id
      left join public.pages pg on pg.id = p.page_id
      where p.media_path = p_object_path
        and (
          p.author_id = (select auth.uid())
          or (
            p.page_id is not null
            and (
              (pg.visibility = 'public' and p.visibility = 'public')
              or private.is_page_member(p.page_id)
            )
          )
          or (
            p.page_id is null
            and not private.is_blocked_pair(p.author_id, (select auth.uid()))
            and (
              (p.visibility = 'public' and pr.visibility = 'public')
              or (
                p.visibility = 'followers'
                and exists (
                  select 1 from public.follows f
                  where f.follower_id = (select auth.uid())
                    and f.followed_id = p.author_id
                    and f.status = 'accepted'
                )
              )
            )
          )
        )
    )
    or exists (
      select 1
      from public.channel_posts cp
      join public.channels c on c.id = cp.channel_id
      where cp.media_path = p_object_path
        and (
          c.visibility = 'public'
          or private.is_channel_member(cp.channel_id)
        )
    );
$$;
