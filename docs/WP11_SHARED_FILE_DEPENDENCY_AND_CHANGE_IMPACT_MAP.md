# Gapino — WP-11 Shared-File Dependency, Change-Impact and Collision-Control Map

Date: 2026-12-26
Branch: `design/no-ci-completion`
Status: documentation-only static dependency map. No source, runtime, database or provider changes.

## 1. Purpose and evidence boundary

WP-11 identifies high-coupling files, observed cross-file references, likely change-impact boundaries, safe edit sequencing and collision controls. It is based on fresh read-only retrieval of the current branch versions of the files listed below. Counts are literal text-occurrence counts from those retrieved snapshots, not compiler dependency analysis, runtime call graphs or proof of behavior.

This document does not assert that a proposed module exists, that a feature is integrated, or that a static reference is an executed call. Before any future edit, fetch the exact file again and recompute the impact against the then-current branch.

## 2. Source snapshot register

| Path | Retrieved SHA | Lines | Import declarations | Static observations |
|---|---|---:|---:|---|
| `lib/main.dart` | `b6c1fdc7c77aa4d29f4c82dfc4b240d786eed109` | 3,736 | 9 | 24 SharedPreferences occurrences; 18 GameProgress; 62 GameScore; 7 MessagesPage; 2 YouAndMePage; 1 MindRoom; 1 BrainArena; 2 GapinoVisualBackground; 5 GapinoMotion |
| `lib/api_service.dart` | `1fd34cf1bf53495d2a2ec219c4ff7646662469b5` | 314 | 4 | 10 SharedPreferences occurrences; API_BASE_URL, Authorization, rooms, conversations and messages references |
| `lib/games/mind_arena.dart` | `fa07443915b5e58c926fbaa2964e84875adf77a5` | 1,309 | 4 | MindRoom, BrainArena and SharedPreferences references |
| `lib/features/you_and_me_page.dart` | `395143c4d7e036341c2671dfd84f91db9bce03d1` | 1,073 | 2 | YouAndMePage and SharedPreferences references |
| `lib/widgets/gapino_visual_background.dart` | `dc286d6e42aed9b3558a37036c4574dfb7a60ee2` | 338 | 2 | GapinoVisualBackground and GapinoMotion references |
| `backend/public/index.php` | `07c88fa54e5c1a02b8d73065a57ccab73f00d6ad` | 138 | 0 | Authorization, rooms, conversations and messages route/identifier references |
| `pubspec.yaml` | `daa477db8c2f9e27d86c9ab8279d274e425277b3` | 37 | n/a | Package and asset manifest |

These SHAs identify the retrieved source snapshots at the time of this documentation pass. They are not guarantees that the files will remain unchanged.

## 3. Shared-file risk tiers

### Tier 1 — very high change impact

**`lib/main.dart`**
- A 3,736-line application composition file.
- Contains references to the approved Messages and YOU & ME surfaces, game surfaces, shared visual background, motion helpers, local preferences and game score/progress state.
- A change can affect navigation, screen construction, state lifecycle, persistence, animations and unrelated screens.
- Static snapshot contains no literal `ApiService` reference. This supports the previously documented finding that the active app shell is not visibly wired to that API service in this file; it does not prove that no other integration exists elsewhere.

**Collision rule:** do not allow parallel edits to `main.dart`. Extract one narrow responsibility at a time behind an adapter, preserving routes and existing Messaging/YOU & ME placement. Every proposed extraction requires caller inventory and compatibility review.

### Tier 2 — cross-domain persistence and transport

**`lib/api_service.dart`**
- 314 lines; imports HTTP and SharedPreferences.
- Contains API base URL, Authorization, room, conversation and message identifiers.
- Changes can affect OTP/session behavior and multiple API consumers.
- It must not be refactored simultaneously with PHP route semantics or the session authority decision.

**Collision rule:** API contract first, then adapter, then caller migration. Keep legacy behavior explicit until all callers are inventoried. Never move PHP tokens into Supabase credential headers.

**`backend/public/index.php`**
- 138 lines in the retrieved snapshot and contains route dispatch/handlers associated with rooms, conversations and messages.
- A central route file creates route-collision and authorization-regression risk.
- Its small line count is not evidence of low impact.

**Collision rule:** one backend route owner at a time; separate route registration from domain logic where approved; preserve error/status compatibility; do not make database changes under the current hold.

### Tier 3 — feature-local but stateful

**`lib/games/mind_arena.dart`**
- 1,309 lines; contains both MindRoom and BrainArena identifiers and local SharedPreferences usage.
- A game change may affect both game modes, local progress and reward semantics.
- Do not edit in parallel with score/progression extraction from main.dart.

**Collision rule:** first define shared score/progress contracts, then split one game responsibility at a time. Preserve offline practice and distinguish local simulation from online competition.

**`lib/features/you_and_me_page.dart`**
- 1,073 lines; YOU & ME screen includes local preference references.
- Changes can affect profile/social state, sample content and persistence.
- Keep the page in its approved location and do not conflate local follows/stories with server-confirmed social graph state.

**Collision rule:** agree profile/privacy/social API and DTO contracts before replacing local data sources. Avoid concurrent changes to main.dart navigation.

### Tier 4 — shared visual primitive and package manifest

**`lib/widgets/gapino_visual_background.dart`**
- 338 lines; defines the shared background and motion-related symbols.
- Changes can alter multiple screens' visual identity, animation lifecycle, contrast and reduced-motion behavior.

**Collision rule:** central visual-token/motion change requires a page impact list; no parallel screen-specific visual redesign while the shared primitive is changing.

**`pubspec.yaml`**
- 37 lines in the snapshot; package and asset manifest.
- A package or asset edit can affect dependency resolution, Android platform requirements, generated asset registration and build reproducibility.

**Collision rule:** one manifest owner; package addition requires security, license, platform and maintenance review. No dependency resolution or build under the current hold.

## 4. Dependency and impact graph

The following is a planning graph, not a verified runtime call graph:

```text
pubspec.yaml
  ├── Flutter packages / fonts / assets
  └── Android platform compatibility

lib/main.dart  [composition + navigation + shared state]
  ├── MessagesPage surface
  ├── YOU & ME surface
  ├── MindRoom / BrainArena surfaces
  ├── GameProgress / GameScore state
  └── GapinoVisualBackground / GapinoMotion

lib/api_service.dart
  ├── API origin and HTTP transport
  ├── PHP session Authorization
  ├── rooms / conversations / messages API

backend/public/index.php
  └── PHP route dispatch and server-side authorization boundary

lib/features/you_and_me_page.dart
  └── local social/profile/story state

lib/games/mind_arena.dart
  └── local game mode / progress state

lib/widgets/gapino_visual_background.dart
  └── shared motion/background primitive
```

Important boundary: the graph intentionally does not draw an edge from main.dart to ApiService because the retrieved main.dart snapshot has no ApiService identifier. Do not invent a connection; establish it through an approved repository/service integration change later.

## 5. Safe change order by shared-file impact

1. **Freeze ownership and contracts:** WP00 data owners, identity/session decision and API registry.
2. **Prepare narrow seams:** define typed result, API client, secure session and repositories as proposed modules; do not yet change the main navigation.
3. **Server contract:** approve and implement the PHP route/auth contract only after separate authorization; no live DB changes under current hold.
4. **Messaging adapter:** wire the existing MessagesPage behind one repository after session and server authorization gates.
5. **Social adapter:** connect YOU & ME only after profile/privacy/block/discoverability contracts.
6. **Game extraction:** separate score/progress domain from main.dart and then isolate MindRoom/BrainArena responsibilities.
7. **Visual system:** centralize tokens and motion lifecycle before broad per-page visual adjustments.
8. **Manifest last for each feature:** add dependencies only when a specific approved implementation needs them and platform review is complete.
9. **Integration and QA:** only after the owner separately lifts the hold; record exact commit/environment/evidence.

Do not perform simultaneous edits to `main.dart`, `api_service.dart` and `backend/public/index.php` as one unreviewable batch. Their contracts must be reviewed in dependency order.

## 6. Collision-control matrix

| Shared path | Primary owner per change batch | Must coordinate with | Main regression risks | Required pre-edit evidence |
|---|---|---|---|---|
| `lib/main.dart` | App composition owner | Feature owner, UX owner | Navigation, state lifecycle, unrelated screens | Caller/route inventory and current SHA |
| `lib/api_service.dart` | API/client owner | PHP route and session owner | Auth headers, timeout/error semantics, request compatibility | Endpoint registry and all callers |
| `backend/public/index.php` | Backend route owner | Identity, data owner, privacy/security | Authorization bypass, route collision, status drift | Route table, token contract, policy |
| `lib/games/mind_arena.dart` | Games owner | Progress/reward owner | Score drift, checkpoint loss, local/competitive confusion | Game mode and persistence map |
| `lib/features/you_and_me_page.dart` | Social feature owner | Profile/privacy/media owner | Sample-vs-real data, block/discovery leakage | Social DTO, privacy and block rules |
| `lib/widgets/gapino_visual_background.dart` | Design-system owner | Accessibility and screen owners | Motion lifecycle, contrast, frame cost | Route usage list and reduced-motion contract |
| `pubspec.yaml` | Build/dependency owner | Android/platform owner | Dependency conflict, asset failure, SDK mismatch | Package justification, license and platform support |

A single file must not have two concurrent writers. If multiple workstreams need it, sequence commits or introduce an approved seam first.

## 7. Pre-merge impact checklist

For every future source change:
- [ ] Re-fetch the target file and record its current SHA.
- [ ] Search all callers, imports, constructors, persistence keys and route references.
- [ ] Identify every screen/domain that consumes the changed contract.
- [ ] Confirm one owner and no parallel writer.
- [ ] Confirm API compatibility and error semantics.
- [ ] Confirm session, authorization, privacy, block and account isolation.
- [ ] Confirm offline/retry/idempotency behavior where relevant.
- [ ] Confirm RTL, semantics, reduced-motion and visual regression scope where relevant.
- [ ] Re-fetch changed files and inspect the exact diff.
- [ ] Record rollback and affected work packages.
- [ ] Leave all prohibited tests/build/runtime actions unperformed until explicit authorization.

## 8. Open questions — do not silently assume

- Is `lib/main.dart` to be incrementally decomposed or replaced by a feature-first app shell? Default recommendation: incremental decomposition to reduce risk.
- Which PHP service/repository abstraction will own session refresh/revocation?
- Which database/service owns each domain beyond the accepted Phase 1 PHP-first identity direction?
- Which package, if any, is approved for secure credential storage, push, media and realtime?
- Which game content source is the editorial authority for curated knowledge questions?
- Which routes/screens consume the shared animated background beyond the references observed in the retrieved files?

Until answered, keep the affected integration behind an inactive boundary; do not invent provider or architecture choices.

## 9. Related work packages

- WP-00: canonical data ownership and API registry.
- WP-01: client configuration and secure session.
- WP-02: messaging and offline outbox.
- WP-03: profile, privacy, discovery and YOU & ME.
- WP-04: groups, channels, communities and public pages.
- WP-05: Gold, wallet, store, purchases, rewards and advertising.
- WP-06: games, progression and competitive integrity.
- WP-07: notifications, media, device lifecycle and realtime.
- WP-08: UX, visual accessibility, RTL and release experience.
- WP-09: cross-workstream integration and closure register.
- WP-10: file-by-file implementation runbook and change control.

## 10. Explicit non-actions

This is a documentation-only static dependency review. No Flutter/PHP source, asset, dependency, Android configuration, database schema/data, migration, Auth, RLS, Storage, Realtime, provider, secret, account, message, wallet, score, notification, media object, workflow or production setting was changed. No tests, Flutter analysis, app execution, PHP/Composer command, SQL operation, profiling, workflow dispatch, APK/AAB build, deployment or store submission was performed. No release gate is marked passed. The owner's hold remains active; `main` remains untouched.
