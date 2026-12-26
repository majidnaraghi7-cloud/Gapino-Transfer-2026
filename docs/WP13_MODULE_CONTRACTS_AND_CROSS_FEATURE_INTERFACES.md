# Gapino — WP-13 Module Contracts and Cross-Feature Interface Blueprint

Date: 2026-12-26
Branch: `design/no-ci-completion`
Status: documentation-only interface proposal based on read-only repository snapshots. No source or service implementation performed.

## 1. Purpose

WP-13 turns the WP-11 dependency map and WP-12 decomposition sequence into explicit module boundaries. It defines what each module owns, what it may consume, what it may expose, and which contracts must remain stable while `main.dart` is decomposed.

This document distinguishes:
- **Observed**: symbols and behavior surfaces found in the retrieved source snapshot.
- **Proposed**: future interfaces and folder boundaries, not yet implemented.
- **Unresolved**: decisions that require explicit owner approval or upstream security/data decisions.

It does not certify runtime behavior or claim that proposed repositories, DTOs or interfaces exist.

## 2. Source baseline and observed symbols

Fresh read-only snapshots used:
- `lib/api_service.dart` SHA `1fd34cf1bf53495d2a2ec219c4ff7646662469b5` (314 lines).
- `lib/features/you_and_me_page.dart` SHA `395143c4d7e036341c2671dfd84f91db9bce03d1` (1,073 lines).
- `lib/games/mind_arena.dart` SHA `fa07443915b5e58c926fbaa2964e84875adf77a5` (1,309 lines).
- `lib/main.dart` SHA `b6c1fdc7c77aa4d29f4c82dfc4b240d786eed109` (3,736 lines).

Observed `ApiService` methods include `restore`, `requestOtp`, `verifyOtp`, `logout`, `sendRoomMessage`, `createConversation`, `sendPrivateMessage` and `flushOutbox`, plus private cache/outbox helpers. These names do not prove all methods are used by the app shell or that backend behavior is production-ready.

Observed YOU & ME declarations include `YouAndMePage`, `_YouAndMePageState` and `_SocialPerson`, with local operations for following, profile editing, story creation/edit/deletion and live preference persistence. The current source uses SharedPreferences; this is not evidence of server-backed social graph or stories.

Observed game declarations include `MindRoomPage`, `BrainArenaPage`, private challenge/quiz widgets and local question/game logic. This is not evidence of a server-authoritative competitive session.

## 3. Module contract principles

1. **UI does not own business persistence.** Screens render state and dispatch user intent; repositories own data access and cache/outbox coordination.
2. **One authoritative writer per domain.** Flutter local storage may hold cache, preferences and offline drafts, but cannot silently become the canonical authority for identity, wallet, competitive scores or social graph.
3. **Transport is not a feature contract.** Widgets must not build HTTP requests or interpret raw status codes.
4. **No ambiguous identity tokens.** PHP-issued session tokens and Supabase Auth tokens are distinct credential types; never interchange them.
5. **Explicit result states.** Represent loading, success, empty, offline, stale, unauthorized, forbidden, validation, conflict, rate-limit and retryable server failure distinctly.
6. **Account-scoped data.** Cache keys, outbox records and async results must be bound to the authenticated account/session generation.
7. **Idempotency for retryable writes.** A retry must not duplicate messages, rewards, orders or membership changes.
8. **Privacy is a server-side authorization rule.** Client-side hiding is not access control.
9. **Feature boundaries preserve current navigation.** Moving a widget does not authorize moving its menu entry or changing the Messaging and YOU & ME placement.
10. **Contracts precede integration.** Provider, backend, database and package choices remain gated by WP00 and the relevant work packages.

## 4. Proposed module map

These paths are proposed and may be adjusted after the next fresh source review.

| Module | Owns | May depend on | Must not own |
|---|---|---|---|
| `app/bootstrap` | startup, configuration validation, dependency assembly, app root | core configuration, theme | feature business rules or raw persistence |
| `app/navigation` | route names, page construction, approved menu placement | feature public page widgets | feature data or server authorization |
| `core/result` | typed operation result and error taxonomy | Dart only | HTTP or Flutter UI |
| `core/session` | session state, token type, account generation, logout semantics | auth repository interface, secure storage adapter | Supabase/PHP token conversion |
| `core/network` | HTTP transport, timeout, serialization, API origin | validated config, session provider | screen-specific business rules |
| `core/persistence` | preferences, secure storage and local database adapters | platform packages | canonical remote ownership |
| `features/messaging` | messages UI, message repository, local outbox and sync state | session, network contract, media grants when approved | group membership authority or wallet |
| `features/social` | YOU & ME, profile presentation, discovery/follow/story interfaces | profile/privacy contracts | unrestricted phone/contact discovery |
| `features/groups` | group/channel/community/page experiences | membership and moderation contracts | global identity authority |
| `features/games` | game catalog, practice, question bank, progress presentation | game domain contracts | wallet ledger or client-authoritative competition |
| `features/gold` | wallet/store presentation and purchase flow UI | canonical ledger/order contracts | client-side balance authority |
| `features/advertising` | placements, consent presentation, campaign UI | ad-provider and verification contracts | ad tracking without consent |
| `features/notifications` | inbox/preferences/device UI | device and push contracts | raw device-token persistence in widgets |
| `shared/design_system` | tokens, shared components, motion primitives | Flutter | feature-specific business state |

## 5. Cross-cutting type contracts

The following are proposed shapes, not current source declarations.

### 5.1 Operation result

```dart
sealed class AppResult<T> {
  const AppResult();
}

class AppSuccess<T> extends AppResult<T> {
  const AppSuccess(this.value);
  final T value;
}

class AppFailure<T> extends AppResult<T> {
  const AppFailure(this.failure);
  final AppFailureInfo failure;
}

class AppFailureInfo {
  const AppFailureInfo({
    required this.code,
    required this.messageKey,
    required this.retryable,
    this.retryAfter,
    this.correlationId,
  });

  final String code;
  final String messageKey;
  final bool retryable;
  final Duration? retryAfter;
  final String? correlationId;
}
```

Rules:
- UI localizes `messageKey`; transport text is not shown directly.
- Never put OTPs, tokens, private message content or sensitive payloads in error logs.
- Do not use a generic `false` result for unauthorized, offline and validation errors.

### 5.2 Session boundary

Proposed public abstraction:

```dart
abstract interface class SessionRepository {
  Future<AppResult<SessionSnapshot>> restore();
  Future<AppResult<SessionSnapshot>> requestOtp(OtpRequest request);
  Future<AppResult<SessionSnapshot>> verifyOtp(OtpVerification verification);
  Future<AppResult<void>> logout({required LogoutMode mode});
  Stream<SessionSnapshot> get changes;
}
```

`SessionSnapshot` should expose only the minimum UI-safe state: authenticated/unauthenticated/restoring, account identifier in a non-secret form, session generation and expiry metadata. It must not expose raw bearer tokens to widgets.

Unresolved: exact secure-storage package and remote revocation endpoint remain gated. PHP session token and Supabase token must use separate typed adapters and headers.

### 5.3 Repository result and pagination

Proposed collection response:

```dart
class PageResult<T> {
  const PageResult({
    required this.items,
    required this.hasMore,
    this.nextCursor,
    this.serverRevision,
  });

  final List<T> items;
  final bool hasMore;
  final String? nextCursor;
  final String? serverRevision;
}
```

Cursor values are opaque. Do not invent offsets or claim server pagination when the endpoint only returns a bounded list.

### 5.4 Offline write state

Proposed states: `draft`, `queued`, `sending`, `sent`, `failedRetryable`, `failedPermanent`, `cancelled`.

Every retryable command needs a stable client-generated idempotency key, account/session generation, creation timestamp and payload schema version. Server acceptance and delivery/read status are separate facts.

## 6. Feature interfaces

### 6.1 Messaging

Proposed interface:

```dart
abstract interface class MessagingRepository {
  Future<AppResult<PageResult<MessageSummary>>> loadConversations(PageRequest page);
  Future<AppResult<PageResult<Message>>> loadMessages(ConversationId id, PageRequest page);
  Future<AppResult<QueuedMessage>> sendMessage(SendMessageCommand command);
  Future<AppResult<void>> retryOutbox();
  Stream<MessagingEvent> watchConversation(ConversationId id);
}
```

Ownership:
- UI owns rendering and user intent.
- Repository owns cache, outbox, deduplication and sync orchestration.
- PHP backend (Phase 1 direction) must authenticate and authorize sender, recipient and conversation membership.
- Server message ID and accepted timestamp are authoritative after server acknowledgement.

Out of scope until separate approval: attachments, push, realtime delivery, typing indicators, read receipts and end-to-end encryption claims. Preserve the existing Messaging entry point and placement.

### 6.2 Profile and YOU & ME

Proposed interfaces:
- `ProfileRepository`: read/update private self-profile and read privacy-filtered public profile.
- `SocialGraphRepository`: follow/unfollow, list followers/following, block/unblock and discoverability-aware search.
- `StoryRepository`: create/list/expire/delete story with explicit audience and media authorization.

Required rules:
- Private self-profile DTO must not be reused as public profile DTO.
- Phone lookup and contact discovery require explicit opt-in and server-side consent enforcement.
- Block rules take precedence over follow, search, feed, messaging and invitations.
- Local sample profiles/stories/follows must be labelled or replaced only when real server data is available.
- Preserve YOU & ME placement and current approved page role.

### 6.3 Games and progression

Proposed interfaces:
- `GameCatalogRepository`: catalog and availability.
- `PracticeProgressRepository`: local/offline practice progress and checkpoints.
- `CompetitiveSessionRepository`: server-created competitive sessions, authoritative answer validation and final result.
- `QuestionBankRepository`: versioned curated question content and editorial metadata.

Rules:
- Practice score, best session score, cumulative points, XP, Gold and competitive rating are distinct fields.
- Client-generated practice progress is not a competitive leaderboard result.
- Competitive result and reward must be server-authoritative and idempotent.
- Checkpoint writes are versioned and account-scoped.
- Question-bank content requires editorial review; structural validation alone is not fact verification.

### 6.4 Gold, wallet, store and rewards

Proposed interfaces:
- `WalletReadRepository`: read canonical ledger-derived balance and transactions.
- `StoreCatalogRepository`: list purchasable items and entitlement metadata.
- `PurchaseRepository`: create/verify purchase and expose order state.
- `RewardClaimRepository`: submit eligible reward claim with idempotency key.

Rules:
- UI never calculates authoritative Gold balance or grants Gold.
- Wallet ledger has exactly one canonical writer, still requiring owner decision across PHP/Supabase boundaries.
- Amounts use integer minor units and currency is explicit.
- Purchase verification, refunds and subscription state require trusted provider/server evidence.
- Ads/rewarded ads must not directly credit client-controlled balance.

### 6.5 Notifications and media

Proposed interfaces:
- `NotificationPreferencesRepository`: separate in-app preference, OS permission and server push consent.
- `DeviceRegistrationRepository`: register/rotate/revoke device token after authenticated consent.
- `NotificationInboxRepository`: account-scoped inbox and read state.
- `MediaUploadRepository`: create upload intent, upload, finalize and query moderation/availability state.

Rules:
- Device tokens and private media grants never live in widget code.
- A notification is not proof that a message was delivered or read.
- Media access requires authenticated, scoped, revocable grants and server authorization.
- No push/realtime provider is assumed to exist.

## 7. Dependency direction and forbidden edges

Allowed direction:

```text
UI widgets
  -> feature application/controller layer
    -> feature repository interface
      -> core session/network/persistence abstractions
        -> concrete adapters (PHP API, local store, approved provider)
```

Forbidden:
- Widget -> raw HTTP client.
- Widget -> SharedPreferences for domain records.
- Feature A -> private state class of Feature B.
- UI -> direct SQL/Supabase table access.
- Gold UI -> direct balance mutation.
- Game UI -> direct competitive rating/reward mutation.
- PHP token -> Supabase Auth token slot.
- Local follows/contacts -> public discoverability without server consent.
- Any client-only check as a substitute for server authorization.

## 8. Compatibility and migration rules

1. Keep current route names and menu positions stable.
2. Preserve SharedPreferences keys and serialized payload shape during pure extraction.
3. If persistence migration is separately approved, use dual-read/controlled-write only with a documented rollback and account isolation.
4. Version API DTOs when a breaking shape change is unavoidable.
5. Ignore unknown optional response fields; fail safely on missing required identity/authorization fields.
6. Use explicit timezone/UTC semantics for server timestamps.
7. Treat pagination cursors as opaque.
8. Make retryable commands idempotent.
9. Do not silently downgrade an authorization failure to local success.
10. Keep local-only/sample content distinguishable from server-confirmed content.

## 9. Contract ownership and unresolved decisions

| Contract | Proposed owner | Blocking decision |
|---|---|---|
| Identity/session | Product owner + backend/security | PHP-first Phase 1 accepted; token lifecycle and secure storage implementation remain gated |
| Messaging | Messaging owner + backend | Server authorization, membership and delivery semantics |
| Profile/social | Social owner + privacy/security | Consent, block precedence, discoverability and canonical writer |
| Groups/pages | Community owner + moderation | Membership authority, roles, ownership transfer and lifecycle |
| Games | Games owner | Competitive service authority, question editorial owner and reward boundary |
| Wallet/purchases | Finance/product + backend | One canonical ledger and purchase verification provider |
| Notifications/media | Platform/security | Push/media providers, consent and lifecycle |
| Design system | UX/accessibility owner | Token ownership, animation budget and reduced-motion behavior |

No unresolved decision may be silently filled with an invented provider, production host, credential or database authority.

## 10. Implementation sequence after explicit authorization

1. Create `core/result` types and unit-independent error taxonomy.
2. Create app configuration and bootstrap composition boundary.
3. Create typed session abstraction without exposing tokens to UI.
4. Create repository interfaces for one feature at a time.
5. Extract current UI into same-library parts first (WP-12), then migrate one feature to independent library.
6. Implement adapters only after data ownership, endpoint and authorization gates pass.
7. Wire Messaging, YOU & ME, games and Gold separately; never combine domain integrations into one large commit.
8. Perform authorized integration verification only after owner lifts the hold.

## 11. Acceptance criteria

A future implementation must demonstrate:
- Each domain has one documented authoritative writer.
- UI depends on feature interfaces, not transport or storage internals.
- Session tokens are typed, protected and account-scoped.
- Error and offline states are explicit and user-comprehensible.
- Retryable writes have idempotency and durable account-scoped outbox behavior.
- Messaging, YOU & ME, game and Gold contracts remain distinct.
- Privacy/block/authorization rules are enforced server-side.
- Existing approved navigation and visual identity remain intact.
- No feature is described as live/server-backed without evidence.
- Every contract change has compatibility notes and rollback guidance.

## 12. Explicit non-actions

This is a documentation-only contract proposal. No Flutter/PHP source, asset, dependency, Android configuration, database schema/data, migration, Auth, RLS, Storage, Realtime, provider, secret, account, message, wallet, score, notification, media object, workflow or production setting was changed. No tests, Flutter analysis, app execution, PHP/Composer command, SQL operation, profiling, workflow dispatch, APK/AAB build, deployment or store submission was performed. No release gate is marked passed. The owner's hold remains active; `main` remains untouched.
