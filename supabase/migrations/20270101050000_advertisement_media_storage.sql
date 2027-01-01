-- Isolated private media storage for business advertisements.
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
      where a.image_url = name
        and a.status = 'approved'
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
