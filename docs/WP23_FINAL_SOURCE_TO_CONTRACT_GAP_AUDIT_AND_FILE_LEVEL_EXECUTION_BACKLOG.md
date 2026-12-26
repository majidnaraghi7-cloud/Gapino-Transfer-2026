# Gapino — WP-23 Final Source-to-Contract Gap Audit and File-Level Execution Backlog

## 1. Purpose and evidence boundary

This document reconciles the current repository source snapshot on `design/no-ci-completion` with WP-00 through WP-22, the final execution blueprint, and the release evidence governance. It converts the remaining work into dependency-ordered, file-level packages.

This is a read-only static audit and planning artifact. It is not a runtime, production, security penetration, legal, or device audit. A source route, screen, schema, asset, or design contract is not proof of an operational service.

The owner's hold remains binding: no Flutter tests or analysis, app execution, PHP/Composer execution, database migration or mutation, workflow dispatch, APK/AAB build, deployment, or store submission. The `main` branch remains untouched. This document and its inventory registration are docs-only changes on `design/no-ci-completion`.

## 2. Source snapshot re-confirmed

| Path | Observed snapshot SHA | Static meaning |
|---|---|---|
| `lib/main.dart` | `b6c1fdc7c77aa4d29f4c82dfc4b240d786eed109` | Large app composition and multiple page/state declarations; decomposition plan remains applicable. |
| `lib/api_service.dart` | `1fd34cf1bf53495d2a2ec219c4ff7646662469b5` | PHP API client, session helpers, message operations, local cache/outbox foundations. |
| `lib/games/mind_arena.dart` | `fa07443915b5e58c926fbaa2964e84875adf77a5` | Mind Room / Brain Arena local game and progress logic. |
| `lib/features/you_and_me_page.dart` | `395143c4d7e036341c2671dfd84f91db9bce03d1` | YOU & ME surfaces with local/sample social state. |
| `lib/widgets/gapino_visual_background.dart` | `dc286d6e42aed9b3558a37036c4574dfb7a60ee2` | Shared image/gradient/particle background and motion toggle primitive. |
| `backend/public/index.php` | `07c88fa54e5c1a02b8d73065a57ccab73f00d6ad` | PHP REST entry point, OTP/JWT and initial messaging/room routes. |
| `backend/README.md` | `09e7f8e8246a83cc777a6c687f7421e69d1c6ea0` | Explicitly calls backend a development foundation, not production-approved. |
| `pubspec.yaml` | `daa477db8c2f9e27d86c9ab8279d274e425277b3` | Flutter dependencies and registered assets; no secure-storage dependency is declared in this snapshot. |

The source SHAs are audit anchors, not assertions that these files have been modified by WP-23. Fetch each file again and re-check its SHA before any later source edit.

## 3. Evidence classification

### 3.1 Present in repository source (not necessarily production-operational)

- Flutter page composition for home, games, messages, Gold/rewards, settings, themes, profile and other surfaces.
- PHP OTP request/verification, PHP-issued HS256 bearer token, `/v1/me`, initial rooms/conversations/messages and subscription-related routes.
- Text-message API client methods, local cache and owner-bound local outbox foundations.
- Local game progress, checkpoints, score history and local reward/cosmetic state.
- Shared visual background, image asset reference, particle layer and a reduced-motion control primitive.
- PostgreSQL schema files and Docker/development scaffolding.

### 3.2 Designed in contracts, not established as implemented

- Secure token-vault migration and server-side session registry/revocation.
- Canonical per-domain data ownership and any eventual PHP/Supabase identity bridge beyond the accepted PHP-first Phase 1 boundary.
- Fully wired messaging UI/repository, robust paginated sync, attachments and media authorization.
- Server-backed profile/privacy/follow graph, feed, groups/channels/pages, moderation and appeals.
- Device registration, push inbox/fan-out, realtime presence, typing/read indicators, stories/live and calls.
- Canonical Gold ledger, verified marketplace/payment/refund flows, advertising campaign operations and seller settlement.
- Server-authoritative competitive sessions, score verification and rewards.
- Search index, recommendation pipeline, support-ticket operations, privacy export/deletion workflows and staff console.
- Production deployment, observability, durable jobs, backup/restore drills and release evidence.

### 3.3 Explicitly not proven

No production host, domain, TLS deployment, live database inventory, real SMS/payment/push/media provider, real online opponent, live social graph, completed device verification, or release artifact is established by this static snapshot.

## 4. File-level delivery backlog

Paths marked **proposed** are targets to create only after separate implementation authorization. They are not represented as existing files.

| Package | Existing source files to re-fetch before edits | Proposed files / areas | Deliverable and dependency |
|---|---|---|---|
| A0 — identity and session foundation | `lib/api_service.dart`, `lib/main.dart`, `backend/public/index.php`, backend auth schema, `pubspec.yaml` | Proposed `lib/core/config/api_config.dart`, `lib/core/auth/session.dart`, `lib/core/auth/session_repository.dart`, `lib/core/storage/secure_token_store.dart`, PHP auth/session service and migration files | First implementation package. Resolve PHP-first Phase 1, HTTPS configuration, secure storage, bootstrap, token separation, session revocation and account-generation fencing before account-bound features. Requires owner/provider/deployment decisions. |
| A1 — canonical ownership and data contracts | `backend/database/schema.sql` (or actual schema path after fresh tree inspection), `lib/api_service.dart`, Supabase migration files if present | Proposed domain ownership registry and versioned API DTO/repository contracts | One authoritative writer per domain; explicitly settle PHP vs Supabase boundary and Gold ledger owner before writes or migrations. |
| B — messaging and offline synchronization | `lib/api_service.dart`, `lib/main.dart` MessagesPage region, `backend/public/index.php`, backend message schema | Proposed `lib/features/messaging/data/message_repository.dart`, `message_dto.dart`, `message_outbox_store.dart`, `message_sync_coordinator.dart`; PHP message service/routes/schema migrations | Wire existing Messaging screen to authenticated repository; bounded account-scoped outbox, idempotency, cursor pagination, ordering, retry taxonomy and reconnect. Depends on A0/A1. Keep text-only v1 unless media package is approved. |
| C — profile, privacy and YOU & ME | `lib/features/you_and_me_page.dart`, `lib/main.dart`, `lib/api_service.dart`, PHP user/profile routes and schema | Proposed profile/privacy/social repositories, visibility policy DTOs and API services | Replace sample/local-only social claims with consent-aware server-backed profile, discoverability, follow/block and feed. Depends on A0/A1; preserves current YOU & ME and Messaging placements. |
| D — groups, channels, communities, pages and moderation | `lib/main.dart`, `lib/api_service.dart`, `backend/public/index.php`, backend room schema | Proposed group/channel/community/page domain services, membership/role policies, moderation/report/appeal services and migrations | Membership, invitations, roles, publication lifecycle, ownership transfer, reports and appeals. Depends on A0/A1 and authorization policy from C. |
| E — media, notifications, devices and realtime | `lib/api_service.dart`, `lib/main.dart`, `pubspec.yaml`, PHP router and storage configuration | Proposed media upload/grant service, device registry, notification inbox/outbox, realtime adapter and provider adapters | Secure upload/quarantine/grants, token rotation/revocation, push consent/inbox, realtime reconnect and optional presence. Requires provider selection, operational environment and A0/A1; calls/live are separately gated. |
| F — Gold, wallet, marketplace, payments, rewards and ads | `lib/main.dart` Gold/AdCenter regions, `lib/api_service.dart`, `backend/public/index.php`, PHP payment schema, Supabase wallet/store objects | Proposed canonical ledger/order/catalogue/entitlement/reward/ad/seller services and migrations | Resolve canonical ledger owner and provider first; integer minor units, idempotent atomic transactions, verified callbacks, refunds, campaign review and seller operations. Checkout remains disabled while provider verification is absent. Depends on A0/A1 and trust/safety. |
| G — games, progression and competitive integrity | `lib/games/mind_arena.dart`, `lib/main.dart`, game-related local persistence | Proposed game repository, versioned checkpoint store, server competitive-session API and reward adapter | Preserve offline practice; separate score, XP, Gold and session statistics; server-authoritative competitive results and reward issuance. Depends on A0/A1 and F for Gold rewards. |
| H — UX decomposition, visual system and accessibility | `lib/main.dart`, `lib/widgets/gapino_visual_background.dart`, `lib/features/you_and_me_page.dart`, `pubspec.yaml`, all page files identified by fresh tree inspection | Proposed `lib/app/theme/`, `lib/app/navigation/`, `lib/features/*/presentation/` modules; use WP-12 staged `part` extraction before independent libraries | Incrementally reduce main.dart coupling; page-state matrix, RTL, contrast, TalkBack, reduced motion and responsive layouts. Preserve red/white/gold identity, creator credit and six approved navigation destinations. Do not claim visual/performance acceptance before authorized device checks. |
| I — support, security center and privacy center | `lib/main.dart`, `lib/api_service.dart`, PHP auth/router and relevant schema | Proposed support/ticket/recovery services, session/device security services, privacy-request/consent services and staff UI | Help/tickets/appeals, session visibility/revocation, data access/correction/deletion and consent lifecycle. Depends on A0/A1, staff RBAC and operational ownership. |
| J — infrastructure and operations | `backend/README.md`, Docker files, PHP config examples, schema and workflow files | Proposed deployment manifests/runbooks, health/metrics/logging, job workers, backup/restore and incident procedures | Production hosting, DNS/TLS, secrets, SMS/payment/push/storage providers, monitoring, durable jobs and tested restore. Must be separately authorized; no live deployment in this phase. |
| K — final verification and release | All changed source, schema, workflows, assets and store metadata | Release evidence records and signed go/no-go record | Only after owner explicitly lifts the hold: tests, analysis, security/integration/device verification, APK/AAB, signing, staged rollout and store submission. This package is currently blocked. |

## 5. Cross-package dependency graph

1. **A0 identity/session** is the prerequisite for every account-bound remote capability.
2. **A1 canonical ownership** must be settled before any cross-service write, data migration or financial ledger implementation.
3. **B messaging**, **C social/profile**, and **D groups** can be designed in parallel after A0/A1 contracts are fixed; implementation must still serialize shared PHP router/schema and Flutter shared-file edits.
4. **E media/push/realtime** depends on authenticated device/session identity, storage/provider choices, consent and authorization.
5. **F commerce** depends on identity, ownership, finance controls, provider verification and moderation; never activate checkout on a placeholder.
6. **G games** can refine offline practice independently, but online competition and Gold issuance depend on A0/A1/F.
7. **H UX** can prepare component boundaries and state specifications in parallel; shared `main.dart` edits must follow WP-11/WP-12 collision controls.
8. **I support/security/privacy** depends on staff RBAC, session authority, data ownership, retention and operational service ownership.
9. **J operations** must be ready before public activation of any remote capability.
10. **K release** remains locked until all evidence gates are explicitly authorized and independently satisfied.

## 6. Shared-file collision and edit protocol

High-impact shared files: `lib/main.dart`, `lib/api_service.dart`, `backend/public/index.php`, backend schema/migrations, `pubspec.yaml`, and the shared visual background widget.

For every future source edit:
1. Fetch the exact target-branch file and record its current blob SHA.
2. Identify dependent packages and concurrent edits in WP-11/WP-13.
3. Make one narrowly scoped, reversible change.
4. Re-fetch the file and verify the resulting content/SHA.
5. Record affected routes, APIs, schema and rollback.
6. Do not overlap commits that alter the same shared file.
7. Do not run any test, analyzer, app, PHP, Composer, SQL, build or workflow until the owner separately authorizes that class of action.

## 7. Decisions required from the product owner

- Confirm the canonical identity authority beyond the accepted PHP-first Phase 1.
- Confirm authoritative data owner for profiles/social, groups, messages, media, wallet/Gold, marketplace and game competition.
- Select and contract SMS, payment, push, object-storage, realtime/call and hosting providers.
- Confirm production jurisdiction, privacy notices, retention, age policy, moderation staffing and support service levels.
- Confirm marketplace transaction model (classified enquiry versus platform-mediated payment) and seller eligibility.
- Confirm release channels, signing ownership, store metadata and staged rollout controls.

No decision is silently inferred in this backlog.

## 8. Priority queue for the next authorized implementation window

**First wave:** A0 + A1 decisions and safe foundation; H's non-invasive module/token preparation may proceed in parallel only where it does not touch shared files being edited by A0.

**Second wave:** B + C + D, each with its own API/repository boundary and serialized shared-file integration.

**Third wave:** E, then F, then G online competition/reward integration; offline game and UX refinements can be prepared independently.

**Fourth wave:** I + J operationalization, followed by K only after explicit release authorization.

## 9. Product and navigation invariants

- Preserve the approved six primary destinations: Home, Games, Gold & Rewards, Profile, Settings and Themes.
- Preserve the already-approved placement of Messaging and YOU & ME; do not treat their placement as an unresolved defect.
- Preserve the red/white/gold identity, approved G/crown/diamond logo direction, and exact creator credit `Majid Naraghizadeh`.
- Keep the shared background and particle motion visually subordinate to content; maintain reduced-motion and readability options.
- Do not misrepresent local/sample data as server-backed or a local opponent as a real online player.
- Keep checkout disabled until a real provider and verified callbacks exist.

## 10. Explicit non-actions and status

WP-23 adds only this planning document and its inventory registration. It does not modify application source, backend source, schema, database state, user/device data, secrets, providers, workflows, production settings or store assets. No tests, analysis, execution, PHP/Composer, SQL, profiling, workflow dispatch, APK/AAB build, deployment or store submission is performed.

The release evidence gates remain **not approved**. This backlog does not mark any package complete or claim production readiness.

## 11. Reconciled documents

WP-09 through WP-22; WP-10 file-by-file runbook; WP-11 shared-file impact map; WP-12 main.dart decomposition plan; WP-13 module contracts; WP-14 local data/account isolation; WP-15 messaging sync; WP-16 notifications/realtime/calls; WP-17 marketplace; WP-18 search/discovery; WP-19 loyalty/rewards; WP-20 support; WP-21 personal security; WP-22 privacy/data rights; `docs/GAPINO_FINAL_EXECUTION_BLUEPRINT.md`; and `docs/RELEASE_CANDIDATE_EVIDENCE_REGISTER_AND_GO_NO_GO_GOVERNANCE.md`.
