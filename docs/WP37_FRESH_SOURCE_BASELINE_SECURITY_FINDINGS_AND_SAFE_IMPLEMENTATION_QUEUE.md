# Gapino — WP-37 Fresh Source Baseline, Security Findings and Safe Implementation Queue

Date: 2026-12-26
Branch: `design/no-ci-completion`
Status: read-only source audit and implementation sequencing. No application source or service was changed.

## 1. Scope and hard constraints

This work package records a fresh static inspection of the current branch and translates the findings into a safe, ordered implementation queue.

The owner hold remains active:
- no Flutter tests, Flutter analysis, app execution, PHP/Composer execution or QA;
- no APK/AAB build, workflow dispatch or release action;
- no SQL, migration, schema, RLS, policy, grant, trigger, bucket, Auth or production-data mutation;
- no provider, secret, domain, hosting or production configuration change;
- `main` remains untouched.

All source hashes below are read-only anchors and must be refreshed before a later source edit. This document does not certify runtime behavior.

## 2. Fresh source baseline

| Path | Blob SHA | Static observation |
|---|---|---|
| `lib/main.dart` | `b6c1fdc7c77aa4d29f4c82dfc4b240d786eed109` | Main app composition, theme and route entry points; large shared file requiring serialized edits. |
| `lib/api_service.dart` | `1fd34cf1bf53495d2a2ec219c4ff7646662469b5` | PHP API client, OTP, bearer token, local message cache and offline outbox. |
| `lib/widgets/gapino_visual_background.dart` | `dc286d6e42aed9b3558a37036c4574dfb7a60ee2` | Shared background, ambient light wash and particle animation; motion toggle and platform reduced-motion checks exist. |
| `lib/features/you_and_me_page.dart` | `395143c4d7e036341c2671dfd84f91db9bce03d1` | YOU & ME currently persists profile, follow selections, stories and live preferences locally. |
| `lib/games/mind_arena.dart` | `fa07443915b5e58c926fbaa2964e84875adf77a5` | Local game/question/progression implementation; no server-authoritative competition is established by this file. |
| `backend/public/index.php` | `07c88fa54e5c1a02b8d73065a57ccab73f00d6ad` | PHP OTP and API routes; PHP-issued HS256 bearer token and database-backed user lookup. |
| `backend/README.md` | `09e7f8e8246a83cc777a6c687f7421e69d1c6ea0` | Explicitly labels backend a development foundation, not production-approved. |
| `pubspec.yaml` | `daa477db8c2f9e27d86c9ab8279d274e425277b3` | Declares `http` and `shared_preferences`; no secure-storage dependency in this snapshot. |
| `.github/workflows/build-apk.yml` | `4d72d67fbed16b6bcafabb98730166422c728828` | Workflow has push/PR path filters and manual dispatch; do not dispatch under current hold. |

## 3. Confirmed security and product findings

### F-01 — Legacy bearer token is stored in ordinary preferences

Observed in `lib/api_service.dart`:
- `verifyOtp` persists `gapino_token` through SharedPreferences.
- `restore` reads that value and restores the local user snapshot.
- No server validation is performed by `restore` itself before local authenticated state is reconstructed.
- `pubspec.yaml` has no secure-storage package in the inspected snapshot.

Impact: SharedPreferences is not an appropriate production credential vault, and a locally restored user object is not proof of a currently valid server session.

Required sequence:
1. Approve a maintained secure-storage package and platform support.
2. Define a backward-compatible one-time migration and rollback behavior.
3. Validate the migrated credential against the existing PHP `GET /v1/me` contract before treating the session as authenticated.
4. Keep outbox flushing disabled until validated account/session bootstrap completes.
5. Remove the legacy preference only after successful migration and verification.
6. Do not execute migration or add the dependency without the relevant source-change and final-verification permissions.

### F-02 — PHP bearer token is stateless in the reviewed baseline

Observed in `backend/public/index.php`:
- `tokenFor` issues an HS256 JWT with a seven-day expiry.
- `auth` verifies the JWT and then looks up the user row.
- The reviewed code does not establish a per-device server session registry or a revocation lookup.
- `GET /v1/me` returns the authenticated user DTO.

Impact: client-side token clearing is not equivalent to server-side session revocation. A valid unexpired token remains usable unless the server has another revocation mechanism.

Required sequence:
1. Confirm actual deployed database and hosting inventory before any schema proposal becomes an executable migration.
2. Specify server-side session identity, expiry, revoke-current and revoke-other-session semantics.
3. Review OTP challenge consumption and session creation as a single server-side lifecycle.
4. Keep PHP JWT and Supabase access-token trust domains separate.
5. Do not apply a schema change or enable Supabase Auth as part of this source-only work.

### F-03 — YOU & ME is currently local-first, not server-backed

Observed in `lib/features/you_and_me_page.dart`:
- profile display name and bio are stored locally;
- follow selections are stored locally;
- text stories are stored as local drafts;
- live audience/comments are local preferences;
- UI messages explicitly identify some saved content as device-local and not yet published/synchronized.

Impact: do not label local state as real follows, published stories, verified audience controls or online profile changes.

Required sequence:
1. Preserve the approved YOU & ME navigation placement and visual design.
2. Introduce repository interfaces only after the authenticated session foundation is ready.
3. Replace local demo data with privacy-filtered server DTOs in a separate, reviewable step.
4. Enforce follow, block, story audience and live-session authorization server-side.
5. Keep local drafts distinct from published server state.

### F-04 — Messaging outbox requires a session-generation boundary

Observed in `lib/api_service.dart`:
- offline messages are persisted in a local queue;
- entries include an owner identifier and client message identifier;
- asynchronous refreshes compare the active owner and token before applying some results.

Risk to address in the implementation design:
- owner identity alone is not a complete session-generation fence when an account signs out and signs back in or when credentials rotate for the same account;
- queue flushing must be gated by successful remote session restoration;
- logout/account-switch cleanup must be explicit and must not silently transmit stale queued data under a new session.

Required sequence:
1. Define a monotonically changing in-memory session generation.
2. Capture owner ID, token identity and generation for each asynchronous operation.
3. Re-check the captured generation before applying results or sending the next queue item.
4. Define whether logout preserves, pauses or deletes pending messages, with explicit user-visible semantics.
5. Add server idempotency and cursor pagination only according to WP-28 contracts.
6. Do not modify real queued data or run message delivery during the current hold.

### F-05 — Motion/accessibility foundation exists; avoid duplicate global effects

Observed in `lib/widgets/gapino_visual_background.dart`:
- particle and ambient light painters are present;
- both shared layers listen to `GapinoMotion.enabled`;
- the code checks Android/system reduced-motion preference through `MediaQuery.disableAnimations` and respects `TickerMode`;
- the global app shell also mounts a light-show overlay.

Follow-up review:
- map which pages already use the shared background and which receive only the global overlay;
- avoid stacking multiple high-blur ambient layers on the same route;
- preserve readability, touch targets, low-end device performance and the explicit reduced-motion path;
- do not change navigation or the approved Messaging/YOU & ME placement.

## 4. Workflow and change-control finding

The inspected workflow file has:
- manual `workflow_dispatch`;
- push filters for `main` and `feature/premium-gapino-redesign`;
- pull-request filters targeting `main`;
- path filters including `lib/**`, assets and dependency manifests.

The working branch is `design/no-ci-completion`. Do not dispatch the workflow. Before any future PR or source commit, re-check the live workflow file and branch/ref state. Documentation-only commits on the current working branch remain the safe path under the current no-build hold.

## 5. Safe implementation queue

| Order | Work package | Files / domain | Gate |
|---|---|---|---|
| 1 | A0.1 credential storage adapter and migration design | `pubspec.yaml`, new session/storage adapter, `lib/api_service.dart` | package choice and explicit source-change approval |
| 2 | A0.2 authenticated bootstrap and server validation | `lib/main.dart`, `lib/api_service.dart`, PHP `/v1/me` | A0.1; deployment contract confirmed |
| 3 | A0.3 session revocation contract and server implementation plan | `backend/public/index.php`, database proposal, session docs | deployed DB inventory and separate DB approval |
| 4 | B1 messaging session-generation fences | `lib/api_service.dart` and focused messaging files | A0.2; WP-28 alignment |
| 5 | C1 profile and YOU & ME repository boundary | `lib/features/you_and_me_page.dart`, API DTO/repository files | A0.2; privacy and block contracts |
| 6 | D1 page-state and motion-overdraw review | background widget and route inventory | independent of backend; keep reduced motion |
| 7 | E1 groups, support, Gold and game integration | feature-owned files | relevant WP-30/32/33/35 contracts and dependencies |

Shared files must be edited serially. Independent documentation and feature-owned files may be reviewed in parallel, but source commits that touch the same dependency chain must not be interleaved.

## 6. Next actionable source-only slice

The first candidate is a narrowly scoped secure-storage adapter and migration seam, but it is not safe to implement until the secure-storage package/platform choice and legacy-token migration behavior are approved. Do not silently add a package, change token semantics, or alter backend/database state.

Until that gate is resolved, continue with static audits, interface design and non-invasive documentation. All code changes must be re-fetched by SHA immediately before editing, patched in one coherent unit, re-fetched after editing, and reviewed without running analysis, tests or builds.

## 7. Explicit non-actions

No application source, dependency manifest, backend route, database schema, user record, token, provider, secret, production setting, workflow, build artifact, test, runtime session or deployment was changed or executed by WP-37.
