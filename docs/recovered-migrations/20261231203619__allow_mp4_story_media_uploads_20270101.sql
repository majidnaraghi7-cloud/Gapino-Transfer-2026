
ALTER POLICY story_media_upload_own_folder
ON storage.objects
WITH CHECK (
  bucket_id = 'story-media'
  AND (storage.foldername(name))[1] = auth.uid()::text
  AND name !~ '(^|/)\\.\\.?(/|$)'
  AND name !~ '[^A-Za-z0-9_./-]'
  AND name ~* '[.](jpg|png|webp|mp4)$'
  AND COALESCE(metadata ->> 'mimetype', '') = ANY (
    ARRAY['image/jpeg', 'image/png', 'image/webp', 'video/mp4']
  )
  AND CASE
    WHEN COALESCE(metadata ->> 'size', '') ~ '^[0-9]+$'
      THEN (metadata ->> 'size')::bigint <= 15 * 1024 * 1024
    ELSE false
  END
  AND private.media_path_available('story-media', name)
);
