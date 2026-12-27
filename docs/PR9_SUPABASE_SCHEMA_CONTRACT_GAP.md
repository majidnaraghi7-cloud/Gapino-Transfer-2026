# PR9 Supabase service/schema contract gap

## Why this gate exists

The repository does not contain a complete, replayable Supabase schema for the active Flutter services. The presence of `backend/database/schema.sql` must not be mistaken for the Supabase project's live schema.

`backend/README.md` describes that SQL file as the PostgreSQL schema for the separate PHP REST API foundation and instructs operators to apply it to the PHP backend database. The SQL defines a legacy `users` identity model and legacy report/message columns. It does not define the Supabase Auth-backed tables and RPCs used by the current Flutter client.

## Active Flutter service contract observed in source

- **Messaging:** `profiles`, `blocks`, `conversations`, `conversation_members`, `messages`.
- **Account:** `profiles`, `reports`, `notifications`.
- **Wallet:** `wallet_accounts`, `gold_transactions`, `store_items`, `coin_packages`, `gold_subscriptions`.
- **Wallet RPCs:** `purchase_store_item`, `claim_reward`, `transfer_wallet_coins`.
- **Storage buckets:** `avatars`, `chat-attachments`.

These names and fields are client expectations, not proof that the live Supabase project has matching definitions, grants, RLS policies, indexes, constraints or RPC signatures.

## Concrete mismatch warning

The legacy PHP `backend/database/schema.sql` defines `reports` using `reporter_id`, `target_user_id`, `message_id`, `reason`, `status`, and `created_at`. The current Supabase account service writes `reporter_id`, `target_type`, `target_id`, `reason`, and `details`. This is not a valid basis for changing either schema: they are different backend contracts and must remain separate until the Supabase migration history is inspected.

The mirrored SQL also does not define the wallet tables or RPCs listed above. The legacy PHP messages table has a sender/client-message unique index, but that does not prove that the Supabase messages table has the same index or replay semantics.

## Required read-only reconciliation before integration testing

1. Obtain the complete Supabase migration history and exact SQL bodies for the target project.
2. Compare each active service query, selected column, insert/update payload, RPC parameter and storage bucket with that authoritative schema.
3. Verify RLS policies and grants for every exposed table and Storage bucket; check that each write has both row ownership and immutable identity constraints.
4. Verify wallet RPCs are transactionally safe, authorize the caller from `auth.uid()`, bind request IDs to the complete payload, and return stable replay results.
5. Verify the Supabase message idempotency unique constraint and same-payload replay behavior before implementing offline retry.
6. Keep the PHP/JWT database contract separate. Do not copy PHP SQL into Supabase or assume that a Supabase migration can be applied to the PHP database.
7. Only after schema reconciliation, prepare isolated test-account coverage. Live changes remain separately gated.

## Current boundary

This document records a source-to-schema gap only. No Supabase project was queried or changed in this pass. No migration was applied, no SQL was executed, and no tests, Flutter analysis, CI dispatch, build, deployment or merge was performed.


## Migration and Storage policy audit — 2026-12-27

A repository-only audit of the current PR9 head found the following:

- The only SQL files under the repository's migration/schema paths are the two dated files under `backend/database/migrations/` and the legacy PHP schema at `backend/database/schema.sql`. There is no complete, ordered Supabase migration directory in this repository snapshot.
- The two dated migration files reference Supabase-private objects (`private.gold_plan_price_history`, `private.app_owner`), but their presence alone does not establish a replayable baseline or prove that every prerequisite object and grant exists on a clean database.
- `202612270001_enable_rls_gold_plan_price_history.sql` enables RLS and documents a previously inspected grant/function posture. The accompanying release-readiness record describes that as read-only inspection. This is not a substitute for preserving the full authoritative migration history and rechecking the preconditions on an isolated database before replay.
- `202612270002_protect_owner_identity.sql` prevents UPDATE changes to `owner_uuid` and `owner_name`. It does not, by itself, prove protection against deleting/recreating the owner row, changing a separate Auth binding field, or unauthorized changes through other privileged routines. Those cases require the actual table definition, all write paths, and authorization review.
- No versioned SQL policy definitions for the `avatars` or `chat-attachments` Storage buckets were found. The private-bucket and conversation-membership controls remain unverified from repository source.
- The legacy PHP schema is explicitly applied to the separate PHP API database (see `backend/README.md`); it must not be used as a Supabase migration baseline.

### Required disposition

1. Preserve the two branch-only migrations, but do not claim they form a complete Supabase migration set.
2. Before applying or replaying either migration, reconcile its dependencies against the authoritative Supabase migration history and an isolated database.
3. Extend owner protection only after confirming the full `private.app_owner` definition, canonical Auth binding field, allowed maintenance path, and delete/recreate requirements.
4. Obtain and version the exact Storage bucket policies, including upload/upsert/read/delete and conversation-membership checks, before declaring media authorization complete.
5. Keep these items as release blockers until evidenced. No live Supabase query or mutation, SQL execution, test, analysis, build, CI dispatch, deployment, or merge was performed as part of this repository-only audit.

## Live Storage policy audit update — 2026-12-27

This addendum supersedes the earlier statement that Storage policies had not yet been inspected.

A read-only inspection of the configured Supabase project confirmed both `avatars` and `chat-attachments` are private buckets and found the following active `storage.objects` policies:

- `avatars_upload_own_folder`: INSERT restricted to the authenticated user's first path segment.
- `avatars_read_own_folder` and `avatars_read_visible_profile`: SELECT restricted to the owner's folder or the profile visibility helper.
- `avatars_delete_own_folder`: DELETE restricted to the authenticated user's first path segment.
- `chat_attachments_upload_member_folder`: INSERT checks conversation membership, sender path segment, extension, MIME and the 20 MiB limit.
- `chat_attachments_read_members`: SELECT checks `private.is_conversation_member(conversation_id)`.
- `chat_attachments_delete_sender`: DELETE checks sender ownership and current conversation membership.

The live helper definitions were also inspected. `private.is_conversation_member(uuid)` checks caller membership and conversation block/group conditions. `private.can_view_avatar_media(text)` checks that the path is the profile's currently referenced avatar and applies visibility/follow/block rules.

Both buckets are private. The avatar bucket limit is 5 MiB with JPEG/PNG/WebP; the chat bucket limit is 20 MiB and allows JPEG/PNG/WebP plus additional file types that the current UI does not expose.

These results establish that the current live Storage policy layer contains the expected core ownership and membership checks. They do not prove runtime behavior for every SDK operation, nor do they make client checks an authorization boundary. No live policy or bucket was changed.

The repository still lacks the complete 26-migration Supabase history. The live inspection is evidence about current production state, not a replayable migration source.

## Full live media inventory correction — read-only audit 2026-12-27

The earlier two-bucket list described only the Flutter media service. A broader read-only inventory of the live public schema and Storage policies found four private media buckets and eight reference tables:

| Bucket | Public references |
|---|---|
| `avatars` | `profiles.avatar_path`, `channels.avatar_path`, `groups.avatar_path`, `pages.avatar_path` |
| `chat-attachments` | `messages.media_path` |
| `post-media` | `channel_posts.media_path`, `posts.media_path` |
| `story-media` | `stories.media_path` |

All four buckets currently report `public=false` and `versioning_status='DISABLED'`. A read-only count query found zero object rows and zero delete markers in these four buckets at the time of this audit.

The existing live `private.can_view_avatar_media(text)` helper only resolves `profiles.avatar_path`; it does not account for channel, group or page avatar references. The existing `private.can_view_post_media(text)` helper only resolves `posts.media_path`; it does not account for `channel_posts.media_path`. The branch-only SQL proposal extends these helpers to the corresponding entity visibility/member checks and adds reference guards for all eight tables.

The orphan scanner and claim RPC now cover all four buckets and their complete reference mapping. The proposal is still not applied. The complete 26-migration live history is not present in the repository, so the SQL must be reconciled before use. The Edge Function remains undeployed, all deletion flags remain unset/off, and no cron schedule exists.


## Flutter media-flow source review — 2026-12-27

The branch's Flutter client already wires profile image selection/update and chat image sending. `image_picker` is declared in `pubspec.yaml`; profile editing uses the avatar service and chat uses the chat-attachment service plus image-message insertion. The profile editing flow has now gained account-session guards around asynchronous image selection, upload, preview, and save callbacks.

This source-level finding does not replace the live Storage authorization audit above. Runtime tests and Android dependency/plugin verification have not been performed. The live visibility-helper gaps and missing migration history remain separate release blockers.


## Wallet RPC source audit — 2026-12-27

A direct read of `lib/services/supabase_wallet_service.dart` confirms the three mutating RPC calls and their parameter names: `purchase_store_item(p_item_id, p_request_id)`, `claim_reward(p_reward_key, p_request_id)`, and `transfer_wallet_coins(p_recipient_id, p_amount, p_request_id)`. The client generates a fresh random request UUID inside each method invocation. Therefore a second invocation after a timeout does not reuse the original request ID; client code alone does not provide retry idempotency. Post-RPC account checks prevent stale UI results but cannot roll back a server mutation already committed.

The exact RPC bodies, uniqueness constraints, ledger transactionality, row-locking strategy, caller authorization, reward uniqueness, transfer concurrency, and payment receipt verification are not available in the repository's complete Supabase migration history. Treat all as unverified release gates. See `docs/PR9_WALLET_LEDGER_AND_PURCHASE_IDEMPOTENCY_CONTRACT.md`. No wallet RPC or live balance was queried or changed in this source-only pass.


## Reporting and moderation security source audit — 2026-12-27

The current `SupabaseAccountService.submitReport` inserts `reporter_id` supplied by the Flutter client together with `target_type`, `target_id`, `reason` and `details`. The client checks a six-value target-type allowlist and basic text lengths, but those checks are bypassable by a modified client. The database must derive reporter identity from `auth.uid()` or enforce an immutable reporter binding, validate target authorization, and prevent ordinary users and reported users from reading private report data. Moderator roles and decisions must be server-controlled and audited.

Added `docs/PR9_REPORTING_AND_MODERATION_SECURITY_CONTRACT.md`. The exact Supabase reports table, RLS/grants, target visibility helpers, moderator role model and audit trail are not mirrored in the repository. The legacy PHP reports schema is not a valid substitute. No report rows or live policies were queried or changed in this source-only pass.
