# Gapino — Six-Axis Parallel Execution

**Execution branch:** `work/gapino-six-axis-2026-12-29`  
**Base:** `main` at `f6045ba7284f900887a1a0f62f383dd010770a5b`  
**Date:** 2026-12-29  
**Purpose:** Prepare and implement the first usable Gapino release in six coordinated workstreams. Work remains isolated from `main`; no production secrets, live payment settings, live database policies, or release publication are changed by this plan.

## Current product scope

The first version includes:
- Phone-number registration and secure account/profile handling.
- Real public and private messaging.
- Stories and essential notifications.
- Gapino Gold and verified payment flow.
- Advertisement submission, duration packages, and in-app administration.
- Exactly two currently approved games: **Mind Room (اتاق ذهن)** and **Brain Arena (نبرد نخبگان)**.

Live streaming and other heavy super-app capabilities are deferred to later versions. Do not replace the two approved games with Speed Race or Mystery Case. Do not build or distribute an APK until the user explicitly asks.

## Six parallel workstreams

### 1. Shared platform, authentication, and account foundation
- Choose one canonical backend contract and remove ambiguity between the unused PHP REST scaffold and the existing Supabase project.
- Add environment-based client configuration; never embed service-role or provider secrets in the app.
- Implement phone OTP, session restoration, logout, profile bootstrap, and clear configuration errors.
- Acceptance: a fresh account can sign in, restore its session, load its own profile, and sign out without exposing privileged credentials.

### 2. Public/private chat
- Connect conversations, membership, messages, and public rooms to the authenticated backend.
- Add realtime updates, pagination, retry-safe message sending, and offline outbox reconciliation.
- Verify membership checks and block/report behavior before calling chat production-ready.
- Acceptance: two separate accounts can exchange messages in public and private conversations, including reconnect/retry without duplicate messages.

### 3. Gold, wallet, and payments
- Connect plan/catalog reads and checkout creation to server-side pricing.
- Use the deployed checkout and callback functions; verify order state from the server rather than trusting a client redirect.
- Keep the gateway in its currently configured mode until production readiness is explicitly approved.
- Acceptance: successful, failed, duplicate, and interrupted callbacks produce correct idempotent order and entitlement states in a controlled test environment.

### 4. Advertisements and administration
- Connect advertisement creation, image/media references, campaign duration, moderation, and owner/admin management.
- Preserve the user-confirmed 12h / 24h / 32h product durations. The live package catalog was read and confirmed as 12h, 24h, and 32h; do not change these durations or their prices without the user's approval.
- Keep admin controls server-authorized; do not rely on hidden client buttons.
- Acceptance: an advertiser can submit an ad, an authorized reviewer can moderate it, and an owner can manage packages and campaign state with an auditable trail.

### 5. Stories, media, and notifications
- Connect story creation/feed/expiry, storage paths, notification records, and device-token registration.
- Trace the existing push outbox migrations and identify/implement a safe dispatcher before claiming push delivery works.
- Verify media ownership and cleanup references; do not run destructive cleanup during development.
- Acceptance: stories appear for the correct audience and expire correctly; push delivery is observable and failures can be retried.

### 6. Games, progression, and product experience
- Preserve Mind Room and Brain Arena as the only active games.
- Improve presentation, scoring persistence, player history, progression, and account linkage without replacing the approved titles.
- Separate local practice scoring from verified server rewards; never grant paid value from client-trusted scores.
- Acceptance: both games run reliably, save progress appropriately, and any reward/leaderboard integration is server-validated.

## Coordination and release gates

- Keep each workstream modular and reviewable; shared API/auth contracts are owned by workstream 1.
- Do not merge work into `main` without review.
- Do not modify production RLS policies, private tables, payment secrets, merchant mode, package prices, or owner/admin bindings without explicit approval.
- Run static analysis and automated tests on the feature branch as implementation progresses.
- Physical-device acceptance and APK generation are deferred until the user explicitly requests them.
- A feature is complete only after its acceptance criteria are demonstrated; schema presence, an active Edge Function, or a successful compile alone is not proof of end-to-end readiness.


## Implementation progress — 2026-12-29

The following first-pass service layer is now present on the isolated work branch:

| Axis | Implemented foundation | Still required |
|---|---|---|
| 1. Platform/auth | Supabase Flutter dependency, app bootstrap, Iranian phone normalization, SMS OTP send/verify, profile access, login/profile UI | Verify hosted SMS provider/settings and test a fresh account, session restoration, profile loading, and logout |
| 2. Chat | Public-group discovery/join, direct/group conversation RPCs, message send/read, realtime message stream, online chat UI | Test with two separate accounts; validate pagination, media, block/report, reconnect and duplicate-send behavior |
| 3. Gold/payment | Gold plans/subscription UI, server-side Zarinpal checkout request with idempotency key; purchase remains gated | Activate provider account, verify callback/return and server entitlement refresh in a controlled environment; only then enable purchase |
| 4. Ads/admin | Advertiser submission UI, active package catalog, draft campaign creation, in-app moderation dashboard, server-authorized admin RPCs | Verify advertiser-to-reviewer flow end-to-end; confirm campaign activation/payment lifecycle; preserve 12h/24h/32h packages |
| 5. Stories/notifications | Text-story composer/feed/delete UI, notification inbox/read UI, story visibility enforced by RLS, push-token registration wrappers | Add and verify image/video upload and display through private storage; implement/verify push dispatcher and delivery retries |
| 6. Games | Preserve Mind Room and Brain Arena; persist overall and per-game practice scores locally | Connect score history to account where appropriate; no client-trusted paid rewards or leaderboard claims |

### Validation and safety notes

- The test-only GitHub Actions workflow runs Flutter analysis and tests without building an APK.
- A completed test-only run passed dependency installation, Dart analysis, and Flutter tests on the current service-layer code before the latest phone-prefix test was added; the newest test run is pending.
- No Supabase production tables, RLS policies, payment secrets, package prices, owner bindings, or live user records were changed.
- The PHP REST backend remains a separate development scaffold and is not wired into the Flutter UI. The app now has a Supabase client foundation; do not run two competing authentication/chat backends.
- APK packaging is manual-only on this feature branch. No APK is to be delivered or published until explicitly requested.


## User authorization update — 2026-12-30

- Repository visibility must remain public; the earlier private-repository language is superseded by the user's explicit instruction.
- RLS has been enabled and verified on the two private advertisement audit/deduplication tables. This is a narrow database hardening change; existing grants and server-side function permissions were left unchanged.
- Do not infer authorization to alter payment credentials/mode, live prices, coin package quantities, owner/admin bindings, merge to `main`, or publish an APK.
