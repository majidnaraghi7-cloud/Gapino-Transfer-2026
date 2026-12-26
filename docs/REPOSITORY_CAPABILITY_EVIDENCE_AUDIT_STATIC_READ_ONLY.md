# Gapino — Repository Capability Evidence Audit (Static, Read-Only)

Date: 2026-12-26
Branch reviewed: `design/no-ci-completion`
Scope: tracked repository tree and selected source files; no runtime or external-service inspection.

## 1. Executive finding

The repository contains a substantial Flutter client, two authored game modules, a separate PHP/PostgreSQL API foundation, an API client with an offline outbox, visual assets and extensive design/operations contracts. However, the current main UI and the API client are not connected in the inspected source: `lib/main.dart` contains zero references to `ApiService`. The message screen in `main.dart` stores a local list in SharedPreferences, while `lib/api_service.dart` separately contains methods for PHP-backed OTP, rooms, conversations and queued text messages. This distinction is a release-critical integration gap.

The backend README explicitly labels the PHP API a development foundation, not production-approved, and states that the Flutter client is not yet connected as a production service. The repository does not prove a deployed host, production database, real SMS, push, payment, media or advertising provider.

This is a static repository evidence audit only. It is not a runtime, live-service, visual-asset, security-penetration or production audit.

## 2. Evidence method and source revisions

Reviewed the recursive Git tree for `design/no-ci-completion` and fetched the following source files:

| File | Blob SHA |
|---|---|
| `lib/main.dart` | `b6c1fdc7c77aa4d29f4c82dfc4b240d786eed109` |
| `lib/api_service.dart` | `1fd34cf1bf53495d2a2ec219c4ff7646662469b5` |
| `lib/games/mind_arena.dart` | `fa07443915b5e58c926fbaa2964e84875adf77a5` |
| `lib/features/you_and_me_page.dart` | `395143c4d7e036341c2671dfd84f91db9bce03d1` |
| `lib/widgets/gapino_visual_background.dart` | `dc286d6e42aed9b3558a37036c4574dfb7a60ee2` |
| `backend/public/index.php` | `07c88fa54e5c1a02b8d73065a57ccab73f00d6ad` |
| `backend/database/schema.sql` | `c8ebe58cc25f7eab1b38a58ebee085b618024ef3` |
| `backend/README.md` | `09e7f8e8246a83cc777a6c687f7421e69d1c6ea0` |
| `pubspec.yaml` | `daa477db8c2f9e27d86c9ab8279d274e425277b3` |
| `README.md` | `67183ea2035cd1aea65de4f8ce749527e2b275b9` |
| `.github/workflows/build-apk.yml` | `4d72d67fbed16b6bcafabb98730166422c728828` |

The tracked tree contains 135 entries. The Flutter source layout is compact: one large `main.dart`, one API client, one combined games file, one YOU & ME feature file and one shared visual-background widget. This is a structural observation, not a quality judgment.

## 3. Capability evidence matrix

| Capability | Repository evidence | Classification | Key limitation |
|---|---|---|---|
| Main app shell and navigation | `GapinoApp`, `HomePage`, `GamesPage`, `MessagesPage`, `GoldRewardsPage`, `ProfilePage`, `SettingsPage`, `ThemesPage`, `DiscoveryPage`, `ManagementPage` in `main.dart` | Source implemented | Device layout, navigation completeness and accessibility not verified |
| Visual theme | Red/dark/gold constants, four accent choices (gold/red/pink/orange), theme persisted in SharedPreferences | Source implemented | Launcher appearance, contrast and full-page consistency not visually verified |
| Background and motion | `GapinoVisualBackground`, particle painters, light overlay, motion notifier and persisted motion setting | Source implemented | No runtime performance, lifecycle or reduced-motion profiling |
| Launcher/background assets | Four named assets present in tree and referenced by `pubspec.yaml` | Asset files present | Asset content and generated Android launcher output not visually verified |
| Mind Room | Authored question collection, `MindRoomPage`, memory-sequence challenge and local recent-question keys | Source implemented | Runtime scoring, full stage distribution and progression not verified |
| Brain Arena | `BrainArenaPage`, timed duel and shared quiz experience in `mind_arena.dart` | Source implemented | Opponent is local simulation; no real multiplayer/ranking service |
| Knowledge challenge | README documents 526 entries: 46 fixed topic questions plus 480 generated arithmetic questions | Mixed source/content evidence | Not 500 diverse curated general-knowledge questions; README itself flags this distinction |
| Game progression and rewards | Main source stores score, checkpoints, cosmetics and Gold-like coin balance locally | Local implementation | Not authoritative or cross-device; cannot safely represent spendable server currency |
| Authentication client | `ApiService` has OTP request/verify, restore and logout methods | API-client source exists | Main UI has no `ApiService` references; token is stored in SharedPreferences; no secure-storage migration |
| PHP API | OTP, current-user, rooms, user lookup, conversations, messages and subscription routes in `index.php` | Backend source foundation | Backend README says development foundation, not production-approved |
| Messaging screen | `MessagesPage` reads/writes `gapino_local_messages`; explicitly labels content local | Local-only UI | It does not call `ApiService`; group cards are sample UI |
| Messaging API client | `ApiService` supports conversation/room methods, cached history and owner-bound outbox | Client integration component exists separately | Not wired into main messaging screen; no push, media or pagination contract implemented in client |
| Offline outbox | `gapino_outbox`, client message IDs, owner IDs and account-switch guard | Source implemented in API client | No end-to-end integration evidence; legacy unowned entries are retained, not auto-sent |
| YOU & ME | Profile edit, follows and stories stored in SharedPreferences; sample/local records | Local/preview implementation | No server-backed social graph, publishing, feed or media service established |
| Advertising center | Up to five drafts stored locally; UI explains they are not published | Local draft implementation | No campaign API, moderation, billing or ad provider |
| Gold/store | Local balance, history and cosmetic purchase logic in `main.dart`; backend checkout returns 501 | Local prototype plus unavailable backend checkout | No single authoritative ledger or verified purchase provider |
| Groups/channels | Public-room primitive exists in PHP; Flutter group cards state sample/local | Partial primitive only | No full membership, roles, invitations, owner transfer, channels or moderation service |
| Support/moderation/admin | UI and design contracts exist; basic backend reports/admin operations not established by reviewed routes | Mostly design/UI groundwork | No complete server-side staff RBAC and case-management API proven |
| Push/presence/calls/live | Contracts exist in docs | Design-only | No device registration, push provider, signaling, TURN or live provider proven |
| Infrastructure | Dockerfile, Compose, schema, .env example and health route exist | Development scaffolding | No production host, TLS, secrets, monitoring, backup or restore evidence |
| Android release | Flutter launcher configuration and build workflows exist | Build configuration exists | No build executed under current hold; signing/release artifact not verified |

## 4. Critical integration findings

### 4.1 Main UI does not use the API client

A direct source search of the fetched `lib/main.dart` found no `ApiService` reference. The file imports SharedPreferences and builds its own local state flows. This means the existence of API methods in `lib/api_service.dart` must not be interpreted as proof that the current screens use them.

**Priority:** P0 before any real-user online messaging or account activation.

Required future work, only after separate authorization:
1. Decide and document the canonical account/session lifecycle.
2. Integrate login/session restoration into the app shell.
3. Replace local-only message interactions with explicit API-backed conversation state.
4. Preserve local drafts and outbox ownership without conflating local queued messages with server-confirmed messages.
5. Define account switch/logout cache cleanup and failure recovery.

### 4.2 Session security remains incomplete

The API client restores `gapino_token` and `gapino_user` from SharedPreferences and restores the local session snapshot without an evident remote session validation in the inspected `restore()` method. The client source itself records a future secure-storage need in the architecture contracts. The PHP token is a private PHP API credential, not a Supabase Auth token.

**Priority:** P0. Do not activate production login or private account data until secure token storage, remote validation, revocation and credential boundaries are resolved.

### 4.3 Messaging must be described truthfully

The visible `MessagesPage` stores messages locally on the device and explicitly says the conversation is local. It provides local deletion/clear behavior. The API client separately has remote methods and an owner-bound outbox, but the main UI does not reference that client.

The PHP endpoint accepts text only, rejects `attachment_url`, returns a bounded history of up to 100 messages and has no cursor pagination in the inspected route. No attachment upload, push notification, delivery/read receipt or realtime service is proven.

**Priority:** P0/P1 depending on launch scope. If online messaging is a launch promise, API integration, session safety, block/privacy enforcement, pagination and operational push strategy are release gates.

### 4.4 Gold and purchases are not production currency

The main client persists `gapino_coins`, history, cosmetics and purchases locally. The PHP checkout route returns HTTP 501. The separate Supabase wallet/reward model described in other audits is not shown as an integrated authority in this client flow.

**Priority:** P0 for any real-money purchase or spendable Gold claim. Keep store/payment actions unavailable or explicitly preview-only until a canonical server ledger and verified provider are approved and integrated.

### 4.5 Games are local-first, not competitive online

The two approved game modules are present, including authored questions, a timed duel and memory practice. README explicitly states that Brain Arena uses a local simulated opponent and has no real online multiplayer or online ranking service. Local progress and coins are not proof of server-side competitive integrity.

The README also distinguishes the 526 knowledge entries from 500 diverse general-knowledge questions: only 46 are fixed topic questions and 480 are generated arithmetic questions.

**Priority:** P1 for offline game release; P0 if public rankings, cash-equivalent rewards or online competition are advertised.

## 5. Product presentation corrections (documentation/UI claims only)

Until future integration is completed, user-facing descriptions should consistently distinguish:
- “Local message” from “sent to server”.
- “Saved on this device” from “saved to account”.
- “Draft advertisement” from “submitted campaign”.
- “Local follow/story/profile” from “published social content”.
- “Local simulated opponent” from “online player”.
- “Local coin/cosmetic state” from “server-confirmed Gold/entitlement”.
- “Subscription status route exists” from “purchase/renewal is operational”.
- “Asset file exists” from “final launcher icon verified”.

Do not move or redesign Messaging or YOU & ME navigation; this audit concerns implementation evidence, not their approved placement.

## 6. Prioritized remediation sequence

### P0 — Foundation before online launch
1. Approve identity/session authority and PHP/Supabase trust boundary.
2. Implement secure token storage and remote session validation/revocation.
3. Wire the main app's authentication and API lifecycle to the API client.
4. Integrate actual messaging UI with API conversations and owner-bound outbox.
5. Enforce server-side block/privacy checks across discovery, conversations and message operations.
6. Establish production hosting, HTTPS, secrets, logs, backups and restore readiness.
7. Keep Gold checkout and real-money flows disabled until ledger and provider verification are integrated.

### P1 — Complete social and operational capabilities
1. Server-backed groups, channels, memberships and roles.
2. Media upload/download with private grants and cleanup.
3. Push/device registration, notification preferences and delivery semantics.
4. Search, follow graph, YOU & ME publishing and privacy-filtered feed.
5. Reporting, moderation, appeals, staff RBAC and support workflows.
6. Server-validated game rewards and progression where shared accounts or rankings are involved.

### P2 — Polish and scale
1. RTL/accessibility/device matrix validation.
2. Theme/launcher asset visual review.
3. Performance profiling for animation and background lifecycle.
4. Capacity, rate-limit and cost validation.
5. Controlled rollout and release artifact provenance.

## 7. Evidence limits and follow-up checks

The audit reviewed repository source only. It did not:
- inspect private external services or live Supabase state;
- contact a production API, SMS, payment, push or storage provider;
- inspect the binary contents of image assets visually;
- run Flutter analyze, tests, app execution, PHP, Composer, SQL or database commands;
- run any workflow, build APK/AAB, deploy or publish.

The tree and selected source files should be re-fetched before any later source implementation because branch contents may change. The static source observations do not prove that a provider or deployment does not exist outside the repository; they establish only that the reviewed repository does not provide evidence of it.

## 8. Explicit non-actions

No application source, assets, dependencies, backend source, schema, Auth, RLS, Storage, provider, configuration or workflow was changed. No user data was accessed or modified. No test, analysis, execution, build, dispatch, deployment or release action was performed. The main branch remains untouched and the owner's hold remains active.

---
End of repository capability evidence audit.
