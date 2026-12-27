-- Applied live as migration 20261227124120.
GRANT USAGE ON SCHEMA private TO authenticated;
GRANT EXECUTE ON FUNCTION private.media_path_available(text,text) TO authenticated;

ALTER POLICY avatars_upload_own_folder ON storage.objects
WITH CHECK (
  bucket_id='avatars'
  AND (storage.foldername(name))[1]=auth.uid()::text
  AND name ~* ('^' || auth.uid()::text || '/avatar_[0-9]+[.](jpg|png|webp)$')
  AND COALESCE(metadata ->> 'mimetype','') = ANY (ARRAY['image/jpeg','image/png','image/webp'])
  AND CASE WHEN COALESCE(metadata ->> 'size','') ~ '^[0-9]+$'
    THEN (metadata ->> 'size')::bigint <= 5*1024*1024 ELSE false END
  AND private.media_path_available('avatars',name)
);

ALTER POLICY chat_attachments_upload_member_folder ON storage.objects
WITH CHECK (
  bucket_id='chat-attachments'
  AND (storage.foldername(name))[1] IS NOT NULL
  AND (storage.foldername(name))[2]=auth.uid()::text
  AND private.is_conversation_member(((storage.foldername(name))[1])::uuid)
  AND name ~* '^[0-9a-fA-F-]{36}/[0-9a-fA-F-]{36}/[0-9]+[.](jpg|png|webp)$'
  AND COALESCE(metadata ->> 'mimetype','') = ANY (ARRAY['image/jpeg','image/png','image/webp'])
  AND CASE WHEN COALESCE(metadata ->> 'size','') ~ '^[0-9]+$'
    THEN (metadata ->> 'size')::bigint <= 20*1024*1024 ELSE false END
  AND private.media_path_available('chat-attachments',name)
);

CREATE POLICY chat_attachments_update_sender ON storage.objects
FOR UPDATE TO authenticated
USING (
  bucket_id='chat-attachments'
  AND (storage.foldername(name))[1] IS NOT NULL
  AND (storage.foldername(name))[2]=auth.uid()::text
  AND private.is_conversation_member(((storage.foldername(name))[1])::uuid)
  AND private.media_path_available('chat-attachments',name)
)
WITH CHECK (
  bucket_id='chat-attachments'
  AND (storage.foldername(name))[1] IS NOT NULL
  AND (storage.foldername(name))[2]=auth.uid()::text
  AND private.is_conversation_member(((storage.foldername(name))[1])::uuid)
  AND name ~* '^[0-9a-fA-F-]{36}/[0-9a-fA-F-]{36}/[0-9]+[.](jpg|png|webp)$'
  AND COALESCE(metadata ->> 'mimetype','') = ANY (ARRAY['image/jpeg','image/png','image/webp'])
  AND CASE WHEN COALESCE(metadata ->> 'size','') ~ '^[0-9]+$'
    THEN (metadata ->> 'size')::bigint <= 20*1024*1024 ELSE false END
  AND private.media_path_available('chat-attachments',name)
);

ALTER POLICY post_media_upload_own_folder ON storage.objects
WITH CHECK (
  bucket_id='post-media'
  AND (storage.foldername(name))[1]=auth.uid()::text
  AND name !~ '(^|/)\.\.?(/|$)'
  AND name !~ '[^A-Za-z0-9_./-]'
  AND name ~* '[.](jpg|jpeg|png|webp|mp4)$'
  AND COALESCE(metadata ->> 'mimetype','') = ANY (ARRAY['image/jpeg','image/png','image/webp','video/mp4'])
  AND CASE WHEN COALESCE(metadata ->> 'size','') ~ '^[0-9]+$'
    THEN (metadata ->> 'size')::bigint <= 15*1024*1024 ELSE false END
  AND private.media_path_available('post-media',name)
);

ALTER POLICY story_media_upload_own_folder ON storage.objects
WITH CHECK (
  bucket_id='story-media'
  AND (storage.foldername(name))[1]=auth.uid()::text
  AND name !~ '(^|/)\.\.?(/|$)'
  AND name !~ '[^A-Za-z0-9_./-]'
  AND name ~* '[.](jpg|jpeg|png|webp)$'
  AND COALESCE(metadata ->> 'mimetype','') = ANY (ARRAY['image/jpeg','image/png','image/webp'])
  AND CASE WHEN COALESCE(metadata ->> 'size','') ~ '^[0-9]+$'
    THEN (metadata ->> 'size')::bigint <= 15*1024*1024 ELSE false END
  AND private.media_path_available('story-media',name)
);
