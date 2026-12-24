# Gapino — Seven-Axis Development Backlog
Date: 2026-12-24
Base: work/gapino-superapp-redesign @ 5afcdb74d38cbca3d5f00dd20f714f6abfe1e16e

This is a read-only audit record and implementation backlog. It does not claim that listed work is implemented or tested. No production code is changed by this commit.

## Guardrails
- Keep the seven product axes moving independently where file ownership allows.
- Do not commit to the active build branch while Actions run 71 is in progress.
- Prefer isolated feature branches and small reviewable commits.
- Do not mark an item complete without a passing targeted test and a verified integration result.
- Never enable payment or publish paid ads until a real gateway, signed callbacks, idempotency, reconciliation, and admin review are verified.

## Axis 1 — Home and UX
Observed: the app shell and primary destinations exist; the UI test checks the primary navigation and selected content destinations.
Backlog:
- [ ] Audit every destination for consistent loading, empty, offline, and error states.
- [ ] Check responsive layouts, text scaling, RTL alignment, and accessibility semantics.
- [ ] Verify navigation back-stack and session-expiry behavior.
Acceptance: widget tests cover primary routes and failure states; manual Android review confirms no overflow at common screen sizes and enlarged text.

## Axis 2 — Messaging
Observed: private/group chat flows, pending-send UI, outbox methods, six-second polling, report/block and message edit/delete paths are present.
Backlog:
- [ ] Add isolated tests for outbox retry, duplicate prevention, ordering, and account-switch isolation.
- [ ] Verify server authorization for room membership, sender identity, edits, deletes, reports, and blocks.
- [ ] Add delivery/read state and push-notification integration only after backend contracts are defined.
- [ ] Verify media upload constraints, ownership, and failure recovery.
Acceptance: multi-account API tests prove users cannot read or mutate another user's messages; offline/reconnect tests prove exactly-once visible delivery and no cross-account replay.

## Axis 3 — Profile and account
Observed: profile display/edit flows include display name, bio, and avatar URL; dedicated profile-edit regression coverage was not identified in the inspected tests.
Backlog:
- [ ] Add API tests for valid updates, invalid lengths, malformed/non-HTTPS avatar URLs, and unauthenticated requests.
- [ ] Add widget tests for edit, save, cancel, loading, and server-error states.
- [ ] Review account session revocation, privacy controls, and data minimization.
Acceptance: profile changes persist after reload and cannot be applied without a valid authenticated session.

## Axis 4 — Discovery and useful content
Observed: daily challenge presents five questions and a local-score notice; tests cover question flow and local streak display.
Backlog:
- [ ] Keep local-only score and streak labels explicit until server-backed synchronization exists.
- [ ] Define content provenance, moderation, freshness, and accessibility requirements.
- [ ] Add tests for day-boundary changes, timezone handling, corrupted local state, and repeat submissions.
- [ ] Design server-backed leaderboard only with anti-tamper validation.
Acceptance: score cannot be represented as a global ranking until validated server-side; local progress survives app restart and handles date boundaries predictably.

## Axis 5 — Advertising and services marketplace
Observed: ad drafts can be stored locally; backend ad/service submission paths exist; ads remain unpublished pending payment/admin review and services require admin review.
Backlog:
- [ ] Add API and widget tests for draft persistence, submission, validation, review, rejection, and publication.
- [ ] Verify ownership checks and prevent users editing another seller's listings.
- [ ] Add report, takedown, appeal, and audit-history flows.
- [ ] Define image upload/storage policy; do not rely on user-provided arbitrary URLs as the final media architecture.
Acceptance: only authorized owners/admins can change listings; no paid ad is published before verified payment and moderation approval.

## Axis 6 — Gold and wallet
Observed: wallet balance, packages, and transaction history are read from API; checkout is intentionally disabled pending a real payment integration.
Backlog:
- [ ] Add tests for balance aggregation, transaction pagination/order, and unauthorized access.
- [ ] Specify ledger invariants, idempotency keys, refund/reversal handling, and reconciliation.
- [ ] Integrate a real payment gateway only after credentials, signed callback verification, replay protection, and reconciliation are available.
- [ ] Keep purchase controls clearly unavailable until end-to-end verification passes.
Acceptance: wallet balance is ledger-derived; duplicate callbacks cannot credit twice; every credit/debit has an auditable transaction.

## Axis 7 — Admin, support, and security
Observed: report/block and admin moderation/revenue surfaces exist; comprehensive authorization regression coverage remains a gap.
Backlog:
- [ ] Build a role/permission matrix and API tests for every admin endpoint.
- [ ] Test object-level authorization, rate limits, input validation, and session expiry.
- [ ] Add support-ticket lifecycle, assignment, status history, and user-visible outcomes.
- [ ] Verify security event audit trails and sensitive-data redaction.
Acceptance: non-admin users cannot invoke admin actions; every moderation decision is attributable and auditable.

## Cross-cutting release gates
- [ ] Run targeted tests for every changed axis.
- [ ] Run the full Flutter test suite and static analysis.
- [ ] Validate backend PHP syntax and API integration tests.
- [ ] Require a configured production API endpoint before release APK build.
- [ ] Verify release APK artifact and installation on a real Android device.
- [ ] Confirm privacy, security, accessibility, and crash-free smoke tests.

## Current external blockers
- Real production API endpoint/server deployment.
- Real payment gateway credentials and signed callback/reconciliation setup.
- Push notification provider configuration.
- Real-device release verification.

## CI run 71 note
At the time of this record, Actions run 71 was still in progress; Flutter analysis had succeeded and Flutter tests were running. Its final outcome is intentionally not inferred here.
