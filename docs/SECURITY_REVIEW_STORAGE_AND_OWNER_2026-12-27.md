# Storage and Owner Authorization Review

Date: 2026-12-27
Scope: Read-only review of the live Supabase Storage bucket configuration, Storage object policies, and the owner-check helper. No production settings or data were changed.

## Storage buckets

All four application buckets are private:

| Bucket | Public | Max file size | Allowed content types |
|---|---:|---:|---|
| avatars | No | 5 MiB | JPEG, PNG, WebP |
| chat-attachments | No | 20 MiB | JPEG, PNG, WebP, MP4, PDF |
| post-media | No | 15 MiB | JPEG, PNG, WebP, MP4 |
| story-media | No | 15 MiB | JPEG, PNG, WebP |

## Storage policies observed

Authenticated policies exist for the `storage.objects` table covering:

- Avatar upload/read/delete, including profile visibility checks.
- Chat attachment upload/read/update/delete, including conversation membership and sender-folder checks.
- Post media upload/read/delete, including visibility checks.
- Story media upload/read/delete, including visibility checks.

The upload policies constrain path structure, MIME metadata, and maximum size. Buckets are not public, so clients should use authenticated access or appropriately scoped signed URLs.

## Owner authorization helper

The function `private.is_gapino_owner()` is a stable SECURITY DEFINER SQL function. It uses a constrained search path (`pg_catalog, pg_temp`), reads the owner record from `private.app_owner`, and compares its bound Auth user UUID to `auth.uid()` as well as the expected owner name.

This is a sound pattern at a high level, but the owner binding workflow and the table's grants must remain tightly controlled. Never authorize ownership based on editable user metadata or a client-supplied UUID alone.

## Follow-up

1. Confirm that Storage path builders in the Flutter client match these exact policies.
2. Confirm signed URL expiry and caching behavior for private media.
3. Review the complete `media-orphan-cleanup` implementation, especially tombstone/claim locking and per-bucket deletion feature flags, before enabling deletion flags.
4. Keep owner binding restricted to the verified first-time binding RPC and protect the private owner table from client roles.
5. Revisit these policies whenever a bucket or media path convention changes.

## Change control

This document records the read-only review. No Storage bucket, policy, owner record, function, test, Flutter analyze, app execution, or APK/AAB build was changed or run.
