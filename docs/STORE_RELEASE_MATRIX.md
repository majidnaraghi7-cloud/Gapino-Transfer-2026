# Gapino Android Store Release Matrix

Status: preparation plan only. No signing key has been generated, no store upload has occurred, and no build/test workflow has been run.

## Shared application identity

- Android application ID: `com.gapino.app` (fixed).
- One source tree and one release version for both stores.
- Keep the application ID and release signing identity stable across updates.
- Never commit a keystore, `key.properties`, passwords, tokens, or signing material.

## Current GitHub workflow status

- `.github/workflows/build-apk.yml` is a manual-only internal artifact workflow.
- It is explicitly labeled **debug-signed internal APK**, not a store-release workflow.
- It validates the expected application ID and requires the Supabase repository secrets.
- It does not run Flutter Analyze or tests.
- It relies on the generated Android template's default debug signing identity; it is not signed with a persistent owner-controlled release key. It does not create an AAB, create Bazaar's companion file, upload to a store, or publish anything.
- It has not been dispatched. Its output and behavior remain unverified.

## Authentication and offline-messaging release gates

- Phone and email OTP request/verification methods exist in the Flutter source. This does not establish that the production SMS provider, email OTP templates, rate limits, recovery flow, and account lifecycle are configured and verified.
- The current source manifest does not declare a secure-storage package, and the repository audit does not establish a version-specific encrypted Supabase session adapter or a safe migration from any prior session store. Session persistence and account-switch behavior remain release blockers until reviewed and verified.
- The current message outbox is not established as encrypted, durable, account-scoped storage with a process-death recovery worker. Do not describe offline message delivery as reliable across app restarts until that is implemented and verified.
- A release must verify that a message's stable client operation ID is created before upload, reused for upload and message commit, and enforced server-side with payload-bound idempotency. Client-side preflight checks alone are not sufficient.
- Current image-message source still creates the Storage object path during upload and generates the message's `client_message_id` later in the message service. Those are separate identities; an upload followed by an interrupted/ambiguous message insert cannot yet be reliably resumed as one idempotent operation. This remains an implementation blocker, not a completed fix.
- These are source/repository findings, not claims about live Supabase configuration. No live settings, database objects, or provider configuration were changed by this documentation update.

## Account, moderation, wallet, and conversation release gates

- Profile reads and updates are scoped in the client to the authenticated profile ID, and notification reads/updates include the authenticated `user_id` filter. These client query filters are useful defense-in-depth, not substitutes for verified live RLS policies.
- Report submission currently sends `reporter_id` from the client alongside target fields. The release must verify that the live database derives or strictly validates reporter identity from `auth.uid()`, validates target access/type, rate-limits abuse, and records moderation actions in an auditable server-side case history. Client-supplied identity must never be trusted on its own.
- The current purchase screen retains a request ID only in an in-memory map while that screen remains alive. It does not establish durable retry identity across app restarts. The wallet service also permits callers to generate a new request ID when none is supplied. Purchase, reward-claim, and transfer RPCs must bind each idempotency key to the authenticated owner and the complete operation payload (item/reward key or recipient/amount), with a server-side uniqueness guarantee and exact replay response.
- The purchase screen is the only located UI caller of `purchaseStoreItem`; no UI caller for `claimReward` or `transferCoins` was found in the inspected `main.dart`. Do not present reward claims or coin transfers as verified user-facing flows until their UI, server RPCs, and recovery behavior are reconciled.
- Text-message retry IDs are also held in an in-memory map scoped to the current messaging page. This can preserve a retry key while the page remains alive, but does not survive process termination. The existing preflight lookup is not race-safe without a matching server-side unique constraint and payload-bound idempotency.
- Direct conversation creation currently inserts the conversation row and then inserts its two membership rows in a separate request. Best-effort cleanup cannot guarantee atomicity if the client loses connectivity or the process stops between requests. A server-side transactional RPC and a verified uniqueness rule for each direct pair are required before treating direct-chat creation as robust.
- These are findings from the checked-out Flutter source only. The authoritative live RLS, RPC definitions, constraints, and moderation schema have not been verified or changed.

## Database compatibility gate

- The Flutter client currently uses the Supabase schema (for example, `profiles`, `conversations`, `conversation_members`, `messages`, and `reports`).
- `backend/database/schema.sql` is a separate legacy schema centered on `users`, `rooms`, and a different message/report column layout. It is not a drop-in schema for the current Supabase client and must not be applied to the live Supabase project as a bootstrap script.
- The two SQL files under `backend/database/migrations/` are branch-tracked migration artifacts; their presence in GitHub does not mean they have been applied to the live project.
- `supabase/proposals/202612270001_media_cleanup_claims_and_reference_guards.sql` is explicitly proposal-only and must not be run as a migration without a complete dependency/policy reconciliation and separate approval.
- Before a store release, reconcile the live Supabase schema, migration history, RLS policies, RPCs, Storage buckets/policies, and the Flutter queries. Keep this as a release gate; do not make live changes implicitly.

## SQL migration and media-cleanup reconciliation

- The checked branch has no `supabase/migrations/` directory. The two SQL files under `backend/database/migrations/` are branch-tracked, but this location is not the standard Supabase CLI migration directory; their presence does not establish an ordered, complete Supabase migration history or that either file ran live.
- `backend/database/schema.sql` is a legacy bootstrap schema and is structurally incompatible with the current Flutter/Supabase model. It must not be used to initialize or overwrite the production project.
- `202612270001_enable_rls_gold_plan_price_history.sql` enables RLS on the private Gold price history table. Its comments describe a prior live audit, but the file itself explicitly says it has not been applied. Verify the table, grants, routine owner, and function body against the current live schema before considering it.
- `202612270002_protect_owner_identity.sql` adds an immutability trigger for `private.app_owner`. It is also branch-only. Before applying, reconcile the canonical owner row, trigger dependencies, and any legitimate owner-maintenance workflow.
- The media cleanup Edge Function is configured with `verify_jwt=false` and uses a separate high-entropy `MEDIA_CLEANUP_SECRET`; the operator SQL template stores the matching secret in Vault and schedules a dry-run. This design must remain server-only. Never put the secret in the Android app or public repository.
- The media cleanup Edge Function's accepted chat-object paths and the cleanup-claim proposal currently expect timestamp-named files. That matches the checked-in uploader's current timestamp path, but would need coordinated changes if message upload paths are changed to caller-retained operation IDs.
- The cleanup proposal alters a set of named RLS policies and references multiple tables, helper functions, and Storage metadata columns. The repository alone does not establish that every dependency and policy definition still matches the live project. Treat it as a review proposal, not a runnable migration.
- Keep all four media deletion flags disabled. The scheduled job must remain dry-run until the complete schema, all reference-write policies, Storage bucket privacy/versioning settings, cleanup claims, and dry-run output are independently verified.
- No SQL was executed and no live Supabase object, extension, secret, schedule, bucket, or policy was changed during this review.

## Store outputs

| Store | Primary artifact | Additional artifact | Release rule |
|---|---|---|---|
| Myket | Signed release APK | AAB only if the current Myket publisher console explicitly accepts it | APK remains the compatibility path until verified against current publisher requirements. |
| Cafe Bazaar | Signed release APK as compatibility path | AAB plus the Bazaar-specific companion file produced by the official Bazaar bundle-signing process, when submitting as an App Bundle | Bazaar's developer channel confirms AAB support and points developers to its bundle signer and BIN generation workflow. Verify the current official instructions and tool version before implementation. |

Do not assume that a generic Google Play AAB is directly uploadable to Bazaar without the Bazaar-specific signing/companion-file process. Do not assume Myket accepts AAB until its current publisher documentation or console confirms it.

## Store-release pipeline still required

1. Pin a Flutter toolchain version compatible with the project's dependencies and generated Android Gradle files.
2. Generate Android platform files deterministically, then verify the generated Gradle DSL and Android Gradle Plugin versions.
3. Apply the same secure, persistent release signing identity to APK and AAB outputs.
4. Produce a signed APK for the compatible submission path.
5. Produce the AAB as a separate artifact.
6. For Bazaar AAB submission, use the current official Bazaar bundle-signing workflow and retain its required companion artifact alongside the AAB.
7. Verify package ID, version name/code, signing certificate fingerprint, artifact existence, and artifact hashes before packaging release outputs.
8. Publish separate, clearly named artifacts; never automatically upload or publish them to either store.

## Signing-secret contract (not yet configured)

Expected GitHub Actions secrets, subject to final implementation review:

- `ANDROID_KEYSTORE_BASE64`
- `ANDROID_KEY_ALIAS`
- `ANDROID_KEY_PASSWORD`
- `ANDROID_STORE_PASSWORD`

At build time only, decode the keystore into a temporary runner path, write a temporary `android/key.properties`, and remove temporary signing files after artifact generation. Fail closed if any required secret is absent. Never print secret values or upload the keystore/key.properties as artifacts.

The keystore must be a persistent owner-controlled release key with a secure backup outside GitHub. Do not generate a new key for every workflow run. The user must retain control of the key and recovery copy.

## Release gates

- Confirm current Myket accepted formats and signing requirements from its publisher console/documentation.
- Confirm current Bazaar AAB + bundle-signer + companion-file instructions from Bazaar's official documentation.
- Confirm stable Android application ID is `com.gapino.app`.
- Configure the four signing secrets securely; do not send credentials in chat.
- Confirm Supabase URL and publishable key are configured as repository secrets.
- Resolve email OTP template configuration before claiming email login works.
- Obtain explicit authorization before running tests, Flutter Analyze, app execution, or any build.
- Inspect signed artifacts and signing certificate after an authorized build.
- Upload manually for review only after the owner authorizes publication.

## Safety and execution boundary

This document does not authorize workflow dispatch, tests, Flutter Analyze, app execution, APK/AAB builds, live Supabase changes, store uploads, deployment, merge, or release. Those actions remain blocked until explicit authorization.

## Profile, report, and notification identity boundaries

- Profile bootstrap uses an authenticated client-side upsert with `id = auth.currentUser.id` and ignores duplicate IDs. Profile reads and edits also filter by that ID. The live database must still enforce that inserts/updates can affect only the row whose ID equals `auth.uid()`; client-supplied IDs and query filters are not authorization controls.
- Profile avatar replacement uploads a new object, updates `profiles.avatar_path`, then attempts to delete the previous object. If the profile update has an ambiguous network result, the client deliberately retains the new object rather than risking deletion of an object that may already be referenced. Confirm the live Storage policies and reference-aware cleanup path before enabling destructive orphan cleanup.
- Report submission validates the target type against a client-side allowlist and sends `reporter_id` from the authenticated client. The live insert policy or server-side function must independently bind reporter identity to `auth.uid()`, validate that the target exists and is reportable, and apply abuse controls; the client allowlist is not a security boundary.
- Notification list and mark-read requests both filter by the current authenticated `user_id`. Verify live RLS for both reads and updates, including that a user cannot change another user's notification or protected fields such as actor, target, or message content. Client filtering alone is insufficient.
- These observations are from `lib/services/supabase_account_service.dart` on the checked branch. No live policy, table, Storage object, or account record was inspected or modified as part of this source review.

## OTP authentication and session-lifecycle review

- The checked-in auth service exposes email OTP and SMS OTP request/verification plus sign-out. It does not expose password sign-in/reset, verified email/phone change, account deletion, or a recovery/contact-change workflow in this service. Confirm the intended supported account lifecycle before store submission; do not imply those flows exist based only on OTP sign-in.
- Email verification accepts a six-digit OTP through `OtpType.email`. The production Supabase email templates and SMTP delivery must be configured for OTP tokens (not only magic-link navigation), and the actual template/provider behavior must be verified before claiming email login is operational.
- Phone OTP delegates delivery to the Supabase project's configured SMS provider. The client contains no provider configuration, delivery evidence, resend cooldown, or abuse/rate-limit enforcement. Configure and verify provider settings and server-side rate limits/anti-enumeration controls independently; client-side input validation is not abuse protection.
- Phone normalization converts a national number beginning with `0` to Iran's `+98` country code. Other international numbers must be supplied with an explicit country code. The product UI and help text must make this assumption clear or adopt an explicit country selector before supporting broader regions.
- After OTP verification, the client provisions a profile row and signs out the same user if provisioning fails. This is a useful recovery attempt, but profile creation still depends on live RLS/defaults and can fail; verify the database policy and required profile columns/defaults against the deployed schema.
- The current Supabase bootstrap initializes the SDK without an explicit secure session-storage adapter. The manifest does not declare a secure-storage package. Review the exact SDK's default persistence behavior, device backup/restore exposure, logout/account-switch behavior, and migration requirements; do not assume encrypted-at-rest session storage has been implemented.
- These are code/configuration review findings only. No Supabase Auth settings, email templates, SMS provider, session store, user, or live database object was inspected or modified in this pass.

## Sign-in UI and migration deployment gates

- The current sign-in page offers phone/email selection, OTP request, six-digit verification, and an edit-contact action before requesting another code. It does not expose a resend-code action or visible cooldown/countdown after a request. Add a bounded resend UX only together with server-side rate limiting; do not rely on a client timer as abuse protection.
- The sign-in page does not currently expose account recovery, verified contact replacement, or account deletion. Decide and implement the supported lifecycle before store submission, or explicitly scope the first release to OTP sign-in and provide a documented support path for account recovery/deletion.
- AuthGate listens to Supabase auth-state changes and uses the current session as a fallback. This is source-level behavior only; verify cold-start session restoration, expired/revoked sessions, account switching, and sign-out navigation on supported Android versions before release.
- The Gold price-history RLS migration assumes the live table, grants, and owner-only SECURITY DEFINER routine match its header comments. The owner-identity trigger migration assumes `private.app_owner` and its canonical row are present and that the trigger will not block legitimate administrative maintenance. Neither migration belongs in an automated release path until each assumption is independently reconciled against the live catalog and migration history.
- The media-cleanup proposal modifies numerous named RLS policies and references multiple public tables, helper functions, and Storage metadata columns. A partial policy replacement can unintentionally weaken or break authorization if the live policy definitions differ. Require a complete policy inventory, exact function signatures, schema/table/column verification, bucket privacy/versioning confirmation, and a reviewed rollback plan before turning this proposal into an ordered migration.
- The repository currently has SQL under `backend/database/migrations/` and a proposal under `supabase/proposals/`, but no established `supabase/migrations/` CLI history was found in the checked branch. Do not treat filenames or comments as proof of deployment order or live application. Establish a canonical migration ledger from verified live history before any future apply operation.
- This pass was limited to reading branch source and updating this release-gate document. No migration was executed, no SQL was applied, and no live Supabase catalog, Auth configuration, or Storage policy was changed.

## Messaging retry, offline durability, and transaction boundaries

- Text-message retry identity is held in `MessagesPage._pendingTextMessageIds`, keyed by conversation and message body. It survives an ambiguous request only while that page instance remains alive; it is not a durable, account-scoped outbox and is lost on navigation/process termination. The UI also does not persist queued drafts or provide process-death recovery for offline sends.
- `sendTextMessage` performs a read-before-insert lookup by conversation, sender, and `client_message_id`, then inserts if no row is found. The source explicitly acknowledges that this is not race-safe without a server-side unique constraint. A client-side preflight cannot prevent concurrent duplicate inserts or guarantee payload-bound replay behavior.
- Image sending uploads the object first and inserts the message second. `sendImageMessage` creates a fresh client message ID internally on each call and does not accept a caller-retained operation ID. If the message insert commits but its response is lost, a retry can create another message referencing the same uploaded object; if upload succeeds but message insertion never commits, an unreferenced object may remain. Ambiguous failures intentionally avoid immediate client deletion because the object may already be referenced.
- The image path uses a timestamp-based filename under `conversation_id/sender_id/`. The current caller does not retain a stable operation ID across upload and message commit. A coordinated correction must create one operation ID before upload, derive or store a stable object path from it, pass the same ID into message commit/retry, and enforce server-side uniqueness plus a payload-bound replay check. Do not patch only one layer: uploader, sender service, UI retry state, SQL constraint/RPC, and cleanup policy must agree on the path/identity format.
- Direct conversation creation inserts the conversation row and then both membership rows in a separate request. Best-effort deletion after a membership error cannot guarantee atomicity when the client disconnects or the process stops. A server-side transactional RPC should validate both participants, blocks and pair uniqueness, then create the conversation and memberships in one transaction.
- The checked-in legacy `backend/database/schema.sql` contains a unique index on `(sender_id, client_message_id)`, but that file's users/rooms model is incompatible with the current Flutter conversation/profile schema and is not evidence that the index exists in the live project. Do not run that legacy schema to obtain the index. The checked branch has no verified current-schema migration proving a matching unique constraint or transactional conversation RPC.
- No durable offline outbox, encrypted account-scoped persistence, process-death replay, server-side message idempotency guarantee, or atomic direct-conversation creation was established by this source review. These remain release blockers for claims of reliable offline messaging.
- This review used checked-in Flutter source and the legacy SQL file only. No tests, app execution, Flutter analysis, SQL, live database inspection, or live changes were performed.
