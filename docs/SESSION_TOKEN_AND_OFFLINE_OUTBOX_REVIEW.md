# Gapino — Session Token and Offline Outbox Static Review

## Scope and evidence boundary

Static, read-only inspection of:
- `lib/api_service.dart`
- `backend/public/index.php`
- `backend/database/schema.sql`

This review does not establish runtime exploitability, production deployment state, or actual device behavior. No source implementation, database, tests, app execution, PHP/Composer validation, workflow, or APK was changed or run.

## Findings

### SESSION-01 — Bearer token is stored in ordinary SharedPreferences
The Flutter client persists `gapino_token` with `SharedPreferences.setString` and restores it from the same store. This is not a secure token vault and exposes the token to the app's local storage threat model, including risks on compromised/rooted devices and backups depending on platform configuration.

**Priority:** High before production.
**Remediation:** Move the bearer credential to platform-backed secure storage; define backup/exclusion behavior; keep non-secret profile/cache data separate. Migration must handle partial writes and clean up the legacy key only after a successful secure write. Do not silently invalidate an existing user session during a failed migration.

### SESSION-02 — No server-side logout or revocation mechanism is present in inspected API
Client `logout()` clears only local token and user values. The inspected PHP API creates a seven-day HS256 JWT containing `sub`, `iat`, and `exp`; the inspected `auth()` validates the signature/expiry and reloads the user/block state. No session table, token identifier, session version, revocation list, refresh-token rotation, or logout endpoint was found in the inspected files.

A client-side logout therefore does not invalidate a copied token at the server. Blocking a user is checked on each authenticated request, but that is not a general per-device session revocation facility.

**Priority:** High before production.
**Remediation:** Introduce server-tracked sessions (or a user session-version strategy) with unique session identifiers, expiry, revocation, and device/session inventory. Make logout revoke the active session server-side before local credential removal, with a safe local cleanup fallback when offline.

### SESSION-03 — JWT claim profile is minimal
The inspected token includes subject, issue time, and expiry only. No issuer, audience, token-purpose/type, or session identifier is included in the claims shown. The verifier pins HS256, and the user record is reloaded on every request, which are useful safeguards; however, a clear claim profile and session binding are still missing.

**Priority:** Medium/high.
**Remediation:** Define and enforce issuer, audience, token purpose, session ID, and an explicit clock/expiry policy. Keep the PHP token trust domain separate from Supabase Auth tokens; never treat them as interchangeable.

### SESSION-04 — Restored local login state is accepted before server revalidation
On startup, `restore()` checks that a non-empty token and a parseable user ID exist locally, then marks the client logged in and starts an outbox flush. Server validation occurs only when an authenticated request is made. Offline startup can therefore display a locally restored session that may already have expired or been revoked (once revocation exists).

**Priority:** Medium.
**Remediation:** Represent restored state as provisional until a lightweight authenticated session check succeeds; preserve an explicit offline/read-only state where appropriate. Do not equate locally cached identity with a currently valid server session.

### OUTBOX-01 — Account ownership is checked before automatic send
The outbox records `owner_id`, and flush compares it with the active account and captured token. Entries without an owner ID are retained rather than auto-sent. Message caches are also keyed by owner ID. These are positive account-isolation safeguards in the inspected client code.

**Status:** Positive control; preserve it during refactoring.

### OUTBOX-02 — Queue persistence result is ignored
`_enqueue()` awaits `SharedPreferences.setString('gapino_outbox', ...)` but does not inspect its boolean result. It can complete without proving that the queued message was persisted. The message-cache writer similarly ignores the result.

**Priority:** High for offline reliability.
**Remediation:** Check persistence results and surface a clear failure before reporting a message as safely queued. Consider an encrypted/local database-backed queue with transactional writes if the outbox becomes business-critical.

### OUTBOX-03 — Global flush lock can delay a newly active account
`_flushingOutbox` is a single process-wide boolean. If an old account's flush is in flight while the user logs out and another account logs in, the new account's flush attempt returns while the flag remains true. The old flush has account/token guards, which help prevent cross-account sending, but the new account may not be flushed until another trigger occurs.

**Priority:** Medium.
**Remediation:** Use a serialized worker that re-evaluates the active account after each run, or schedule a follow-up flush when the current worker exits if a valid active session and eligible queue remain. Keep per-item owner checks immediately before send.

### OUTBOX-04 — Queue is persistent across logout and has no visible retention policy
Logout removes token and user only. The global outbox and owner-scoped message caches remain on the device. The owner check prevents a different account from auto-sending those entries, but old message content remains stored locally and may accumulate indefinitely.

**Priority:** Medium (privacy and device hygiene).
**Remediation:** Define an explicit product policy for logout: retain encrypted per-account drafts with clear user disclosure, or offer deletion of that account's local messages/outbox. Add bounded retention, queue size limits, and a user-visible way to clear local data. Never reassign old entries to a new account.

### OUTBOX-05 — Client queue accepts unbounded input before server validation
The enqueue path does not locally enforce non-empty text, destination format/length, per-message size, or queue capacity. The PHP endpoint later restricts text to 1,000 characters and destination membership, but invalid items can remain in the local queue and repeatedly block later entries because a failed send retains the current item and stops the flush.

**Priority:** Medium.
**Remediation:** Apply the same basic constraints client-side before enqueue; set a queue cap and expiry policy; distinguish permanent validation errors from transient network errors so one invalid item does not indefinitely block unrelated later messages. Server validation remains authoritative.

### OUTBOX-06 — Server-side idempotency foundation exists
The schema defines a partial unique index on `(sender_id, client_message_id)` for non-null IDs. The message endpoint uses an `ON CONFLICT` path that only returns an existing row when conversation/room and body match; a reused ID with different content produces a conflict response. This is a useful retry safeguard.

**Status:** Positive control, subject to later integration testing.
**Caution:** The client-generated ID uses a timestamp plus current queue length; a cryptographically random or UUID-based identifier would provide a cleaner uniqueness contract. Preserve server-side uniqueness and payload-match behavior.

### OTP-01 — OTP delivery failure can leave a live verification record
The request endpoint inserts the hashed OTP before attempting SMS delivery. If provider configuration or delivery then fails, the endpoint returns an error but the unconsumed OTP record remains until expiry. This does not by itself prove authentication bypass, but it creates avoidable stale records and confusing retry behavior.

**Priority:** Medium.
**Remediation:** On definitive provider failure, invalidate the just-created OTP record or use a transaction/state model that distinguishes pending delivery from delivered codes. Keep rate limits and attempt limits server-side.

## Recommended implementation order

1. Design and implement server-tracked sessions/revocation and a strict JWT claim profile.
2. Migrate the Flutter token to secure storage with safe legacy migration.
3. Make startup session state provisional until server validation; define offline behavior.
4. Make outbox persistence verifiable and add queue bounds/retention.
5. Fix worker rescheduling across account switches and isolate permanent versus transient send failures.
6. Preserve and later integration-test the sender/client-message idempotency contract.
7. Make OTP delivery state and failure cleanup explicit.

## Verification status

- Source review: completed for the three files listed above.
- Tests, Flutter analysis, app execution, PHP/Composer execution: not run, by instruction.
- Supabase/database changes: none.
- APK/build/workflow: not run.
- Production deployment and device-level secure-storage behavior: not verified.

