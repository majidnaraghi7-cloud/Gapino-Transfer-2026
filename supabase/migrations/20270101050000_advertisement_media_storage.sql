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

drop policy if exists advertisement_media_delete_own_draft on storage.objects;
create policy advertisement_media_delete_own_draft
on storage.objects for delete to authenticated
using (
  bucket_id = 'advertisement-media'
  and (storage.foldername(name))[1] = auth.uid()::text
  and not exists (
    select 1
    from public.business_advertisements a
    where a.image_url = name
      and a.status in ('pending_review','approved')
  )
);
