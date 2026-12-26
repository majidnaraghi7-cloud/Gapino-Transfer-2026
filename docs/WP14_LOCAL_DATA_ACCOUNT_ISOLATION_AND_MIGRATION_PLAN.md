# Gapino — WP-14 Local Data Inventory, Account Isolation and Safe Migration Plan

Date: 2026-12-26
Branch: `design/no-ci-completion`
Status: documentation-only data inventory and migration design. No data or schema operation performed.

## 1. Purpose and safety boundary

WP-14 maps currently observed local persistence keys and defines a safe future path for account-scoped storage, recovery, offline synchronization and migration. It is based on fresh read-only source retrieval. It does not read a live device's private SharedPreferences contents, inspect production user data, or establish that a backend is deployed.

**Current hold remains active.** No migration, database DDL/DML, Auth/RLS/Storage change, data copy/delete, app execution, test, analysis, workflow dispatch or APK/AAB build is authorized or performed.

The objective is to prevent:
- data from one signed-in account appearing in another account;
- local drafts being mistaken for server-confirmed records;
- duplicate messages/rewards/orders after retry;
- destructive upgrade migrations;
- loss of data when a user changes device or reinstalls;
- false promises that local-only data is already backed up.

## 2. Fresh source evidence

The following source snapshots were freshly retrieved:

| File | SHA | Lines |
|---|---|---:|
| `lib/main.dart` | `b6c1fdc7c77aa4d29f4c82dfc4b240d786eed109` | 3,736 |
| `lib/api_service.dart` | `1fd34cf1bf53495d2a2ec219c4ff7646662469b5` | 314 |
| `lib/features/you_and_me_page.dart` | `395143c4d7e036341c2671dfd84f91db9bce03d1` | 1,073 |
| `lib/games/mind_arena.dart` | `fa07443915b5e58c926fbaa2964e84875adf77a5` | 1,309 |

Observed storage APIs are SharedPreferences reads/writes. This is static source evidence only; no actual device values or account records were inspected.

## 3. Observed local key inventory

### 3.1 Theme and settings

| Key | Observed type | Source | Current meaning / caution |
|---|---|---|---|
| `gapino_theme` | String | main.dart | Theme selection; default currently `طلایی`. |
| `gapino_motion_effects` | bool | main.dart | Motion preference; default true. |
| `gapino_notifications` | bool | main.dart | Local in-app preference, not Android OS permission or server push consent. |
| `gapino_sound` | bool | main.dart | Local sound preference. |

These are device/app preferences, not necessarily account-owned data. Preserve their current defaults unless product owner explicitly decides otherwise. A future design must state whether a preference follows the account or remains device-specific.

### 3.2 Identity and session

| Key | Observed type | Source | Risk |
|---|---|---|---|
| `gapino_token` | String | api_service.dart | PHP-issued bearer credential stored in SharedPreferences in current source; sensitive. |
| `gapino_user` | JSON string | api_service.dart | Cached user object; may contain personal fields. |
| `gapino_cache_<owner>_<kind>_<id>` | JSON string | api_service.dart | Cache key includes owner identifier or `anonymous`; ensure no cross-account fallback. |

No Supabase token should be stored in or substituted for the PHP token slot. Token migration to approved secure storage is a separate gated security change, not part of a general data migration.

### 3.3 Messaging and offline outbox

| Key | Observed type | Source | Risk |
|---|---|---|---|
| `gapino_local_messages` | StringList | main.dart | Local message history; local-only state must not be described as server-confirmed. |
| `gapino_outbox` | JSON string | api_service.dart | Queued writes; includes retry/idempotency and account ownership concerns. |

The API service uses a client message identifier in the message flow. Future migration must preserve stable client IDs and idempotency keys; it must never replay a queue under a different account. Sent/accepted/delivered/read are distinct states.

### 3.4 Profile and YOU & ME

| Key | Observed type | Source | Risk |
|---|---|---|---|
| `gapino_profile_display_name` | String | main.dart and you_and_me_page.dart | Shared key read/written in more than one UI area; single ownership needed. |
| `gapino_profile_bio` | String | main.dart and you_and_me_page.dart | Same cross-screen key overlap. |
| `gapino_local_stories` | StringList | you_and_me_page.dart | Local stories; no server backup established. |
| `gapino_you_me_following` | StringList | you_and_me_page.dart | Local following state; not a canonical server social graph. |
| `gapino_live_audience` | String | you_and_me_page.dart | Local audience preference. |
| `gapino_live_comments` | bool | you_and_me_page.dart | Local comments preference. |

The duplicate use of profile name/bio keys is a shared persistence contract, not proof of a bug. Future work must consolidate ownership behind one repository without changing the existing key values until a versioned migration is approved.

### 3.5 Game progress, scores and rewards

Observed keys in `main.dart` include:
- `gapino_coins`
- `gapino_total_score`
- `gapino_best_score`
- `gapino_games_played`
- `gapino_gold_history`
- `gapino_unlocked_stages`
- `gapino_owned_cosmetics`
- `gapino_achievement_badges`
- `gapino_equipped_cosmetic`
- `gapino_equipped_frame`
- `gapino_equipped_badge`
- `gapino_mind_room_played`, `gapino_mind_room_best`, `gapino_mind_room_total`, `gapino_mind_room_perfect`, `gapino_mind_room_streak`, `gapino_mind_room_correct`, `gapino_mind_room_questions`
- `gapino_brain_arena_played`, `gapino_brain_arena_best`, `gapino_brain_arena_total`, `gapino_brain_arena_perfect`, `gapino_brain_arena_streak`, `gapino_brain_arena_correct`, `gapino_brain_arena_questions`
- Dynamic per-game checkpoint keys: `gapino_<gameId>_played`, `_best`, `_total`, `_perfect`, `_streak`, `_correct`, `_questions`.

These values must not be collapsed into one generic score or one wallet balance. Practice progress, competitive rating, cumulative points, best session score, XP and Gold are distinct concepts. Local coins/Gold and reward history are not proof of a server ledger or paid entitlement.

### 3.6 Advertising drafts

Observed dynamic keys in `main.dart`:
- `gapino_ad_<index>_title`
- `gapino_ad_<index>_description`
- `gapino_ad_<index>_contact`
- `gapino_ad_<index>_status`
- `gapino_ad_<index>_duration`

These represent local ad draft/state fields in the inspected source. They must not be represented as published campaigns, server billing, approved advertiser accounts or live ad delivery.

## 4. Data classification and target ownership

| Data domain | Current evidence | Proposed future authority | Local device role |
|---|---|---|---|
| Session credential | PHP token in SharedPreferences | PHP session authority for accepted Phase 1 | Secure credential cache only after approved migration |
| User identity/profile | Local cached user + profile fields | PHP-first identity/profile contract, with ownership decisions explicit | Offline-safe cache and edit draft |
| Messages | Local history + API service/outbox code | Authenticated PHP messaging service | Account-scoped cache and durable outbox |
| Social graph/stories | Local SharedPreferences | Server social/story service only after privacy gates | Draft/cache; local-only state labelled honestly |
| Practice progress | Local keys | Local practice may remain device-local; optional account sync requires approval | Offline-first practice and checkpoint |
| Competitive result | No server authority established in inspected UI | Server-authoritative competitive service | Display cache only |
| Gold/wallet | Local coins/history; separate backend models previously audited | One canonical ledger writer, still unresolved | Read-only balance cache after authority selected |
| Purchases/entitlements | Local cosmetic state + separate payment foundations | Verified purchase/entitlement service | Cache only |
| Theme/accessibility preferences | Local keys | Product decision: device-local by default | Device preference |
| Ad drafts | Local indexed fields | Advertiser campaign service after approval | Draft cache only |

No domain should be migrated to a target authority until its writer is explicitly selected and documented.

## 5. Account isolation contract

Every account-owned local record must carry or be namespaced by:
- stable account identifier (not display name or phone number);
- session generation/version to invalidate stale asynchronous responses;
- record schema version;
- local updated timestamp;
- optional server revision/ETag;
- synchronization state and last error class.

Rules:
1. Anonymous data is not automatically adopted by the first account.
2. On account switch, cancel or fence outstanding requests from the previous session generation.
3. Clear or quarantine previous-account in-memory state before showing the next account.
4. Never load a generic anonymous cache as fallback for an authenticated account.
5. Outbox records are sent only when their owner matches the current authenticated account.
6. Logout revokes or invalidates credentials according to the approved remote session contract; local cache deletion/retention policy is explicit and must not silently erase user-owned drafts.
7. Shared device preferences may remain device-scoped; account preferences must be namespaced.
8. User-visible account export/deletion semantics must be designed separately; local cache purge is not equivalent to server data deletion.

## 6. Proposed versioned storage envelope

For future local structured records, use a versioned envelope concept:

```json
{
  "schema_version": 1,
  "account_scope": "opaque-account-id",
  "session_generation": 12,
  "record_type": "message_outbox",
  "record_id": "stable-client-generated-id",
  "updated_at_utc": "2026-12-26T12:00:00Z",
  "sync_state": "queued",
  "payload": {}
}
```

This is an illustrative contract only. Do not copy this example as a real account ID, record or timestamp. Do not place bearer tokens or secrets inside record payloads.

## 7. Migration strategy: additive, reversible and account-safe

### Phase A — inventory and freeze
- Capture the exact legacy key/type/default/consumer list from the current source SHA.
- Record sample schemas only from source code; never collect user content for documentation.
- Mark each key device-scoped, account-scoped, sensitive or server-owned.
- Do not change any key while the execution hold is active.

### Phase B — repository ownership
- Introduce one persistence repository per domain only after implementation authorization.
- Centralize profile name/bio access to avoid independent writers from main.dart and YOU & ME.
- Keep existing legacy keys readable during the transition.
- Add explicit account scope to new account-owned records.

### Phase C — dual-read, controlled write
- Read new versioned format first; if absent, read legacy format.
- Validate type, bounds, schema version and account scope.
- Write the new format only after successful validation.
- Keep the legacy copy unchanged until reconciliation and rollback gates pass.
- Never silently convert malformed values into a plausible balance, score or profile.

### Phase D — server reconciliation
- Authenticate the account and fetch only records authorized for it.
- Reconcile local drafts with server state using stable IDs, revisions and idempotency.
- Never overwrite newer server data with stale local values.
- Conflicts require explicit domain rules and, where user-authored content is involved, a user-visible resolution path.
- Gold, purchases, competitive scores, social graph and message delivery status must be server-authoritative once their services are approved.

### Phase E — retirement
- Retire legacy keys only after explicit evidence that all supported app versions and data paths no longer need them.
- Keep a documented rollback window.
- Do not delete the legacy copy in the same release that first writes the new format.
- A cleanup must be a separate approved operation with a recovery plan.

## 8. Domain-specific reconciliation

### Messages and outbox
- Keep immutable client message ID across retries.
- Server idempotency response must return the original accepted message for duplicate submissions.
- Preserve queued, sending, accepted/sent, retryable failure and permanent failure distinctions.
- Never move an outbox item across account boundaries.
- Do not claim delivered/read without server or recipient evidence.

### Profile and social data
- Consolidate the duplicate profile-name/bio key ownership behind one repository.
- Keep private self-profile and public profile DTOs separate.
- Local follow/story data must remain clearly local until server sync is implemented and privacy-tested.
- Block and discoverability rules take precedence over cached search/follow suggestions.

### Games
- Preserve existing local practice and checkpoint history during pure migration.
- Do not convert practice score to competitive score.
- Server competitive sessions must be authenticated, validated and idempotent.
- Gold rewards must be granted by the canonical ledger owner, not inferred from local score.

### Gold and purchases
- Treat local `gapino_coins` and cosmetic ownership as untrusted display/cache state.
- Do not import local coin balance into a canonical wallet without a separately approved fraud-aware reconciliation policy.
- Purchases require provider receipt verification and server-side entitlement reconciliation.
- Refunds and reversals must be represented as ledger events, not destructive balance edits.

### Preferences and ads
- Preserve theme and reduced-motion choices through migration.
- Separate local notification preference, Android OS permission and server push consent.
- Keep ad drafts separate from submitted/approved/live campaigns and billing records.

## 9. Backup, recovery and portability

- Device-local SharedPreferences is not a cross-device backup.
- Server backup/restore is meaningful only after a production data owner, retention policy, encryption, backup schedule and restore evidence exist.
- User-facing export must distinguish server records from device-only drafts and caches.
- Reinstall recovery should restore only authenticated server-owned records; local-only records may be unrecoverable unless the product separately provides a safe export/backup path.
- A backup is not considered proven until a restore exercise is completed under explicit authorization.
- Do not promise zero data loss or cross-device recovery before measured recovery evidence exists.

## 10. Migration risk register

| Risk | Impact | Preventive control | Stop condition |
|---|---|---|---|
| Cross-account cache leakage | Severe privacy breach | Account namespace + session generation | Any record owner mismatch |
| Outbox replay under wrong account | Message disclosure/duplication | Owner check + idempotency | Missing owner or client ID |
| Gold balance imported from local state | Financial inconsistency | Canonical ledger decision | Ledger authority unresolved |
| Profile key has multiple writers | Lost updates | One repository owner | Competing write paths remain |
| Old app version writes legacy keys | Data divergence | Compatibility window/version policy | Unsupported version behavior unknown |
| Partial migration | Data loss/inconsistent state | Dual-read, controlled write, rollback | Validation/reconciliation incomplete |
| Device loss/reinstall | Local-only data loss | Honest backup/export policy | No tested restore evidence |
| Sensitive token copied into general data store | Account compromise | Separate secure credential handling | Secure-storage decision not approved |

## 11. Owner decisions required before implementation

1. Which preferences remain device-scoped and which follow the account?
2. What is the approved secure credential storage package and rotation/revocation lifecycle?
3. Which server owns canonical profile, message, social, game and wallet data?
4. What is the retention policy for local message cache and failed outbox entries?
5. Should practice progress remain device-only or be optionally account-synced?
6. What is the explicit policy for anonymous/local data when a user signs in?
7. Which user export and account deletion guarantees will the product support?
8. What backup RPO/RTO and restore evidence will be required before launch?

No default answer is silently assumed for these product/security decisions.

## 12. Future implementation gates

- **G0:** owner approves the data ownership and migration policy.
- **G1:** identity/session and account isolation contract is approved.
- **G2:** per-domain repository interfaces and schema versions are approved.
- **G3:** migration is additive, reversible and does not delete legacy data.
- **G4:** server reconciliation and idempotency are proven in an authorized non-production environment.
- **G5:** account-switch, logout, offline, reinstall and recovery scenarios are verified.
- **G6:** restore/export/deletion evidence is reviewed and release owner signs off.

No gate is passed by this document.

## 13. Explicit non-actions

This is a documentation-only static inventory and migration plan. No user/device preference values, tokens, messages, profiles, stories, game records, coins, purchases or ad drafts were read or modified. No Flutter/PHP source, asset, dependency, Android configuration, database schema/data, migration, Auth, RLS, Storage, Realtime, provider, secret, account, message, wallet, score, notification, media object, workflow or production setting was changed. No tests, Flutter analysis, app execution, PHP/Composer command, SQL operation, profiling, workflow dispatch, APK/AAB build, deployment or store submission was performed. No release gate is marked passed. The owner's hold remains active; `main` remains untouched.
