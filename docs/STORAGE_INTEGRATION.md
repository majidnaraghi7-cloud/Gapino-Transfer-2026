# Gapino Storage Integration Plan

## Current verified backend state

The Supabase project contains four private Storage buckets:

| Bucket | Maximum object size | Allowed content types |
| --- | ---: | --- |
| `avatars` | 5 MiB | JPEG, PNG, WebP |
| `post-media` | 15 MiB | JPEG, PNG, WebP, MP4 |
| `story-media` | 15 MiB | JPEG, PNG, WebP, MP4 |
| `chat-attachments` | 20 MiB | JPEG, PNG, WebP, MP4, PDF |

Storage object policies currently scope avatar, post-media, and story-media uploads/reads/deletes to the authenticated user's first path folder. Chat attachments require conversation membership; the path convention is `<conversation_id>/<user_id>/<file_name>`.

All buckets are private. Do not change them to public as a shortcut for rendering media.

## Authentication boundary — do not bypass

The current Flutter `ApiService` authenticates against the custom `API_BASE_URL` service and stores that service's bearer token. That token is **not automatically a Supabase Auth access token**.

Supabase Storage RLS evaluates the Supabase Auth identity in the request JWT. Therefore:

- Never pass the custom API token to Supabase Storage as though it were a Supabase JWT.
- Never put a Supabase `service_role` or secret key in Flutter, GitHub Actions artifacts, or any other client-distributed file.
- Do not add a client-side policy bypass or make private buckets public to work around the identity mismatch.
- Before Storage is called from Flutter, establish one supported identity path:
  1. Use Supabase Auth as the app's authentication authority and ensure the resulting `auth.users.id` is the same identity used by Gapino's profile rows; or
  2. Keep the existing trusted backend as the authority and implement a server-side, verified identity bridge that issues/maintains a valid Supabase Auth session. Any administrative key must remain server-side.
- Do not assume that a custom backend user ID equals `auth.users.id`; verify the identity mapping before relying on it.

## Object path conventions

Use opaque, unique filenames and retain the bucket and object path in database records. Do not store permanent public URLs.

- Avatar: `<user_id>/<unique_file_name>`
- Post media: `<user_id>/<post_id>/<unique_file_name>`
- Story media: `<user_id>/<story_id>/<unique_file_name>`
- Chat attachment: `<conversation_id>/<user_id>/<unique_file_name>`

The first three conventions match the current owner-folder policies. The chat convention matches the current conversation-membership policy.

## Flutter integration contract

Once the authentication boundary is resolved:

1. Initialize `supabase_flutter` with the project URL and a publishable key supplied at build time. These are client credentials; never use a secret/service-role key.
2. Require a non-null, valid Supabase Auth session before any Storage operation.
3. Validate file size and MIME type in the UI for clear feedback, while treating bucket restrictions and Storage RLS as the authoritative server-side controls.
4. Upload to the correct private bucket using the conventions above. Use unique names; do not enable overwrite/upsert unless the corresponding Storage UPDATE and SELECT policies are deliberately reviewed.
5. Store only `bucket_id` and `object_path` in the relevant database row.
6. Request short-lived signed URLs only after the caller has been authorized to view the associated post, story, avatar, or conversation attachment. A signed URL is a bearer link until it expires; do not log it or persist it as a permanent media URL.
7. Delete an object only after confirming the caller owns it or has the appropriate content-management permission. Handle database-row and object deletion ordering so failed operations do not leave inaccessible orphan records.

## Access-control follow-up

The current post/story media SELECT policies are owner-folder-only. They do not yet allow followers or other viewers to retrieve media from content they are permitted to see. Do not broaden those policies until the authorization rules are designed against the existing `posts`, `stories`, `profiles`, follow, block, page-membership, and conversation-membership data.

For signed URLs, authorization is checked when the URL is created. Keep expiry short and understand that an issued URL cannot be individually revoked; deleting or moving the object invalidates that object's signed links.

## Verification hold

The project owner has explicitly deferred app execution, Flutter analysis, tests, and APK builds. This document records the implementation contract only. Do not run those checks or claim end-to-end upload/download functionality until that hold is lifted.
