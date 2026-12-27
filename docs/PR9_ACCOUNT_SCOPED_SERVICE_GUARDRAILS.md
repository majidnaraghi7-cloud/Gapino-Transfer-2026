# PR9 Account-Scoped Service Guardrails

## Scope

This change is limited to the PR9 branch. It does not modify live Supabase configuration, schema, policies, or data.

## Source corrections

- Reconstructed `lib/services/supabase_account_service.dart` after discovering a truncated username-validation expression and a duplicated trailing fragment in the committed source.
- Restored the complete username validation rule: 3–24 lowercase ASCII letters, digits, or underscores.
- Added account snapshots and post-await identity checks to profile reads/writes, profile provisioning, reports, notification reads, and notification-read updates.
- Added the same account-boundary checks to wallet reads and RPC mutations in `supabase_wallet_service.dart`.
- Added account-boundary checks around avatar/chat image uploads and signed chat-image URL creation in `supabase_media_service.dart`.

## Security interpretation

These client-side checks prevent stale results from being returned to a screen after the authenticated identity changes. They are defense-in-depth only. Supabase Auth, row-level security, storage policies, and server-side authorization remain the actual security boundary.

A mutation may already have reached the server before a client detects an account switch. The post-await check prevents the old operation's result from being presented as belonging to the new account; it cannot roll back a server-side operation. Idempotency and transactional guarantees must be enforced server-side.

## Verification status

- Source files were read back from the PR branch after commit.
- The repaired account service no longer contains the truncated regular expression or the duplicated trailing block.
- Wallet and media services contain the account identity checks.
- No Flutter analyze, tests, app execution, CI dispatch, APK/AAB build, or live Supabase operation was run. Those remain gated pending explicit user authorization.

## Nested route boundary

- `lib/main.dart` now wraps nested route content in an account-session boundary.
- The boundary captures the authenticated UUID when the route opens, listens for Auth state transitions, and replaces the route content with an account-changed notice when the UUID differs.
- This prevents already-loaded profile, notification, wallet-history, and store screens from remaining interactive under a different signed-in account. Messages retain their additional page/service-level checks.
- The boundary is client-side presentation protection; it does not replace server-side RLS or authorization.

## Further account-switch fixes

- `SupabaseAccountService.ensureProfile` now requires the verified `expectedUserId`; profile provisioning refuses to run if the active account differs and checks again after the database request.
- `SupabaseAuthService.verifyPhoneOtp` binds profile provisioning to the exact user returned by OTP verification. If the account changes during provisioning, it will not sign out the newly active different account. It only attempts sign-out if the current account is still the just-verified user.
- `SupabaseMessagingService.findPublicProfileByUsername` now requires the captured expected account and rejects stale lookup results. `MessagesPage` passes its captured owner UUID.
- Direct-conversation cleanup after a failed membership insert is attempted only while the original creator account is still active; cleanup errors no longer mask the original insert failure. This is still not transactional. A server-side RPC remains the correct solution to eliminate orphan conversation rows.
- These source changes were statically read back from the PR branch. No tests, analysis, build, app execution, CI dispatch or live Supabase action was run.


## Mutation acknowledgement hardening

- Profile edits and avatar metadata updates now request the updated profile `id` and require exactly one returned row (`select('id').single()`). A zero-row update can no longer be silently presented as a successful profile save.
- The client still cannot prove that a Storage upload and profile metadata update are one atomic operation. If metadata update fails after an avatar upload, an unreferenced private object may remain; safe cleanup depends on the actual bucket delete policy and is not attempted speculatively.
- No database schema, Storage policy, live data, or runtime behavior was changed outside this branch. No tests, analysis, app execution, CI dispatch, or build was run.


## OTP failure-path preservation

- If profile provisioning fails after phone OTP verification, cleanup sign-out is still attempted only when the verified user remains the active session.
- A sign-out cleanup exception is now swallowed so it cannot mask the original profile-provisioning/authentication failure; the original error and stack trace are rethrown.
- This is a client-side error-path improvement only. Session revocation and server-side authorization still require independent verification.

- Notification mark-read now also requires one returned row after filtering by both notification ID and authenticated user ID, preventing a zero-row no-op from appearing successful.


## Store route lifecycle and refresh behavior

- The store catalog reload now checks `mounted` before calling `setState`, so a completed purchase or refresh cannot update a disposed route.
- Pull-to-refresh now awaits the catalog request rather than completing the indicator immediately. Fetch errors remain visible through `FutureBuilder` and are not allowed to reclassify an already successful purchase as a failed purchase.
- Purchase RPC request IDs remain per invocation. Automatic retry/outbox behavior is intentionally not added until the authoritative Supabase RPC idempotency contract and replay semantics are verified.
- Source-only change; no runtime validation, tests, Flutter analysis, CI dispatch, build, or live backend operation was performed.


## Notification interaction lifecycle

- Notification mark-read actions are now de-duplicated per notification while a request is in flight, with a visible per-row progress indicator.
- Failed mark-read requests are caught and surfaced to the user rather than escaping as unhandled asynchronous errors.
- Notification list refresh now awaits the fetch, including the empty-list state, and checks `mounted` before updating widget state. FutureBuilder remains responsible for presenting fetch errors.
- The route is still protected by the shared account-session boundary; backend RLS remains authoritative. No schema or live policy assumptions were added.

- Profile text inputs are now disabled while a save is in flight, preventing edits made after request submission from being mistaken for values included in that save.


## Media upload input validation

- Avatar and chat-image uploads now normalize MIME values and verify JPEG, PNG, or WebP file signatures against the declared type before upload; size limits remain enforced.
- Chat-image upload conversation IDs must be canonical UUID-shaped values, preventing caller-controlled path separators or traversal segments from being used in the object key.
- Signed chat-image URL creation rejects empty, absolute, or dot-segment paths before asking Storage to authorize the object. Storage RLS remains authoritative; this client validation is not a substitute for bucket policies.
- If an upload completes and the account changes before the client post-upload identity check, the client rejects the result but cannot safely assume it may delete the object under the new session. Orphan cleanup still requires a server-authorized lifecycle design.
- Source-only change. No live Storage policy, bucket, object, or database state was read or modified; no tests, analysis, app execution, CI dispatch, or build was run.


## Media feature integration gate

- The media service now validates supported image signatures and constrains chat-image object-key inputs, but repository readback shows no UI call sites for `SupabaseMediaService`, `updateAvatar`, `uploadChatImage`, or `createChatImageUrl` in `lib/main.dart`.
- `pubspec.yaml` currently has no image/file picker dependency. Therefore avatar selection/upload and chat-image attachment selection/rendering are not yet end-to-end app features; the service methods alone must not be described as completed user-facing workflows.
- Before wiring those flows, select and pin a maintained picker dependency compatible with the project's Flutter/Dart baseline, define image dimension/decode limits and user-facing progress/error states, and verify private bucket policies against the intended per-user/per-conversation path contract.
- Do not add a cleanup delete after an account switch based solely on client state. Orphan cleanup needs an authenticated server-side policy or scheduled lifecycle with ownership checks.
- No dependency was added and no live Storage policy was inspected or changed in this pass.


## Media request snapshot and signed-path ownership

- Avatar and chat-image upload methods now copy the caller-provided byte buffer before validating and uploading it. This keeps the bytes checked for MIME/signature consistency identical to the bytes handed to Storage, even if the caller later mutates its original buffer.
- Signed chat-image URL creation now accepts only the generated three-segment object-key shape, requires a UUID-shaped conversation segment and image filename, and verifies that the owner segment matches the currently authenticated user before requesting a signed URL.
- These checks reduce accidental cross-account path use and caller-side time-of-check/time-of-use inconsistencies. Storage policies and conversation membership authorization remain authoritative; this does not prove that the live bucket policies are correctly configured.
- No live Storage objects or policies were inspected or changed. No tests, Flutter analysis, app execution, CI dispatch, build, deployment, merge, or release was performed.

## Media integration and object lifecycle — remaining release gate

- A source-wide read of the current lib/main.dart found no call sites for SupabaseAccountService.updateAvatar, SupabaseMediaService.uploadChatImage, or createChatImageUrl. The current branch therefore has media service primitives, not an end-to-end profile-photo or chat-attachment feature.
- The current pubspec.yaml does not declare a file-picker/image-picker package. No platform-specific plugin wiring can be considered verified because Android platform project files are absent from this repository snapshot.
- updateAvatar uploads a new private object and then updates the profile row. Replacing an avatar does not yet remove the previous object; a failed metadata update or account switch after upload can also leave an unreferenced object. Do not add client-side deletion based on guessed bucket policies. A server-authorized cleanup job or carefully scoped RPC plus retention policy is the safer follow-up.
- createChatImageUrl now restricts the requested object key to the generated UUID/conversation/user/filename shape and binds the owner segment to the current user. This is only a client-side guard. It does not prove that the caller is a member of the conversation or that Storage SELECT policies enforce membership; the live bucket policies and actual object metadata were not inspected.
- Next implementation gate: confirm the exact Storage policies from versioned Supabase migrations, add a supported picker dependency and Android platform project in a separately reviewed change, connect profile and chat UI with loading/error states, then implement orphan cleanup under server authorization. Until then, keep media upload marked incomplete.
- No tests, Flutter analysis, app execution, CI dispatch, build, live Supabase/Storage operation, deployment, merge, or release was performed.

## Profile and chat image UI integration — branch implementation

- Added the maintained Flutter `image_picker` dependency declaration and connected gallery selection to the profile editor and conversation composer. Selected files are read as bytes, restricted to JPG/PNG/WebP, resized/compressed by the picker, and then passed through the existing byte-signature and size checks in the media service.
- Profile editing now shows the current private avatar through a short-lived signed URL and provides a visible select/replace action. The profile row is updated only after the new upload succeeds.
- The conversation composer now supports image selection, upload to the conversation-scoped private bucket path, insertion of an image message row, and signed-URL rendering in the message stream.
- Corrected the malformed duplicated expression in `supabase_media_service.dart` that made the signed-chat-image URL method source invalid.
- Corrected an important client-side recipient bug: a recipient must be able to request a signed URL for another member's image. The client now validates conversation/path shape but deliberately does not require the object owner path segment to equal the viewer. Actual authorization must be enforced by Storage SELECT policy checking authenticated conversation membership; if that policy is absent, signed URL creation must fail.
- **Not completed / release blocker:** reliable deletion of replaced or orphaned media is not implemented. Client-side deletion is unsafe until the exact Storage DELETE policies and a server-authorized lifecycle are verified. The correct follow-up is a server-side cleanup queue/RPC or Edge Function that verifies the current profile/message reference and ownership before deleting, with retention and retry handling.
- **Not verified:** the live Storage bucket policies, conversation-membership rules, message table constraints, and actual Supabase schema were not inspected because live Supabase access remains gated. The Flutter picker dependency is declared but dependency resolution/lockfile generation and Android plugin integration have not been tested.
- No tests, Flutter analysis, app execution, CI dispatch, build, live Supabase/Storage operation, deployment, merge, or release was performed.


## Verified live Storage policies and media cleanup follow-up — read-only audit

Read-only inspection of the configured Supabase project confirmed:

- `avatars` and `chat-attachments` are both private buckets. Avatar limit is 5 MiB and its allowed MIME list is JPEG/PNG/WebP. Chat attachment limit is 20 MiB; its allowed MIME list includes JPEG/PNG/WebP plus other types not yet exposed by this image-only UI.
- Avatar Storage policies present: owner-folder INSERT, owner-folder SELECT, profile-visibility-aware SELECT via `private.can_view_avatar_media(name)`, and owner-folder DELETE.
- Chat attachment policies present: INSERT requires the path's second segment to equal `auth.uid()`, the first segment to identify a conversation in which the caller is a member, an allowed image extension/MIME and the 20 MiB cap; SELECT requires `private.is_conversation_member(first_path_segment::uuid)`; DELETE requires the object sender to equal `auth.uid()` and the caller to remain a conversation member.
- The live `private.is_conversation_member(uuid)` helper checks membership in `conversation_members`, validates the conversation, applies group membership rules and blocks a direct-conversation member when a blocked peer is present. The avatar visibility helper checks the profile's currently referenced `avatar_path`, public/accepted-follow visibility, and block state.
- The live `messages` table has a non-null `body` column, but its `messages_body_or_media` constraint permits a blank body when `media_path` is set. Image-message inserts now explicitly send an empty body to satisfy the actual schema.
- The live RLS policies are authoritative; client path checks are only input validation. The UI now permits recipients to request signed URLs for another sender's object in the active conversation, and Storage SELECT decides whether that request is allowed.

### Cleanup implementation

- Avatar replacement now reads the previous path, uploads the new object, updates the profile row, then attempts to delete the previous object using the verified owner-folder DELETE policy. If the profile update fails after upload, it attempts compensating deletion of the new object while the original account remains active.
- If an image-message insert fails after upload, the client attempts compensating deletion using the verified chat sender DELETE policy. This is safe only while the same sender session remains active and the sender remains a conversation member.
- **Residual reliability gap:** client-side compensation cannot guarantee cleanup after app termination, device loss, network interruption, or a revoked conversation membership. A scheduled server-side orphan reconciler with reference checks and retention is still required before describing cleanup as fully reliable. No such job was deployed or added without a reviewed server execution environment and a confirmed migration workflow.
- The Supabase project currently reports 26 database migrations. The repository branch still does not contain the full corresponding Supabase migration chain; the live policy inspection is recorded here as an audit result, not a claim that the repository can recreate the live database.
- This audit used read-only migration/table/policy/function-definition queries. No live schema, policy, bucket, object, or row was modified.


## Media orphan cleanup — guarded server-side design added (2026-12-27)

This section supersedes earlier notes that a cleanup design had not yet been added. PR9 now contains a server-side Edge Function, an atomic-claim SQL proposal, a dry-run schedule template and an activation runbook.

- The Edge Function scans only generated avatar and chat-image key formats in the two private buckets, applies a 30-day grace period, defaults to dry-run, returns counts only, and caps delete attempts at 50 per invocation.
- Deletion requires a secret header plus explicit server-side per-bucket flags. Both flags default off. The function uses Storage API removal, never direct SQL deletion from `storage.objects`.
- The SQL proposal introduces a private durable claim/tombstone table and transaction advisory locks. The cleanup RPC locks a path, rechecks object age and references, and records the claim. Matching RLS helpers lock the same path during profile/message reference changes. This closes the reference-check/delete race if the proposal is reconciled and applied as designed.
- The proposal guards profile INSERT/UPDATE and message INSERT/UPDATE; media paths must point to an existing object owned by the sender and match the expected owner/conversation path. The claim RPC refuses public or versioned buckets.
- Live read-only inspection on 2026-12-27 confirmed both buckets are private and versioning is DISABLED. Vault exists; pg_cron and pg_net are not installed. Only `owner-bind` is currently deployed.
- **Not activated:** the SQL is a proposal only; the Edge Function has not been deployed; no secret has been created; no cron job has been scheduled; and no object has been deleted. The project migration history is not fully represented in this repository, so the SQL must be reconciled before application.

See `docs/PR9_MEDIA_ORPHAN_CLEANUP_RUNBOOK.md` for the activation order and explicit safety gates. No tests, Flutter analysis, app execution, CI dispatch, build, deployment, merge or release was performed.


## Expanded media reference inventory — read-only live audit 2026-12-27

The first Storage audit focused on the Flutter profile/chat buckets. A broader inventory found these live references:

- `avatars`: `profiles.avatar_path`, `channels.avatar_path`, `groups.avatar_path`, `pages.avatar_path`.
- `chat-attachments`: `messages.media_path`.
- `post-media`: `channel_posts.media_path`, `posts.media_path`.
- `story-media`: `stories.media_path`.

All four buckets are private and versioning is DISABLED. At the audit time, all four had zero object rows and zero delete markers. This means no existing stored files were available for cleanup in those buckets during this read-only audit; it does not remove the need for a future orphan reconciler.

Two current visibility-helper gaps were identified: `private.can_view_avatar_media(text)` only recognizes profile avatars, not channel/group/page avatars; `private.can_view_post_media(text)` only recognizes regular posts, not channel posts. The branch-only SQL proposal extends both helpers and adds ownership/claim checks to INSERT and UPDATE policies for every media-reference table.

The Edge Function now scans all four buckets and checks all eight reference tables. The durable-claim proposal also checks all eight tables before deletion. This proposal is not applied, the Edge Function is not deployed, and no cleanup is active. The complete migration history must be recovered and reconciled first.


## Flutter media UI integration and session-race correction — 2026-12-27

A fresh read of the current branch confirms the profile picker and chat image flow are already wired in `lib/main.dart` (the earlier UI-gap note is superseded):

- `ProfileEditPage` opens the gallery, constrains image dimensions/quality, accepts JPG/PNG/WebP, uploads through `SupabaseAccountService.updateAvatar`, refreshes a signed preview, and shows upload/error state.
- `MessagesPage` opens the gallery for an active conversation, uploads through `SupabaseMediaService.uploadChatImage`, inserts an image message through `SupabaseMessagingService.sendImageMessage`, and renders member-authorized signed image URLs.
- The profile picker previously did not capture/verify the account across the asynchronous picker and upload sequence. A branch-only guard now captures the profile owner at initialization and verifies that the same account remains active before/after preview, picker, upload, and save completion. Stale callbacks no longer update the newly authenticated account's UI.
- This is source inspection and a branch edit only. Android plugin/runtime behavior, dependency resolution, actual Storage policy execution, and end-to-end flows remain unverified because builds/tests are not authorized.


## Messaging/media residual race inventory — 2026-12-27

Fresh source inspection confirms the current message page and service are account-bound across asynchronous work. However, client guards cannot undo committed server operations:

- A direct conversation is created in two requests (conversation row, then membership rows). A failure or account transition between them can leave an orphan row. Require one transactional server-side RPC before release.
- Chat image upload and message insertion are separate requests. If upload succeeds but the account changes before message insertion or compensating deletion, the object may remain unreferenced. The server-side orphan reconciler is the intended recovery path, but it is still undeployed and its SQL proposal unapplied.
- Text messages still lack durable offline queue/reconnect delivery and a verified idempotent retry contract.

Do not represent these as solved by client-side session checks. No runtime tests, live changes, or deployment were performed.


## Wallet RPC idempotency review — 2026-12-27

The current wallet client performs post-await account checks, but each call to `purchaseStoreItem`, `claimReward`, or `transferCoins` creates a new random request UUID. This protects one invocation from accidental request-ID reuse; it does not preserve the same logical intent across a user retry. If a timed-out RPC committed on the server, a second invocation may be a distinct operation unless the RPC enforces a separate business uniqueness rule.

The exact live RPC bodies and ledger constraints are not mirrored in the repository. The server must derive caller identity from `auth.uid()`, bind request IDs to immutable payloads, atomically mutate balances and ledger rows, serialize concurrent spending/transfers, and verify paid receipts server-side. The client must retain one request ID per pending intent after the server contract is proven. See `docs/PR9_WALLET_LEDGER_AND_PURCHASE_IDEMPOTENCY_CONTRACT.md`.

No wallet code or live Supabase state was changed in this pass; this is a source audit and design contract only.


## Report submission trust boundary review — 2026-12-27

The Flutter report method sends `reporter_id: ownerId` in the INSERT payload and performs a post-await account check. The post-await check prevents a stale result from being presented under a new account; it does not make the supplied reporter ID trustworthy or undo an already committed insert. The database must bind the reporter to `auth.uid()` and enforce read isolation for reporters, reported users and moderators.

The client allowlist of profile/post/message/story/group/page is useful input validation but must be repeated at the server boundary together with target existence/visibility checks and rate limiting. Moderator assignment and moderation actions must not be writable by ordinary clients. See `docs/PR9_REPORTING_AND_MODERATION_SECURITY_CONTRACT.md`. No live report table or policy was queried or changed.


## Canonical owner lifecycle scope clarification — 2026-12-27

The current branch migration protects only UPDATE changes to `owner_uuid` and `owner_name`. It does not prove that the owner row cannot be deleted/recreated, duplicated, rebound through another field, or changed through an unreviewed privileged routine. The deployed `owner-bind` function source was not present at the expected repository path during this review; its behavior must not be inferred from its name.

See `docs/PR9_CANONICAL_OWNER_IDENTITY_LIFECYCLE_CONTRACT.md` for the required schema evidence and full lifecycle controls. The migration remains branch-only and unapplied. No live operation was performed.


## Notification privacy and account-boundary review — 2026-12-27

The notification query selects explicit columns and filters by the captured `user_id`; mark-read also filters by notification ID and that owner ID, requests a returned row, and performs a post-await account check. However, `NotificationsPage` does not itself subscribe to Auth changes or clear an already loaded Future when a later account switch occurs. The Settings notification/sound toggles are device-wide SharedPreferences values, not server-side per-account consent. See `docs/PR10_NOTIFICATION_PRIVACY_AND_ACCOUNT_BOUNDARY.md`. Push-token registration/revocation, payload minimization and deployed RLS remain unverified. No live notification data or policy was inspected or changed.


## Profile privacy, blocking and private access review — 2026-12-27

Source review confirms owner-scoped profile read/update filters, public+discoverable username lookup, and a two-direction block lookup before direct conversation creation. The block lookup and conversation/membership writes are separate client requests; this is a check-then-act race and does not prove server-side enforcement. Messaging reads/streams are filtered by conversation ID on the client and rely on RLS for actual membership isolation. The repository snapshot has no authoritative Supabase migrations directory, so deployed profile/block/conversation/message RLS and grants remain unverified. See `docs/PR10_PROFILE_PRIVACY_BLOCKING_AND_PRIVATE_ACCESS.md`. No live state was queried or changed.


## Group/channel membership and publishing capability audit — 2026-12-27

Repository review found no dedicated Supabase group or channel service, no group/channel call sites in the current `main.dart`, and no code-search matches for `group_members`, `channel_members`, `groups`, `channels` or `channel_posts` in the indexed repository. The snapshot also lacks an authoritative `supabase/migrations` directory. This establishes that this branch does not evidence an integrated Supabase group/channel feature; it does not prove that no legacy PHP endpoint or deployed database object exists. Added the contract `docs/PR10_GROUP_CHANNEL_MEMBERSHIP_AND_PUBLISHING_SECURITY.md`. A static gate now checks dedicated client services, integration markers, SQL RLS and transactional RPC markers; it has not been run. No live state was inspected or changed.


## Feed, stories, comments, reactions and media audit — 2026-12-27

The current branch search found no dedicated feed/story service or call sites for posts, stories, comments or reactions. The existing Supabase media service evidences avatar and chat-image flows only. The branch-only media cleanup/reference-guard proposal maps post media to `posts` and `channel_posts`, story media to `stories`, and includes proposed parent-row media-path guards; it does not define comments/reactions schema or policies. The prior read-only audit identified a live `can_view_post_media` gap for channel posts; the branch proposal extends that helper but is unapplied. Added `docs/PR10_FEED_MEDIA_COMMENTS_AND_REACTIONS_SECURITY.md` and a static audit gate. Neither the scanner nor tests were run. No live policies or media settings changed.


## Discovery, search, follow and recommendation audit — 2026-12-27

The current account service supports own-profile privacy settings and the messaging username lookup checks public visibility plus username discoverability, returning a limited profile projection. No dedicated discovery/search, follow/unfollow, follower-list or recommendation service/call sites were found in this branch review. The branch does not contain authoritative deployed Supabase migration history, so follow tables, RLS, indexes, RPCs and recommendation jobs cannot be verified. Added `docs/PR10_DISCOVERY_SEARCH_FOLLOW_AND_RECOMMENDATIONS_SECURITY.md` and a static audit gate for discovery/follow services, integration markers, RLS and transactional RPC evidence. The scanner was not run. No live schema or user data was inspected or changed.
