-- Isolated private media storage for business advertisements.
-- Extend the existing collision/cleanup-claim guard to recognize this new bucket.
-- Keep the same lock and claim semantics used by the existing private media buckets.
create or replace function private.media_path_available(p_bucket text, p_object_path text)
returns boolean
language plpgsql
security definer
set search_path to ''
as $function$
begin
  if p_object_path is null then
    return true;
  end if;

  if p_bucket not in ('avatars', 'chat-attachments', 'post-media', 'story-media', 'advertisement-media') then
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
$function$;

-- This migration is intentionally not applied to the connected production project.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'advertisement-media',
  'advertisement-media',
  false,
  10485760,
  array['image/jpeg','image/png','image/webp']::text[]
)
on conflict (id) do update set
  public = false,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists advertisement_media_upload_own_folder on storage.objects;
create policy advertisement_media_upload_own_folder
on storage.objects for insert to authenticated
with check (
  bucket_id = 'advertisement-media'
  and (storage.foldername(name))[1] = auth.uid()::text
  and name ~* ('^' || auth.uid()::text || '/ad_[0-9]+[.](jpg|png|webp)$')
  and coalesce(metadata ->> 'mimetype','') in ('image/jpeg','image/png','image/webp')
  and case
    when coalesce(metadata ->> 'size','') ~ '^[0-9]+$'
      then (metadata ->> 'size')::bigint between 1 and 10485760
    else false
  end
  and private.media_path_available('advertisement-media', name)
);

drop policy if exists advertisement_media_read_scoped on storage.objects;
create policy advertisement_media_read_scoped
on storage.objects for select to authenticated
using (
  bucket_id = 'advertisement-media'
  and (
    (storage.foldername(name))[1] = auth.uid()::text
    or private.is_gapino_moderator()
    or exists (
      select 1
      from public.business_advertisements a
      join public.advertisement_campaigns campaign
        on campaign.advertisement_id = a.id
      where a.image_url = name
        and a.status = 'approved'
        and campaign.status = 'active'
        and campaign.starts_at <= now()
        and campaign.ends_at > now()
        and (a.starts_at is null or a.starts_at <= now())
        and (a.ends_at is null or a.ends_at > now())
    )
  )
);

-- Never allow deletion while any advertisement row references the object.
-- Draft references matter too: deleting their image would leave a broken draft.
-- Unreferenced uploads can be reclaimed later by the guarded orphan-cleanup job.
drop policy if exists advertisement_media_delete_own_draft on storage.objects;
create policy advertisement_media_delete_own_draft
on storage.objects for delete to authenticated
using (
  bucket_id = 'advertisement-media'
  and (storage.foldername(name))[1] = auth.uid()::text
  -- Serialize deletion with the ad-row trigger using the same advisory lock.
  and private.media_path_available('advertisement-media', name)
  and not exists (
    select 1
    from public.business_advertisements a
    where a.image_url = name
  )
);


-- Keep the existing ownership helper aligned with the dedicated ad-media path.
create or replace function private.media_path_is_owned_and_available(
  p_bucket text,
  p_object_path text,
  p_owner uuid
)
returns boolean
language plpgsql
security definer
set search_path to ''
as $function$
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
       or v_parts[2] !~* '^[A-Za-z0-9_-][A-Za-z0-9._-]*[.](jpg|jpeg|png|webp)$' then
      return false;
    end if;
  elsif p_bucket = 'advertisement-media' then
    if pg_catalog.array_length(v_parts, 1) <> 2
       or v_parts[1] <> p_owner::text
       or v_parts[2] !~* '^ad_[0-9]+[.](jpg|png|webp)$' then
      return false;
    end if;
  elsif p_bucket in ('post-media', 'story-media') then
    if pg_catalog.array_length(v_parts, 1) < 2
       or v_parts[1] <> p_owner::text
       or p_object_path ~ '(^|/)\.\.?(/|$)'
       or p_object_path ~ '[^A-Za-z0-9_./-]'
       or p_object_path !~* '[.](jpg|jpeg|png|webp|mp4)$' then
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
$function$;

-- The durable cleanup claim must reject every ad image still referenced by an ad,
-- regardless of moderation or campaign status.
create or replace function public.claim_media_cleanup_path(
  p_bucket text,
  p_object_path text,
  p_older_than timestamp with time zone
)
returns boolean
language plpgsql
security definer
set search_path to ''
as $function$
begin
  if p_bucket = 'avatars' then
    if p_object_path !~* '^[0-9a-fA-F-]{36}/[A-Za-z0-9_-][A-Za-z0-9._-]*[.](jpg|jpeg|png|webp)$' then
      return false;
    end if;
  elsif p_bucket = 'chat-attachments' then
    if p_object_path !~ '^[0-9a-fA-F-]{36}/[0-9a-fA-F-]{36}/[0-9]+[.](jpg|png|webp)$' then
      return false;
    end if;
  elsif p_bucket = 'advertisement-media' then
    if p_object_path !~* '^[0-9a-fA-F-]{36}/ad_[0-9]+[.](jpg|png|webp)$' then
      return false;
    end if;
  elsif p_bucket in ('post-media', 'story-media') then
    if pg_catalog.split_part(p_object_path, '/', 1) !~ '^[0-9a-fA-F-]{36}$'
       or p_object_path ~ '(^|/)\.\.?(/|$)'
       or p_object_path ~ '[^A-Za-z0-9_./-]'
       or p_object_path !~* '[.](jpg|jpeg|png|webp|mp4)$' then
      return false;
    end if;
  else
    return false;
  end if;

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
  elsif p_bucket = 'advertisement-media' then
    if exists (
      select 1
      from public.business_advertisements a
      where a.image_url = p_object_path
    ) then
      return false;
    end if;
  end if;

  insert into private.media_cleanup_claims(bucket_id, object_path)
  values (p_bucket, p_object_path)
  on conflict (bucket_id, object_path) do nothing;

  return true;
end;
$function$;


-- The existing column check accepted only HTTPS URLs. Allow the exact private
-- object-key format for an image stored in the new owner-scoped bucket.
alter table public.business_advertisements
  drop constraint if exists business_advertisements_image_url_https_chk;

alter table public.business_advertisements
  add constraint business_advertisements_image_url_https_chk
  check (
    image_url is null
    or (
      image_url !~ '[[:space:]]'
      and (
        image_url ~* '^https://'
        or image_url ~* (
          '^' || owner_id::text || '/ad_[0-9]+[.](jpg|png|webp)$'
        )
      )
    )
  );


-- Validate private image references on the advertisement row itself.
-- This closes the race between cleanup claiming an orphan and a later ad
-- insert/update reusing that same object key. The helper takes the same
-- advisory lock as the cleanup claim and verifies owner, object existence,
-- and absence of a durable cleanup claim.
create or replace function private.enforce_advertisement_image_storage_reference()
returns trigger
language plpgsql
set search_path to ''
as $function$
begin
  if new.image_url is null or new.image_url ~* '^https://' then
    return new;
  end if;

  if not private.media_path_is_owned_and_available(
    'advertisement-media',
    new.image_url,
    new.owner_id
  ) then
    raise exception 'Advertisement image must be an existing, unclaimed object owned by the advertisement owner'
      using errcode = '23514';
  end if;

  return new;
end;
$function$;

revoke all on function private.enforce_advertisement_image_storage_reference() from public;

drop trigger if exists business_advertisements_validate_private_image on public.business_advertisements;
create trigger business_advertisements_validate_private_image
before insert or update of image_url, owner_id
on public.business_advertisements
for each row
execute function private.enforce_advertisement_image_storage_reference();


-- A new advertisement cannot enter moderation without a real image reference.
-- Existing legacy rows are not rewritten; this guard applies only when a row is
-- newly submitted for moderation or inserted directly in that state.
create or replace function private.require_advertisement_image_before_review()
returns trigger
language plpgsql
set search_path to ''
as $function$
begin
  if new.status = 'pending_review'
     and nullif(pg_catalog.btrim(new.image_url), '') is null then
    raise exception 'An advertisement image is required before moderation'
      using errcode = '23514';
  end if;
  return new;
end;
$function$;

revoke all on function private.require_advertisement_image_before_review() from public;

drop trigger if exists business_advertisements_require_image_for_review
  on public.business_advertisements;
create trigger business_advertisements_require_image_for_review
before insert or update of status, image_url
on public.business_advertisements
for each row
execute function private.require_advertisement_image_before_review();
