# Gapino — WP-02 Messaging Implementation Sequence and Integration Gates

Date: 2026-12-26
Branch: design/no-ci-completion
Status: documentation-only implementation sequencing plan. No source or runtime implementation is authorized by this document.

## 1. Purpose and fixed product boundaries

This plan converts the existing `MESSAGING_V1_API_AND_OFFLINE_OUTBOX_CONTRACT.md` and the integrated messaging blueprint into a file-by-file, dependency-aware sequence for WP-02.

The current Messaging navigation destination and the approved YOU & ME placement are preserved. No menu, route, tab, label or navigation redesign is included.

The owner's hold remains active: do not run tests, Flutter analysis, app execution, PHP/Composer commands, database operations, migrations, workflow dispatch, APK/AAB builds or deployment. This document does not authorize any of them.

## 2. Baseline evidence and critical integration gap

The repository evidence recorded by the static capability audit and messaging contract is:

- `lib/main.dart` contains the active app shell and a local `MessagesPage`; the inspected app shell does not reference `ApiService`.
- `lib/api_service.dart` contains a separate PHP API client with conversation/history/send methods and a local owner-bound outbox. Its presence does not mean the active Messaging UI uses it.
- The API base URL has an empty compile-time default; a production origin is not established.
- The inspected PHP API has a text-message foundation, but history is limited to the latest 100 messages and is not cursor-paginated.
- The inspected send route rejects `attachment_url`; v1 is text-only.
- The server schema has an idempotency-related sender/client-message foundation, but complete replay/conflict semantics are not established.
- The local outbox and cache need durable account isolation, bounded storage, safe retry and account-switch guarantees.
- PHP issues its own HS256 bearer token. It is not a Supabase credential.
- The PHP backend is documented as a development foundation, not production-approved.

These are repository findings, not proof of deployed service behavior. No target endpoint below is claimed to exist until separately implemented and verified.

## 3. Entry gates — WP-00 and WP-01

WP-02 must not switch the active Messaging UI to server-authoritative behavior until all applicable gates below have evidence and owner approval.

### G0 — Environment and service ownership (A0)

- Approved API origin, HTTPS, deployment owner and environment separation.
- Confirmed PHP runtime/database ownership, backups, restore and operational support.
- Confirmed SMS/OTP provider readiness and safe secret management.
- No guessed host, localhost fallback or implicit production endpoint.

### G1 — PHP session and authorization (A1)

- OTP provisioning/consumption has an atomic, recoverable failure model.
- Session registry, expiry and server-side revocation are implemented and verified.
- Every messaging route derives actor identity from the verified PHP session.
- Authorization covers account status, conversation participation, block policy and rate limits.
- Stable error codes and safe logging are implemented.
- PHP token remains strictly separate from Supabase Auth/Storage/Realtime credentials.

### G2 — Flutter session foundation (A2)

- Secure credential storage and carefully verified legacy-token migration.
- App bootstrap validates session with the server; a cached user snapshot alone is not authenticated state.
- One shared API transport/session boundary is used; no second independent token store or client.
- Session generation/account identity guards stale requests and queue workers.
- Logout/account switching stop workers and isolate account-private cache/outbox.

### G3 — Messaging API compatibility

- Exact legacy routes, request fields and response shapes are checked against the router and client before additive changes.
- Server cursor contract, deterministic ordering, idempotency replay/conflict and authorization semantics are approved.
- No UI cutover until the server endpoint is deployed and advertises the matching contract version.

If any gate is unknown, the feature remains in its existing local/preview state and the UI must not imply synchronization.

## 4. File-by-file implementation sequence (future authorized phase)

This is the planned order, not a record of changes already made.

| Order | File / area | Planned responsibility | Stop condition |
|---|---|---|---|
| 1 | `backend/public/index.php` and route middleware | Harden existing session validation; preserve legacy routes; add only approved conversation/message route behavior | Stop if session revocation, actor derivation or deployment is not ready |
| 2 | `backend/database/schema.sql` plus a separately reviewed migration plan | Define cursor/index support and atomic idempotency records/fingerprints without destructive rewrites | No schema change without explicit DB authorization and migration/rollback review |
| 3 | PHP messaging service/repository boundary (new files only after source inspection) | Centralize participant, block, account-state, rate-limit and message authorization | Stop if ownership or policy semantics are ambiguous |
| 4 | `lib/api_service.dart` | Preserve compatibility while adding typed conversation/history/send responses, cursor handling and stable idempotency | Do not wire to guessed or undeployed endpoints |
| 5 | `lib/features/messaging/domain/message.dart`, `message_status.dart` | Introduce typed message and local/server state distinctions | No false delivered/read semantics |
| 6 | `lib/features/messaging/data/message_repository.dart` | Own authenticated API calls, pagination, decoding and reconciliation | Must reuse the single WP-01 transport/session |
| 7 | `lib/features/messaging/data/outbox_store.dart` | Durable, bounded, account-scoped outbox with stable keys and payload versions | Stop if encryption, retention or migration policy is undecided |
| 8 | `lib/features/messaging/presentation/messages_controller.dart` | Coordinate conversation selection, optimistic pending state, retry and lifecycle cancellation | No cross-account worker or stale-session writes |
| 9 | `lib/main.dart` MessagingPage integration | Replace local-only authoritative history with repository state while retaining pending local drafts and existing navigation | Cut over only after server/API gates and authorized verification |
| 10 | Messaging UX state components | Distinguish loading, empty, offline, queued, sending, accepted, retrying, failed, blocked and unavailable | Never show local persistence as server acceptance |

Do not split the existing session store or API transport into parallel implementations. Proposed new file names are architectural targets and must be reconciled with the actual tree before any future source edit.

## 5. Target request/response behavior

The detailed normative payloads remain in `MESSAGING_V1_API_AND_OFFLINE_OUTBOX_CONTRACT.md`. This section fixes the sequencing and minimum interoperability requirements.

### 5.1 Conversation list

- Authenticated, account-scoped list.
- Opaque cursor bound to account and query shape.
- Stable ordering with immutable tie-breaker.
- Only currently accessible conversations are returned.
- Invalid/stale cursor has a stable error; it never falls back to an unbounded query.

### 5.2 Message history

- Opaque cursor bound to account, conversation and direction.
- Deterministic ordering and bounded page size.
- Membership, block and visibility checks on every page request.
- No permanent dependence on the existing latest-100 response.

### 5.3 Text send

- Actor is derived from the verified PHP session.
- One stable client message ID and idempotency key per logical send.
- Same key + same normalized payload returns the original server message.
- Same key + different payload returns a conflict.
- Timeout means delivery status is unknown; retry uses the same key and payload.
- v1 rejects attachments and unknown message kinds.

### 5.4 Honest message states

The client must distinguish local draft, queued offline, submitting, server accepted, delivery unknown, retry scheduled, permanent rejection and blocked/unavailable. HTTP success means server acceptance only; it does not prove recipient device delivery or reading.

## 6. Outbox lifecycle and account isolation

Each pending item is bound to the verified account, installation, conversation, payload version, stable client ID and idempotency key.

Required behavior:

1. Persist before presenting the item as queued.
2. Enforce maximum item count, total bytes, age and retry attempts.
3. Keep credentials outside ordinary preferences and separate from message payload storage.
4. Retry transient failures with capped exponential backoff and jitter.
5. Do not retry permanent authorization, validation or membership errors indefinitely.
6. Re-check the active account and session generation immediately before each send.
7. Let the server re-check current block, membership and account restrictions.
8. Preserve key and payload through timeout, restart and retry.
9. On logout/account switch, stop workers and subscriptions; never replay one account's items under another.
10. Provide visible retry/edit/discard paths; never silently drop queued user text.
11. Define retention and deletion before release.

## 7. Explicit v1 exclusions

Keep these unavailable or clearly marked preview until separate provider and policy gates pass:

- attachments, private media storage and upload/download grants;
- groups/channels membership lifecycle and publishing;
- push registration and notification fan-out;
- read receipts, typing and presence;
- realtime transport and multi-device event synchronization;
- end-to-end encryption claims and key management;
- message editing/deletion and retention/legal-hold policy.

No PHP HS256 token may be sent directly to Supabase Realtime or private Storage.

## 8. Required later verification evidence (not performed now)

After explicit owner authorization lifts the hold, a single planned verification cycle must cover:

- session expiry/revocation and unauthorized route access;
- private conversation membership, bilateral block and account restrictions;
- cursor stability under concurrent message insertion;
- duplicate same-key replay and changed-payload conflict;
- timeout after commit reconciles without duplicate message;
- outbox persistence failure is never shown as queued;
- restart/retry preserves the exact key and payload;
- account switch cannot send or reveal another account's outbox;
- permanent failures stop retry; transient failures respect bounded backoff;
- UI never claims delivered/read without corresponding evidence;
- RTL, text scaling, accessibility and offline/error states remain usable.

Until authorized, these are acceptance criteria only and must not be run or marked passed.

## 9. Stop/go checklist

WP-02 source work may begin only when:
- [ ] A0 deployment/environment evidence is accepted.
- [ ] A1 PHP session/revocation and route authorization are implemented and accepted.
- [ ] A2 Flutter secure session/bootstrap is implemented and accepted.
- [ ] API compatibility and migration/rollback plan are approved.
- [ ] Block, privacy, retention and outbox ownership rules are resolved.
- [ ] User explicitly authorizes source changes and later verification as separate actions.

If any item is unchecked, keep the current UI behavior and continue with documentation/review only.

## 10. Source documents reconciled

- `docs/MESSAGING_V1_API_AND_OFFLINE_OUTBOX_CONTRACT.md`
- `docs/MESSAGING_GROUPS_NOTIFICATIONS_AND_REALTIME_INTEGRATION_BLUEPRINT.md`
- `docs/SESSION_TOKEN_AND_OFFLINE_OUTBOX_REVIEW.md`
- `docs/REPORTING_BLOCKING_AND_MODERATION_STATIC_REVIEW.md`
- `docs/PHP_SUPABASE_FLUTTER_INTEGRATION_AND_DATA_OWNERSHIP_CONTRACT.md`
- `docs/WP00_CANONICAL_DATA_OWNERSHIP_MATRIX.md`
- `docs/WP01_CLIENT_CONFIGURATION_SECURE_SESSION_AND_BOOTSTRAP_CONTRACT.md`
- `docs/WP00_API_ENDPOINT_REGISTRY_AND_COMPATIBILITY_MAP.md`
- `docs/FILE_BY_FILE_REMEDIATION_AND_INTEGRATION_WORK_MAP.md`

## 11. Explicit non-actions

Documentation-only. No Flutter/PHP source, dependency, Android configuration, schema, database row, migration, Auth, RLS, Storage, Realtime, provider, secret, account, conversation, message, workflow or production setting was changed. No tests, Flutter analysis, app execution, PHP/Composer command, SQL operation, workflow dispatch, APK/AAB build, deployment or store submission was run. The user's hold remains active; `main` remains untouched.
