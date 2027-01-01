
DROP POLICY IF EXISTS story_media_upload_own_folder ON storage.objects;
CREATE POLICY story_media_upload_own_folder
ON storage.objects
FOR INSERT
TO authenticated
WITH CHECK (
  bucket_id = 'story-media'
  AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
  AND (
    lower(name) LIKE '%.jpg' OR
    lower(name) LIKE '%.jpeg' OR
    lower(name) LIKE '%.png' OR
    lower(name) LIKE '%.webp'
  )
  AND COALESCE(metadata->>'mimetype', '') IN ('image/jpeg', 'image/png', 'image/webp')
  AND CASE
    WHEN COALESCE(metadata->>'size', '') ~ '^[0-9]+$'
      THEN (metadata->>'size')::bigint <= 15 * 1024 * 1024
    ELSE false
  END
);

DROP POLICY IF EXISTS chat_attachments_upload_member_folder ON storage.objects;
CREATE POLICY chat_attachments_upload_member_folder
ON storage.objects
FOR INSERT
TO authenticated
WITH CHECK (
  bucket_id = 'chat-attachments'
  AND (storage.foldername(name))[1] IS NOT NULL
  AND (storage.foldername(name))[2] = (SELECT auth.uid())::text
  AND private.is_conversation_member(((storage.foldername(name))[1])::uuid)
  AND (
    lower(name) LIKE '%.jpg' OR
    lower(name) LIKE '%.jpeg' OR
    lower(name) LIKE '%.png' OR
    lower(name) LIKE '%.webp'
  )
  AND COALESCE(metadata->>'mimetype', '') IN ('image/jpeg', 'image/png', 'image/webp')
  AND CASE
    WHEN COALESCE(metadata->>'size', '') ~ '^[0-9]+$'
      THEN (metadata->>'size')::bigint <= 20 * 1024 * 1024
    ELSE false
  END
);
