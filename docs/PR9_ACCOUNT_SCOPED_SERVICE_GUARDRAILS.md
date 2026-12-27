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
