# Gapino Final Remediation Bundle
## Purpose
This is the central, version-controlled register for corrections identified during Gapino's static code, architecture, Supabase, security, and product reviews. It is designed so the owner can invoke one coordinated final pass instead of rediscovering and applying findings individually.

## One-call trigger
At the end of development, the owner can say in ChatGPT:
**«اجرای بستهٔ اصلاحات نهایی گپینو»**

Treat that exact phrase as a request to:
1. Read this file and every linked review document listed below.
2. Refresh the current branch/repository state and inspect the affected files and live configuration read-only.
3. Build a dependency-ordered change plan from all OPEN and BLOCKED items.
4. Apply all safe, approved source-code/documentation corrections in coherent batches, without touching `main`.
5. Stop before any action requiring a separate approval, production data mutation, credential/provider change, or irreversible operation.
6. Verify each change by fetching the changed files and reviewing diffs. Do not claim runtime correctness from static inspection.
7. Produce a closure report listing fixed, deferred, blocked, and unverified items.

The phrase is a conversational trigger for this coordinated workflow; it is not itself an executable database command or a pre-authorized production migration.

## Execution constraints (currently active)
- Work on branch: `design/no-ci-completion`. Keep `main` untouched.
- Until the owner explicitly lifts the restriction, do not run tests, app execution, Flutter analysis, builds, APK generation, or manual GitHub Actions workflows.
- Avoid commits that trigger automated CI/build workflows. If a workflow could run automatically, inspect and contain that risk before committing.
- Supabase production database is read-only for this work. No DDL/DML, migration application, policy/function/trigger changes, grants/revokes, Auth settings, SMS provider setup, signing-key changes, or storage-bucket visibility changes without separate explicit approval.
- Never put service-role keys, JWT secrets, signing keys, OTP secrets, or other credentials in the client or repository.
- A static review is not a penetration test or runtime verification.

## Prioritized remediation register

### P0 — Security and authorization
| ID | Finding / required correction | Current status | Execution notes |
|---|---|---|---|
| SEC-01 | Private Supabase helper functions call `auth.uid()` without schema qualification while their function search_path is restricted to `pg_catalog, pg_temp`. Review all affected function bodies and qualify the reference as `auth.uid()` (schema-qualified) while retaining the restricted search_path. | OPEN — documented | Recheck every helper and dependent trigger/policy; prepare migration only after approval. |
| SEC-02 | `conversation_members_update_self_read` constrains user_id but not conversation_id/role. If UPDATE is ever granted, prevent self-promotion and membership reassignment; prefer narrowly scoped RPC/column privileges. | BLOCKED — currently no authenticated table-level UPDATE privilege | Must be fixed before granting any UPDATE capability. |
| SEC-03 | UPDATE policies exist for group/channel memberships and messages, but authenticated currently lacks table-level UPDATE privilege on these tables. | OPEN — capability gap | Decide intended product operations first; use narrow RPC/column privileges, not broad table UPDATE. |
| SEC-04 | Review `follows_update_recipient`: ensure follower identity is immutable and only intended recipient-controlled fields can change. Effective UPDATE privilege was not established in the earlier review. | OPEN — needs privilege recheck | Inspect current policy, grants, triggers, and intended follow-state transitions. |
| SEC-05 | Broad table-level privileges include TRUNCATE/REFERENCES/TRIGGER on multiple public tables for anon/authenticated; RLS does not protect TRUNCATE. | OPEN — requires approved privilege design | Recheck effective grants and default privileges; propose least-privilege revoke plan. Do not apply without approval. |
| SEC-06 | Future public tables inherit risky default privileges (including TRUNCATE/REFERENCES/TRIGGER) for anon/authenticated from postgres default ACL. | OPEN — requires approved default-privilege plan | Review owner-specific defaults and future-object creation process; no grant/revoke until approved. |
| SEC-07 | Validate all SECURITY DEFINER function EXECUTE grants and PUBLIC defaults; previous query did not establish effective global function EXECUTE defaults. | OPEN — incomplete evidence | Query pg_proc/ACL/default privileges; minimize exposure and retain safe ownership/search_path. |
| SEC-08 | Review reward/gold purchase idempotency race: duplicate-request check occurs before wallet lock and is not rechecked after lock in grant/purchase flow. | OPEN — documented concurrency risk | Design transaction-safe idempotency and conflict handling; implement only after migration approval. |

### P0 — Content privacy, media, and reporting (review required)
| ID | Required review/correction | Current status | Execution notes |
|---|---|---|---|
| PRIV-01 | Content RLS review completed: page/member, post, story, likes, channel-post, report and block policies inspected. Remaining decisions include block-aware visibility and page-member access to posts with narrower visibility. | OPEN — findings documented | See `docs/SUPABASE_CONTENT_AND_STORAGE_RLS_REVIEW.md`; integration tests remain deferred. |
| PRIV-02 | Storage review completed: all four buckets are private; post/story/avatar reads are currently uploader-folder-only, which may prevent delivery of media attached to other users' visible content. Design relation-aware authorization; do not make buckets public. | OPEN — design required | See `docs/SUPABASE_CONTENT_AND_STORAGE_RLS_REVIEW.md`; signed URL flow not runtime-tested. |
| PRIV-03 | Reviewed post/story/page/channel policies and `set_follow_status()`; no explicit block predicate was found in these access paths. Define one-way/mutual block semantics and enforce them consistently across follows and content. | OPEN — design and migration required | See `docs/SUPABASE_CONTENT_AND_STORAGE_RLS_REVIEW.md`; no live changes made. |
| PRIV-04 | Reports are reporter-readable and reporter-bound on INSERT, but INSERT does not force `status = 'pending'`; no moderator SELECT path or report trigger was surfaced. Add trusted status control and audited moderator workflow; validate polymorphic target identity. | OPEN — design and migration required | See `docs/SUPABASE_CONTENT_AND_STORAGE_RLS_REVIEW.md`; no live changes made. |

### P1 — Authentication and session lifecycle
| ID | Required correction | Current status | Execution notes |
|---|---|---|---|
| AUTH-01 | Current PHP HS256 token is not a Supabase Auth token. Keep the two token domains separate; verify Supabase JWTs via issuer/JWKS/audience/algorithm/exp/nbf/sub/role checks before trusting them. | DESIGN REQUIRED | Never pass PHP JWT to Supabase APIs. |
| AUTH-02 | Move Android token persistence from plaintext SharedPreferences to secure storage backed by Android Keystore. | OPEN — source change required | Preserve safe migration/logout behavior; do not claim device-level validation until tests are allowed. |
| AUTH-03 | CORS currently allows Authorization and Content-Type; the proposed X-Supabase-Authorization header is not included. | OPEN — contract decision | Change only after confirming actual browser/client route requirements. |
| AUTH-04 | Legacy PHP-to-Supabase account linking must use a purpose-bound, single-use challenge and independently verified PHP and Supabase identities; fail closed on conflicts. | DESIGN ONLY | Do not auto-link on phone-string match. Feature-flag off until fully reviewed. |
| AUTH-05 | PHP stateless 7-day tokens do not support immediate revocation. Design server-side session inventory/version/denylist and distinguish local logout from provider refresh-token revocation. | DESIGN ONLY | All-device logout requires server-side session and provider controls. |

### P1 — Database reproducibility and operations
| ID | Required correction | Current status | Execution notes |
|---|---|---|---|
| DB-01 | Live Supabase schema exists but migration history query returned zero recorded migrations. Capture and review a reproducible baseline for schema, policies, functions, triggers, indexes, publications, and storage policies before future DDL. | OPEN — high priority | Do not assume an empty migration history means an empty database. Do not apply baseline automatically. |
| DB-02 | `reward_claims.reward_id` lacked an independently suitable leading index in the prior review. | OPEN — verify current schema/workload | Consider index only after query-plan/workload review and approval. |
| DB-03 | 28 indexes were reported unused, but tables were empty/no representative traffic. | DEFERRED | Do not drop based on current usage counters alone. |

### P1 — Product and client integration
| ID | Required correction/review | Current status | Execution notes |
|---|---|---|---|
| APP-01 | Confirm Flutter client integration with production-ready backend/auth/storage/push providers; backend README previously described a development foundation and SMS/payment/push/storage were not configured. | OPEN — integration inventory | Do not represent unconfigured providers as operational. |
| APP-02 | Confirm secure offline-first messaging queue, retry/re-send behavior, duplicate prevention, and delivery state. | OPEN — implementation review | Preserve user messages through connectivity interruptions. |
| APP-03 | Confirm marketplace ad creation/management, moderation, support, report handling, and notification flows are fully connected. | OPEN — implementation review | Separate UI presence from working backend capability. |
| APP-04 | Complete both games «اتاق ذهن» and «نبرد نخبگان»: question bank, advanced levels, progress persistence, and endless progression. | OPEN — product completion | Existing user priority is game completion before final visual polish. |
| APP-05 | Apply consistent premium visual identity: red/white/gold; approved G/crown/diamond logo; six main sections; coordinated themes; founder name exactly `Majid Naraghizadeh` in appropriate main/secondary surfaces. | OPEN — design review | Preserve readability and avoid overcrowding. |
| APP-06 | Add dynamic, animated particle motion consistently across pages with smooth performance and a reduced-motion/disable option. | OPEN — design implementation | Motion must not obscure text, controls, menus, or interactive 3D elements. |
| APP-07 | Keep background imagery visible across sections with coordinated contrast and no overlap with navigation or interactive elements. | OPEN — design implementation | Validate layouts after final design freeze. |
| APP-08 | Verify actual Android launcher icon and in-app logo use the approved identity; an in-app logo alone does not satisfy launcher-icon requirement. | OPEN — asset/build-stage verification | Final APK/build is deferred until owner lifts the hold. |


### P0 — Client/API security and local data
| ID | Finding / required correction | Current status | Execution notes |
|---|---|---|---|
| APPSEC-01 | Auth token is stored in SharedPreferences. Migrate to Android Keystore-backed secure storage with safe legacy migration and logout/key-invalidation handling. | OPEN — source/dependency change required | See `docs/CLIENT_BACKEND_STATIC_REVIEW.md`; no device verification yet. |
| APPSEC-02 | Chat outbox and message caches are plaintext JSON in SharedPreferences. Encrypt local message data and define retention/backup policy. | OPEN — design/source change required | Treat queued and cached messages as private content. |
| APPSEC-03 | Logout clears token/user but leaves outbox and message caches. Define secure per-account deletion or encrypted same-account retention; never replay across accounts. | OPEN — design/source change required | Owner ID check currently prevents cross-account auto-send, but local data remains. |
| APPSEC-04 | PHP JWT currently carries sub/iat/exp only and has no server-side session identifier/version. Define strict issuer/audience/purpose/expiry profile and revocation/session strategy. | OPEN — security design required | Keep PHP JWT distinct from Supabase Auth JWT. |
| APPSEC-05 | Phone lookup is rate-limited but does not check profile discoverability/consent. | OPEN — privacy rule required | Define opt-in and anti-enumeration behavior. |
| APPSEC-06 | PHP conversation creation and message sending do not enforce user block relationships. | OPEN — backend correction required | Align with the block semantics decision and Supabase RLS. |

### P1 — Client integration, product completion, and UX
| ID | Required correction/review | Current status | Execution notes |
|---|---|---|---|
| MSG-01 | Message GET routes return SELECT *. Use explicit response columns/DTOs; keep attachments disabled until Storage authorization is ready. | OPEN — API contract change | Preserve membership/public-room checks and idempotent client_message_id behavior. |
| SOCIAL-01 | YOU & ME profile, follows, stories and sample discovery data remain local-only; no media upload integration is present in the inspected page. | OPEN — substantial integration | Connect authenticated APIs and private Storage authorization; label sample data clearly until then. |
| PRODUCT-01 | Ad drafts, moderation tools, notifications, and Gold/purchases are local or disabled; no payment provider is connected. | OPEN — backend integration | Never treat local Gold balance as authoritative value. |
| NAV-01 | Current bottom navigation has five destinations; games are within Discover and Settings/Themes are nested. Reconcile with the six-primary-section requirement. | OPEN — information architecture decision | Confirm final section order before redesign freeze. |
| GAME-01 | Each authored game bank contains 80 questions (8 per stage across 10 stages); endless generator difficulty clamps after 25 additional levels. | OPEN — game design/code review | Extend or intentionally tier difficulty; test generated questions only after hold is lifted. |
| VISUAL-01 | Global light wash and page particle layer can both paint multiple blurred glows. | OPEN — performance verification | Profile low/mid-range Android after build/test hold is lifted; preserve reduced-motion support. |
| ASSET-01 | All four declared asset files exist at exact pubspec paths; verify image quality, dimensions and actual launcher rendering during final build. | PARTIALLY VERIFIED | File presence confirmed; visual/runtime verification deferred. |

## Dependency-ordered final execution sequence
1. Refresh repository and branch; inventory all source, migration, config, and design files.
2. Complete remaining read-only Supabase RLS/storage/content reviews and privilege/function inventory.
3. Resolve architecture decisions for authentication, account linking, session revocation, reporting/moderation, and intended UPDATE operations.
4. Prepare reviewed migration files and rollback/backup plan; stop for explicit approval before any production database change.
5. Apply safe client/backend source corrections in dependency order (secure token storage, JWT boundary checks, API contracts, offline messaging, moderation/report flows).
6. Complete game and product feature gaps.
7. Complete visual/brand consistency and accessibility/reduced-motion behavior.
8. Only after the owner explicitly lifts the hold: run static analysis, tests, integration/security checks, build/APK generation, and final device verification.
9. Produce a closure matrix with evidence and remaining risks; do not label any item complete without verification.

## Related review documents
- `docs/SUPABASE_DATABASE_READINESS_AUDIT.md`
- `docs/SUPABASE_RLS_POLICY_REVIEW_MATRIX.md`
- `docs/SUPABASE_DEFAULT_PRIVILEGES_AND_GRANT_PLAN.md`
- `docs/SUPABASE_TRIGGER_FUNCTION_STATIC_REVIEW.md`
- `docs/SUPABASE_RLS_TRIGGER_CROSS_REVIEW.md`
- `docs/SUPABASE_CONTENT_AND_STORAGE_RLS_REVIEW.md`
- `docs/SUPABASE_RELATIONSHIP_AND_INDEX_AUDIT.md`
- `docs/PHP_AUTH_STATIC_REVIEW.md`
- `docs/PHP_SUPABASE_JWT_VERIFICATION.md`
- `docs/AUTH_BRIDGE_DECISION.md`
- `docs/LEGACY_ACCOUNT_LINKING_PLAN.md`
- `docs/AUTH_API_LINKING_ENDPOINT_CONTRACT.md`
- `docs/ACCOUNT_LINK_SECURITY_AUDIT_DESIGN.md`
- `docs/ACCOUNT_LINK_DATABASE_PRIVILEGES_DESIGN.md`
- `docs/ACCOUNT_LINK_RECOVERY_AND_CONFLICT_POLICY.md`
- `docs/ACCOUNT_SESSION_LIFECYCLE_AND_REVOCATION.md`
- `docs/STORAGE_INTEGRATION.md`
- `docs/PROJECT_COMPLETION_INVENTORY.md`
- `docs/CLIENT_BACKEND_STATIC_REVIEW.md`

## Status semantics
- OPEN: identified, not yet corrected/closed.
- BLOCKED: cannot safely proceed until a prerequisite or approval exists.
- DESIGN ONLY: architecture documented; implementation not authorized or not complete.
- DEFERRED: intentionally postponed until sufficient evidence exists.
- VERIFIED: may be assigned only after the relevant change is independently checked; state the evidence.


### GAME-PROGRESS-01 — Progress is device-local
Game progress, score totals, best scores, and per-game counters are stored in `SharedPreferences`; the inspected paths do not sync to an authenticated backend. Add account-scoped server progress, validated submissions, idempotent round IDs, and an offline pending-event policy. Status: OPEN.

### GOLD-02 — Gold and cosmetic ownership are local authority
The current 120 starting balance, Gold balance, owned cosmetics, equipped styles, achievement badges, and transaction history are local preferences. Cosmetic purchase includes local catalog/price checks and best-effort rollback, but no server-side atomic ledger or cross-device ownership check. Implement an authoritative ledger, atomic debit/grant transaction, idempotency, server catalog pricing, and audit trail. Status: OPEN.

### GAME-02 — Client-awarded Gold can be replayed or manipulated
Multiple mini-games call the shared local `GameScore.add(points)` reward path. Move reward rules and eligibility to the server; require unique event IDs and anti-replay controls. Status: OPEN.

### GAME-03 — Endless difficulty ceiling and local opponent
Endless question difficulty clamps its scaling input to 25 additional levels (around stage 35). Brain Arena's opponent remains a local simulated practice opponent, not online matchmaking. Extend difficulty through designed tiers and preserve accurate local-practice labeling. Status: OPEN.

### NAV-02 — Five current bottom destinations vs six-section product requirement
Current bottom navigation is Home, Messaging, Discover, Gold, Profile; Games is nested under Discover and Settings/Themes are nested. Resolve the six-section IA requirement before navigation changes. Status: OPEN — owner decision required.

Detailed evidence and remediation sequence: `docs/GAMES_GOLD_PROGRESS_STATIC_REVIEW.md`.


### QBANK-01 — Authored question bank structural audit
A source-level structural parse of `lib/games/mind_arena.dart` found 80 authored questions in each bank, eight per stage across stages 1–10; all 160 declarations parsed, with no duplicate prompts within either bank, invalid answer indices, non-four-option entries, or duplicate options detected. This does not certify answer correctness, explanation quality, ambiguity, or difficulty; independent editorial review remains OPEN. Endless generated questions are a separate review item. See `docs/GAME_QUESTION_BANK_STATIC_AUDIT.md`.

### CONTENT-01 — Contradictory explanation in Mind Room
The stage 7 sequence question 3, 8, 18, 38, 78, ? has the correct keyed answer 158, but its explanation says subtract 2 while the worked steps use +2. Correct the wording to add 2. Status: CONFIRMED DEFECT; code change deferred.

### GENERATOR-01 — Endless percentage arithmetic truncation
Mind Room endless generation computes percentage increase with integer division amount * percent ~/ 100; some generated amounts/percentages yield fractional increases (e.g. 125 at 10% gives 12.5 but truncates to 12). Restrict combinations to integral results or use decimal-safe arithmetic and consistent formatting. Status: CONFIRMED DEFECT; code change deferred.

### UI-01 — Duplicate comeback bonus label
The _QuizExperience result card renders the comeback bonus condition twice. Remove one duplicate label. Status: CONFIRMED DEFECT; code change deferred.

Detailed evidence: docs/GAME_QUESTION_CONTENT_AND_GENERATOR_REVIEW.md.
## Game progress and reward recording review

### PROGRESS-01 — Device-local progress
GameScore.loadCoins and recordGame persist game progress, checkpoints, and Gold history in SharedPreferences; no authenticated server synchronization appears in the inspected paths. Treat local progress as non-authoritative for cross-device competition or economic rewards.

### PROGRESS-02 — Unbounded score-recording inputs
GameScore.recordGame does not validate non-negative values or consistency across points, perfect rounds, streak, correct answers, and total questions. Current UI callbacks provide locally generated values, so this is a hardening gap, not proof of a reachable UI exploit.

### REWARD-01 — Zero/negative points still award one Gold
GameScore.add uses max(1, points ~/ 10), so a direct zero/negative call still adds one Gold. Normal inspected game callbacks currently send non-negative values. Reject non-positive scores or award zero; authoritative rewards should be server-side.

### PROGRESS-03 — Unused stage unlock helper
GameScore.unlockStage persists gapino_unlocked_stages but no call site was found in the inspected main.dart; active stage selection derives from completed rounds. Retire the unused path or integrate it intentionally without Gold costs.

Detailed evidence: docs/GAME_PROGRESS_AND_REWARD_STATIC_REVIEW.md.
## Score semantics and legacy game route review

### SCORE-01 — Global best is cumulative, not a best round
GameScore.add increments total and then sets best = total when larger. Thus the global best field tracks cumulative points, while UI calls it “بهترین رکورد” and badge_logic uses it as a single 100-point threshold. Per-game GameProgress.best correctly uses max(previous, current round). Rename the global metric or add a distinct best-session field.

### SCORE-02 — Global played count counts award events
GameScore.add increments played per award call. The exposed KnowledgePage calls it at quiz completion; legacy WordForge calls it for every correct word, MindMatrix per completed level, and CodeBreaker on success. This does not consistently count completed sessions. Separate reward grants from session completion and count each session once.

### ROUTE-01 — Legacy mini-game source remains
CodeBreaker, MindMatrix and WordForge classes remain in lib/main.dart. No constructor/call site for these classes was found in the inspected file; their current route reachability is not established. KnowledgePage is reachable and also awards via GameScore.add. Confirm scope before removal or re-exposure.

Detailed evidence: docs/GAME_SCORE_SEMANTICS_AND_LEGACY_ROUTES_REVIEW.md.
## Achievement and checkpoint persistence review

### CHECKPOINT-01 — Silent partial checkpoint writes
`_saveCheckpoint()` ignores the boolean results of seven SharedPreferences `setInt()` calls. Its caller awaits the helper but does not inspect a status; `_readCheckpoint()` treats a present `_played` key as a complete checkpoint and defaults missing fields to zero. A partial write can therefore be surfaced as a valid-looking incomplete snapshot without raising the save warning. Check every result and use a serialized record or final completion marker.

### CHECKPOINT-02 — Milestone snapshots
Stage-five and stage-ten snapshots are captured once at 10 and 35 completed rounds respectively, matching `_gameMilestones`, and are not overwritten. No threshold defect was established.

### ACH-01 / ACH-02 — Achievement state
Achievement IDs are recalculated from persisted aggregate metrics on load and save; game-specific streak badges use each game's maximum streak. No confirmed unlock-persistence defect was found in the inspected path.

Detailed evidence: docs/GAME_ACHIEVEMENTS_CHECKPOINTS_AND_PERSISTENCE_REVIEW.md.
## Gold ledger and purchase consistency

### GOLD-01 — Reward balance and history are independent writes
`GameScore.add()` updates in-memory coins, starts `_recordGoldTransaction()` without awaiting/checking its result, and separately calls `_saveProgress()`. These use separate queues. A displayed/persisted reward balance can therefore lack its corresponding history entry. Use one idempotent server-side transaction and expose local partial-save state.

### GOLD-02 — Shared reward boundary has no event ID
`add(points)` has no transaction/session ID or duplicate-event guard. The two inspected game widgets have `_saved` flags, but the shared API itself is not idempotent. Require stable event IDs and separate reward issuance from session counting.

### GOLD-03 — Cosmetic purchase is compensating, not atomic
Purchase writes balance, ownership, then history, and attempts rollback after failures. Rollback writes can themselves fail. This is guarded but cannot provide atomicity across local preference keys; migrate to a server transaction.

### GOLD-04 — Gold history is capped at 100
The stored list is a recent-activity view, not a complete ledger. Label it accordingly and keep a durable server ledger for any commercial/transferable value.

Detailed evidence: docs/GOLD_LEDGER_AND_PURCHASE_CONSISTENCY_REVIEW.md.
## Game unlock and checkpoint recovery

### STAGE-01 — Unlock success is not tied to persistence
`unlockStage()` mutates the in-memory set, ignores the boolean from `setStringList`, and returns true. A failed write can look successful until reload. Persist/check a candidate set before publishing in-memory state.

### CHECKPOINT-03 — Checkpoint write results are unchecked
`_saveCheckpoint()` awaits seven setters without checking boolean results. The queue catches exceptions but not unchecked false results; `_readCheckpoint()` accepts a record when only the played key exists and defaults missing fields to zero. Prefer a versioned serialized record or validated completion marker.

### STAGE-02 — Unlock arguments lack domain validation
The method accepts arbitrary game IDs/stages and has an unused amount parameter. No current call site was established in the inspected source; actual reachability is unconfirmed.

Detailed evidence: docs/GAME_UNLOCK_AND_CHECKPOINT_RECOVERY_REVIEW.md.