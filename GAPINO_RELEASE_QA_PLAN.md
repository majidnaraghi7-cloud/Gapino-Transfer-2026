# Gapino — Visual Integration and Release QA Plan

This document is a verification plan, not a test report. No build, test suite, CI workflow, database migration, or live-server check is implied by this file.

## 1. Visual integration pass

- [ ] Confirm the dashboard, discovery hub, game catalogue, Speed Race, Mystery Case, chat, profile, ads, wallet, Gold, and admin pages use the shared dark / red / white / gold identity.
- [ ] Check Persian RTL layout, number direction, long labels, text scaling, and keyboard overlap.
- [ ] Check narrow Android screens, standard phones, landscape where supported, and system font scaling.
- [ ] Check scroll boundaries, bottom navigation, safe areas, dialogs, loading indicators, empty states, and error states.
- [ ] Confirm game catalogue contains exactly Speed Race and Mystery Case.

## 2. Android smoke test sequence

1. Install the preview APK on a clean Android device and launch it without an API URL.
2. Confirm the app opens without a crash and clearly shows unavailable server-backed features.
3. Navigate through all bottom tabs and the discovery tabs; return to Home after each route.
4. Open Speed Race, start and finish a race, leave the page, reopen it, and check local best-score persistence.
5. Open Mystery Case, collect evidence, connect evidence, interview, select a suspect, leave and reopen; verify checkpoint restoration.
6. Open the knowledge challenge, answer questions, finish a round, and verify the result screen.
7. Force-close and relaunch; verify local progress and ensure local game coins are never presented as server wallet funds.

## 3. Server-backed integration sequence

Run only against a dedicated staging environment with HTTPS, test accounts, test phone numbers, and non-production payment settings.

- [ ] OTP request, OTP verification, session restore, logout, and login/logout race checks.
- [ ] Private chat request, accept/reject, send/receive, unread state, and group membership.
- [ ] Offline outbox: disconnect, queue a message, reconnect, verify one delivery only, and verify retry/error visibility.
- [ ] Account isolation: switch accounts while chat, profile, or revenue requests are pending; confirm no prior account data leaks.
- [ ] Advertisement draft, submission, pending review, approve/reject/pause/reactivate transitions, and audit trail.
- [ ] Service listing submission and moderation lifecycle; verify ownership and idempotency on retries.
- [ ] Wallet read, transaction history, and server-side balance consistency.
- [ ] Gold plans are readable; purchase remains disabled until a real payment provider, verified callback, and reconciliation are configured.
- [ ] Game rewards remain rejected until a server-side verifier can independently validate a completed result.
- [ ] Admin access is denied to non-admin accounts and all moderation actions are auditable.

## 4. Database and release gates

- [ ] Review migration ordering and run migrations on staging only; verify rollback/recovery procedure.
- [ ] Confirm API base URL is HTTPS and secrets are not embedded in the client.
- [ ] Confirm push notification provider, delivery credentials, and device-token lifecycle.
- [ ] Verify privacy, report/block, account deletion, backup, and operational monitoring flows.
- [ ] Run automated tests, static analysis, debug APK build, and release APK build only after explicit approval.
- [ ] Complete a manual Android device pass before any public release.

## 5. Current verification status

| Area | Status |
|---|---|
| Source review | Partial; code paths reviewed, not runtime-verified |
| Visual palette alignment in game catalogue | Committed; device appearance not yet verified |
| Automated tests | Not run |
| Android build / APK | Not run in this pass |
| Live API integration | Not run |
| Database migrations | Not executed |
| Release readiness | Not approved |

A checkbox may be marked complete only after the corresponding test has actually been run and its result recorded.
