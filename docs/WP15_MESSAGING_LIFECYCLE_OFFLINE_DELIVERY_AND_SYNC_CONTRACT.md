# Gapino — WP-15 Messaging Lifecycle, Offline Delivery and Conversation Synchronization Contract

Date: 2026-12-26
Branch: `design/no-ci-completion`
Status: documentation-only contract and static integration review.

## 1. Purpose and fixed boundaries

WP-15 defines one coherent lifecycle for text conversations: compose, persist locally, queue offline, submit, reconcile server acceptance, paginate history, recover after restart, and protect account boundaries.

The current Messaging navigation destination and the approved YOU & ME placement are preserved. No menu, route, tab or label change is part of this work.

The owner’s hold remains active. This document does not authorize source edits, database changes, tests, app execution, Flutter analysis, PHP/Composer commands, workflow dispatch, APK/AAB build, deployment or store submission.

## 2. Current static baseline

Fresh read-only source retrieval at this commit observed:

| File | SHA | Lines |
|---|---|---:|
| `lib/api_service.dart` | `1fd34cf1bf53495d2a2ec219c4ff7646662469b5` | 314 |
| `lib/main.dart` | `b6c1fdc7c77aa4d29f4c82dfc4b240d786eed109` | 3,736 |

The API service currently contains:
- owner-scoped message cache keys of the form `gapino_cache_<owner>_<kind>_<id>`;
- remote history refresh for rooms and conversations;
- local pending-message merge;
- text send methods for rooms and private conversations;
- a SharedPreferences `gapino_outbox` JSON queue;
- client-generated message identifiers and `owner_id` on newly enqueued items;
- a serialized local outbox write lock;
- account/token checks before queue submission;
- preservation of legacy queue entries without an owner rather than automatically sending them.

The same source shows current limitations that this contract must resolve before production claims:
- the queue is one global preference value rather than a bounded, versioned, durable per-account store;
- enqueue IDs are based on local wall-clock microseconds and queue length rather than a formally specified collision-resistant identifier;
- queue records do not visibly define a full lifecycle/status, attempt counter, next retry time, payload version, installation ID or server acknowledgement record;
- transient and permanent failures are not separated in the shown flush loop; an exception retains the current and later items and stops that pass;
- history refresh writes the returned server list to cache, while pending items are merged separately for display;
- history requests use the current route without cursor arguments in the inspected client code;
- UI integration with the API service is not proven by this source snapshot. Prior static review found the active local MessagesPage is not wired to ApiService.
- The API base URL has an empty compile-time default in the reviewed integration contract; a production API origin is not established.
- inspected server history was previously recorded as latest-100, not cursor-paginated; exact deployed behavior is not proven.
- inspected send route is text-only; attachments are not part of this v1 contract.

These are static repository observations, not live service measurements. A method in the client does not prove that the active UI invokes it or that a production server is deployed.

## 3. Product and protocol invariants

1. **Persist before promise:** do not display “queued” until local persistence succeeds.
2. **One logical send, one stable identity:** retries reuse the same client message ID and idempotency key.
3. **Server acceptance is not delivery:** HTTP success does not prove recipient device delivery or reading.
4. **Account ownership is immutable:** queued work is never reassigned to a different account.
5. **Server authorization wins:** membership, block, account restriction and visibility are checked at submission time.
6. **History is bounded and deterministic:** no unbounded list fetch; pagination has a stable tie-breaker.
7. **Offline is a supported state:** cached content and queued drafts remain visibly distinct from fresh server state.
8. **Unknown outcome is reconciled:** timeout after a possible server commit is retried with the same idempotency identity, not a new message.
9. **No silent loss:** permanent failure is visible and offers a safe user choice; no automatic deletion of user text.
10. **No unsupported features:** no attachments, read receipts, typing, presence, push or end-to-end encryption claim in text-only v1.

## 4. Canonical message model

The proposed client/domain model contains the following fields. It is a design contract, not an assertion that all fields exist in current source or database:

| Field | Meaning |
|---|---|
| `message_id` | Server-assigned immutable ID; absent before server acceptance |
| `client_message_id` | Client-generated stable ID for one logical send |
| `idempotency_key` | Stable retry key, bound server-side to actor, route/object and payload fingerprint |
| `conversation_id` / `room_id` | Exactly one authorized destination |
| `sender_id` | Server-derived actor; client value is never authorization |
| `body` | Validated text content |
| `created_at_client` | Client UTC timestamp for local ordering only |
| `accepted_at_server` | Server timestamp authoritative for accepted message order |
| `server_sequence` | Optional monotonic conversation ordering key if server supports it |
| `local_state` | Local draft/outbox lifecycle state |
| `server_state` | Server acceptance/moderation state, when returned |
| `payload_version` | Version for safe decoding and migration |
| `owner_account_id` | Immutable local account scope |
| `session_generation` | Local guard against stale asynchronous work |

Client timestamps are not trusted for authorization, rate limiting, billing or canonical order. Server sequence or a stable tuple such as `accepted_at_server + message_id` determines history order.

## 5. Message state machine

<CodeBlock language="mermaid" editable>
stateDiagram-v2
  [*] --> Draft
  Draft --> Queued: local persistence succeeds
  Draft --> LocalSaveFailed: persistence fails
  LocalSaveFailed --> Draft: user retries save
  Queued --> Submitting: network + valid session
  Submitting --> Accepted: server confirms
  Submitting --> DeliveryUnknown: timeout / connection lost
  Submitting --> RetryScheduled: transient rejection
  Submitting --> FailedPermanent: validation / authorization rejection
  DeliveryUnknown --> Submitting: retry same idempotency key
  RetryScheduled --> Submitting: backoff expires
  FailedPermanent --> Draft: user edits and creates a new logical send
  FailedPermanent --> Discarded: user explicitly discards
  Accepted --> [*]
  Discarded --> [*]
</CodeBlock>

Definitions:
- **Draft:** editable content not yet committed to the outbox.
- **Queued:** durable local record exists; server has not accepted it.
- **Submitting:** one worker currently attempts delivery.
- **Delivery unknown:** request may have reached server but acknowledgement was not received.
- **Retry scheduled:** known transient failure; next attempt is bounded and scheduled.
- **Accepted:** server confirms the logical message and returns canonical ID/time.
- **Failed permanent:** action cannot succeed unchanged (e.g. invalid content, revoked session, no membership, blocked recipient); keep content for user resolution subject to retention policy.
- **Discarded:** explicit user action; remove only the local pending item after confirmation if unsent.

A later server-side moderation removal/recall state is not the same as a client send failure and requires its own policy.

## 6. Outbox record and storage contract

Proposed fields per record:

- schema version;
- opaque owner account ID;
- installation ID;
- session generation at enqueue;
- destination type and destination ID;
- client message ID and idempotency key;
- exact normalized request payload and payload fingerprint;
- created/updated UTC timestamps;
- local lifecycle state;
- attempt count and next-attempt timestamp;
- last error category/code (no secrets or full sensitive response);
- server message ID and acceptance timestamp after acknowledgement;
- retention expiry or explicit no-expiry policy.

Storage requirements:
- use a durable local database or equivalent transactional store after package and platform compatibility review; SharedPreferences is not the target for a growing message queue;
- encrypt sensitive local message content according to an approved threat model and platform key-storage design;
- keep bearer credentials out of message records and logs;
- use atomic transactions for enqueue, claim, acknowledgement and removal;
- bound record count, total bytes, per-message length, queue age and retry attempts;
- index by owner, destination, state and next-attempt time;
- never load anonymous legacy records into an authenticated account automatically;
- preserve legacy data until a separately approved migration and rollback gate passes.

No package choice or source implementation is authorized by this design.

## 7. Idempotency and server send semantics

For each logical send:
1. Client creates one unpredictable stable client ID and idempotency key.
2. Client persists the exact payload and key before network submission.
3. Server authenticates the PHP session and derives actor identity.
4. Server validates account status, destination existence, membership, bilateral block policy, content constraints and rate limits.
5. Server atomically reserves the idempotency key and stores the message.
6. Server returns the canonical message ID, accepted timestamp and authoritative status.
7. Client transactionally records acknowledgement and removes/archives the matching outbox item.
8. A duplicate request with the same actor/key/fingerprint returns the original accepted result.
9. Same actor/key with a different normalized payload returns a stable conflict error; it must not create another message.

If the server commits but the response is lost, the client retains the same key and retries or queries status. It must not mint a new key for an unknown outcome.

Idempotency records require a documented retention window at least as long as the maximum client retry window, plus operational safety margin. Expired keys must not silently permit duplicate creation from an old queue item.

## 8. Retry policy and error taxonomy

| Error class | Example | Client action |
|---|---|---|
| Network unavailable | DNS/connection timeout before known response | Keep item; bounded backoff |
| Delivery unknown | Timeout after request may have reached server | Reconcile/retry same key |
| Server transient | 5xx, explicit retryable overload | Capped exponential backoff with jitter |
| Rate limited | 429 with retry hint | Respect server retry time |
| Session invalid/revoked | 401 / stable auth code | Pause queue; require session recovery |
| Forbidden | No membership, block, account restriction | Permanent until policy/user state changes; do not loop |
| Invalid payload | Empty/too long/unsupported content | Failed state; allow edit as a new logical send |
| Destination unavailable | Deleted/archived conversation | Preserve draft and show actionable error |
| Local persistence failure | Store full/disk error | Do not label queued; keep editor content where possible |

Retry algorithm:
- capped exponential backoff with random jitter;
- maximum attempt and maximum age policy;
- server-provided retry-after takes precedence when valid;
- no busy loop on foreground/resume;
- queue worker is single-flight per account/installation;
- user-initiated retry may reset a retry schedule but not change the idempotency key for the same unchanged logical send.

## 9. Conversation history and ordering

### 9.1 Cursor contract

Future history endpoint must return a bounded page and opaque cursor scoped to:
- authenticated account;
- conversation/room;
- sort direction;
- filter/query version.

Cursor must not be a raw client-controlled SQL offset or grant access. Server revalidates membership and block/visibility on every page.

### 9.2 Stable order

Preferred order is server sequence if transactionally allocated per conversation. Otherwise use a stable tuple of server acceptance timestamp plus immutable message ID. Client-side optimistic messages are placed by local creation time only until acknowledged, then reconciled to server order.

### 9.3 Merge rules

- Merge by server message ID and client message ID/idempotency mapping.
- Never deduplicate solely by body text and timestamp.
- Server canonical fields replace optimistic placeholders after acknowledgement.
- A cache refresh must not erase pending local outbox entries.
- A stale page must not overwrite a newer message state.
- Maintain a bounded window around the current viewport and fetch older pages on demand.
- Handle deleted/hidden placeholders without leaking removed content.

### 9.4 Read and delivery semantics

v1 may show “sent/accepted” only after server confirmation. Do not display “delivered” or “read” without a separate approved device delivery/read protocol. No inferred check marks from push provider acceptance, socket event or optimistic local state.

## 10. Offline and reconnect behavior

When offline:
- cached history is labelled as previously loaded, not live;
- compose remains available if local storage is healthy;
- after successful local persistence, message appears as queued;
- network errors do not erase content;
- the UI shows connection/queue state without blocking reading cached messages.

On reconnect:
1. verify current session with approved bootstrap policy;
2. confirm account and session generation;
3. refresh conversation access/authorization;
4. fetch a bounded latest page and reconcile canonical server messages;
5. resume eligible outbox items in stable enqueue order;
6. reconcile unknown outcomes with the same idempotency keys;
7. refresh history again after acknowledgement if needed;
8. stop and surface any permanent errors.

Do not run an outbox worker under a stale token or a different account. A reconnect event is a trigger to re-evaluate state, not proof that the server is reachable.

## 11. Account switch, logout and deletion

- Fence in-flight requests and cancel timers/subscriptions when account generation changes.
- Outbox workers verify owner and token immediately before each request and before local acknowledgement writes.
- On logout, stop processing and clear in-memory sensitive message data.
- Retained drafts remain bound to the old account and are never shown to the next account.
- Legacy queue entries without a trustworthy owner are quarantined for explicit recovery policy; they are not auto-sent.
- User account deletion and local cache cleanup are separate operations with explicit confirmation and retention policy.
- Never delete server history merely because local cache was cleared.

## 12. Security, privacy and abuse controls

Server must enforce:
- session validity/revocation;
- sender derived from token/session, not request body;
- conversation membership and room posting permission;
- bilateral block and account restrictions;
- rate limits per account, destination and installation where appropriate;
- message size and encoding validation;
- safe logging without message body, bearer token or private identifiers;
- audit of privileged moderation actions;
- privacy-preserving notification payloads.

Client controls are usability measures, not security boundaries. A hidden send button does not replace server authorization.

## 13. UX acceptance matrix

| Situation | Required UI truth |
|---|---|
| First load, no cache | Loading, then empty or error |
| Cached history, offline | “نمایش پیام‌های ذخیره‌شده” / offline indication |
| Local save succeeded | “در صف ارسال” |
| Local save failed | Not queued; preserve editor text and explain |
| Sending | “در حال ارسال” |
| Server accepted | “ارسال شد” (acceptance only) |
| Network outcome unknown | “وضعیت ارسال نامشخص؛ در حال بررسی” |
| Temporary failure | “ارسال مجدد زمان‌بندی شد” |
| Permanent rejection | Explain reason and offer edit/retry/discard as appropriate |
| Session expired | Pause queue and request sign-in |
| No longer member/blocked | Do not retry endlessly; show safe explanation |
| History refresh failed | Keep cache and show stale/offline state |
| Empty conversation | Empty state, not a fabricated message |
| Account changed | Clear prior account view before showing next account |

All states must support Persian RTL, mixed Persian/Latin content, text scaling, TalkBack labels, reduced motion and small screens.

## 14. Proposed API contract checklist

These are target requirements, not claims that the endpoints currently exist:

- Conversation list: authenticated, bounded, cursor-paginated.
- Message history: authenticated, bounded, cursor-paginated, deterministic order.
- Send message: text-only v1, stable idempotency, canonical acknowledgement.
- Message status lookup: optional reconciliation endpoint for unknown outcomes.
- Read cursor/receipts: excluded from v1 unless separately approved.
- Attachments/media: excluded until storage identity bridge, upload grants, scanning and retention are approved.

Every route must have a documented request/response schema, error code table, authorization rule, rate limit, idempotency behavior, compatibility version and rollback strategy.

## 15. File-level delivery order after authorization

| Order | Area | Responsibility | Dependency |
|---|---|---|---|
| 1 | PHP session middleware and messaging authorization | Actor identity, membership, block, rate limits | WP-00/WP-01 accepted |
| 2 | PHP message service/repository | Atomic send + idempotency replay/conflict | DB ownership and migration approval |
| 3 | PHP history repository/routes | Stable cursor and deterministic order | Index/query plan review |
| 4 | Flutter typed message model | Explicit local/server fields and states | API contract frozen |
| 5 | Flutter outbox store | Transactional, bounded, account-scoped persistence | WP-14 migration policy + secure storage decision |
| 6 | Flutter message repository | Cache, pagination, send, reconcile | One shared API/session client |
| 7 | Controller/state machine | Single-flight worker, retry, cancellation | Repository contract |
| 8 | Active Messaging UI | Integrate while preserving navigation | User authorization and evidence gates |
| 9 | Notifications/realtime | Separate follow-on work | WP-07 identity and provider gates |

Do not create parallel API clients, token stores or competing message repositories. Before future source edits, fetch current files and SHAs again; paths above are architectural boundaries, not guaranteed existing files.

## 16. Required verification after separate authorization

No verification is performed by this document. Once the owner separately authorizes tests and runtime work, evidence must cover:
- local persistence failure is never shown as queued;
- duplicate same-key/same-payload send returns one canonical message;
- same-key/different-payload returns conflict;
- server commit followed by lost response reconciles without duplicate;
- retries obey backoff and permanent failures stop;
- cursor pages have no gaps/duplicates under concurrent inserts;
- stale refresh cannot erase pending messages;
- outbox remains isolated across account switch/logout/re-login;
- session revocation stops sends;
- block/membership removal is rechecked at send time;
- cached history remains readable offline without false freshness;
- UI state labels match actual evidence;
- RTL, accessibility and reduced-motion behavior remain intact.

No item is marked passed.

## 17. Stop/go gates

- **M0:** PHP session/revocation and API environment approved.
- **M1:** canonical message/conversation ownership and authorization accepted.
- **M2:** idempotency, error taxonomy, cursor and ordering semantics approved.
- **M3:** WP-14 account-scoped storage and migration plan accepted.
- **M4:** outbox bounds, retention, encryption and logout behavior decided.
- **M5:** active UI integration authorized after API compatibility evidence.
- **M6:** tests/runtime verification authorized separately and release evidence reviewed.

Any unchecked gate means documentation/review only; no server-authoritative UI claim.

## 18. Reconciled source contracts

- `docs/WP02_MESSAGING_IMPLEMENTATION_SEQUENCE_AND_INTEGRATION_GATES.md`
- `docs/MESSAGING_GROUPS_NOTIFICATIONS_AND_REALTIME_INTEGRATION_BLUEPRINT.md`
- `docs/WP07_NOTIFICATIONS_MEDIA_DEVICE_LIFECYCLE_AND_REALTIME_DELIVERY_SEQUENCE.md`
- `docs/WP14_LOCAL_DATA_ACCOUNT_ISOLATION_AND_MIGRATION_PLAN.md`
- `docs/PHP_SESSION_REVOCATION_AND_OTP_PROVISIONING_CONTRACT.md`
- `docs/PHP_SUPABASE_FLUTTER_INTEGRATION_AND_DATA_OWNERSHIP_CONTRACT.md`
- `docs/SESSION_TOKEN_AND_OFFLINE_OUTBOX_REVIEW.md`
- `docs/MESSAGING_V1_API_AND_OFFLINE_OUTBOX_CONTRACT.md`

## 19. Explicit non-actions

Documentation-only. No Flutter/PHP source, asset, dependency, Android configuration, database schema/data, migration, Auth, RLS, Storage, Realtime, provider, secret, account, conversation, message, notification, workflow or production setting was changed. No actual user message or device preference was read. No tests, Flutter analysis, app execution, PHP/Composer command, SQL operation, profiling, workflow dispatch, APK/AAB build, deployment or store submission was performed. The user's hold remains active; `main` remains untouched.
