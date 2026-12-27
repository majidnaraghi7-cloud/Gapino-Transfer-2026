# PR9 media orphan cleanup — implementation and activation gates

## What is in this branch

- `supabase/functions/media-orphan-cleanup/index.ts`: server-side scanner for the private `avatars`, `chat-attachments`, `post-media` and `story-media` buckets.
- `supabase/proposals/202612270001_media_cleanup_claims_and_reference_guards.sql`: proposed database-side claim/tombstone and RLS guard changes. **Proposal only; not applied.**
- `supabase/operations/media_orphan_cleanup_schedule.sql.example`: daily Vault/pg_cron/pg_net dry-run template.
- `supabase/config.toml`: function config with JWT gateway verification disabled because the function uses a separate high-entropy secret header. The function rejects requests without that secret.

## Safety behavior

- 30-day minimum object age.
- Strict allowlist of generated avatar/chat-image paths and owner-prefixed image/video paths for posts/stories.
- Only scans the four expected private media buckets.
- Default request mode is dry-run. A missing `dryRun` field also means dry-run.
- Deletes are disabled unless the matching server-side environment flag is exactly `true`.
- At most 50 delete attempts per invocation.
- A failed reference query, claim RPC, listing operation, or Storage deletion fails closed.
- The function returns counts only; it never returns user file paths.
- The function uses a server secret key only inside Edge Function runtime. It is not referenced by Flutter code.
- It uses Storage API `remove()`, never direct SQL deletion from `storage.objects`.
- Before deletion it calls `claim_media_cleanup_path`. The proposed RPC takes a transaction advisory lock, verifies the bucket is private and versioning is DISABLED, confirms the object is old and unreferenced, and creates a durable tombstone. Profile/message RLS checks use the same lock and reject new references to claimed objects. If Storage deletion fails, the tombstone remains and the next run can retry.

## Live project facts checked read-only on 2026-12-27

- All four current media buckets are private: `avatars`, `chat-attachments`, `post-media`, and `story-media`.
- All four report `versioning_status = 'DISABLED'`; this matters because a versioned-bucket delete can create a marker while retaining prior bytes.
- The `supabase_vault` extension is installed.
- `pg_cron` and `pg_net` are not installed.
- Only the existing `owner-bind` Edge Function is deployed; this cleanup function is not deployed.
- The live schema contains media references in `profiles`, `channels`, `groups`, `pages`, `messages`, `channel_posts`, `posts`, and `stories`. The proposal maps these to all four buckets and adds matching INSERT/UPDATE guards using the same cleanup lock.
- The repository does not contain the complete 26-migration Supabase history. The SQL proposal must be reconciled with the full migration history before it is applied.

## Required activation sequence

1. Recover and review the complete Supabase migration history. Reconcile the proposal with existing policies, helper functions, grants and naming.
2. Apply the approved SQL through the project's reviewed migration process. Do not execute this proposal directly from GitHub.
3. Deploy the Edge Function with `MEDIA_CLEANUP_SECRET` set to a random secret of at least 32 characters. Keep both deletion flags false initially:
   - `MEDIA_CLEANUP_AVATAR_DELETE_ENABLED=false`
   - `MEDIA_CLEANUP_CHAT_DELETE_ENABLED=false`
   - `MEDIA_CLEANUP_POST_DELETE_ENABLED=false`
   - `MEDIA_CLEANUP_STORY_DELETE_ENABLED=false`
4. Enable `pg_cron` and `pg_net` after confirming plan availability. Store the same cleanup secret in Vault. Use the supplied SQL example to schedule a daily dry-run.
5. Inspect several dry-run reports and confirm expected retention, reference counts and scan truncation behavior.
6. Only after the database guards and dry-run are verified, enable avatar deletion. Keep chat deletion disabled until message INSERT and UPDATE guards have been confirmed against the real schema.
7. Enable chat deletion only after its policies are validated. Keep the 30-day retention and 50-attempt daily cap initially.
8. Monitor function and cron failures. A durable claim intentionally remains after a failed deletion so that a later run can retry without allowing the path to be referenced again.

## Not done

No live migration, function deployment, secret creation, extension enablement, cron scheduling, object deletion, test, Flutter analysis, app execution, CI dispatch, build, merge or release was performed. The live checks in this runbook were read-only.

## Additional live policy findings

- The live schema has four private media buckets, not only the two currently used by the Flutter profile/chat UI: `avatars`, `chat-attachments`, `post-media`, and `story-media`.
- All four buckets report `versioning_status='DISABLED'`. A read-only count query found zero object rows and zero delete markers in all four buckets at the audit time.
- The complete reference map is: avatars → profiles/channels/groups/pages; chat attachments → messages; post media → channel_posts/posts; story media → stories.
- Two live visibility helpers are narrower than their reference tables: `private.can_view_avatar_media` currently recognizes profile avatars only, and `private.can_view_post_media` currently recognizes regular posts only. The proposal extends them to channel/group/page avatars and channel-post media using the corresponding visibility/member rules.
- The scanner now checks every mapped reference table before considering a candidate. The claim RPC also rechecks all references while holding the same advisory lock used by the proposed RLS guards.
