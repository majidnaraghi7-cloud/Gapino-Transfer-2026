# Gapino release readiness and verified scope

Last reviewed: 2026-12-24

This document separates code-level checks from production operations. A green
CI run does not mean that a production server, payment gateway, or Android
release has been deployed.

## Verified CI baseline

- QA workflow run 51556397520 passed on commit
  `5c74753caa7b1f205e7d1144d8cdc7a3a5ed562c`.
- Flutter analysis passed and all 40 Flutter tests passed, including the
  admin center's four-area loading shell and recoverable API-configuration
  error/retry state.
- Backend PHP validation, security regression contracts, and PostgreSQL
  integration checks passed, including wallet, chat, group, marketplace,
  report/block, and moderation coverage.
- This verifies code and automated test behavior only; it does not verify a
  production deployment, live payment, realtime transport, or device release.

## Seven product areas: current implementation boundaries

| Area | Present in code | Still needs real integration or broader QA |
|---|---|---|
| Home and UX | Responsive dashboard and navigation | Device-size and real-device acceptance checks |
| Messaging | Account-scoped offline outbox, FIFO flush, chat API, six-second refresh polling | True realtime transport, multi-device delivery/reconnect and load tests |
| Profile and account | Profile API validation and local account state handling | End-to-end edit, privacy, session-expiry and account-switch tests |
| Discovery and content | Daily five-question challenge and locally stored score/streak | Server-backed leaderboard, cross-device progress and moderation workflow |
| Advertising and marketplace | Account-scoped local drafts, HTTPS image validation, backend review/order safeguards | Complete publish-to-review-to-activation HTTP E2E and real payment confirmation |
| Gold and wallet | Plan display, wallet APIs and ledger integration tests | Payment gateway, signed callbacks, reconciliation and refund handling |
| Admin, support and security | Admin role checks, report rate limits, one-time moderation decisions, audit records, tested admin loading and recoverable API error states | Broader admin UI/API E2E, permissions matrix and operational support workflow |

## Production gates that remain closed

1. **API endpoint:** Flutter reads `API_BASE_URL` at build time. The release
   workflow requires the GitHub Actions repository variable
   `GAPINO_API_BASE_URL` and rejects non-HTTPS values. A production endpoint
   has not been verified in this QA review.
2. **Payments:** Subscription and revenue checkout deliberately return HTTP
   501 until a real gateway, signed callbacks and reconciliation are configured.
   Do not collect money or mark orders paid manually as a substitute.
3. **Realtime messaging:** The current thread refreshes by six-second polling;
   it is not a realtime socket implementation.
4. **Android release:** The QA workflow validates backend and Flutter code.
   It does not create a release APK. APK build, installation and device
   acceptance remain separate release gates.
5. **Deployment:** Database hosting, secrets, backups, monitoring, domain and
   HTTPS production deployment must be provisioned and verified independently.

## Safe next sequence

1. Add HTTP end-to-end coverage for marketplace publication and admin actions.
2. Complete profile/privacy and account lifecycle widget/API tests.
3. Design and test a server-backed discovery score/leaderboard contract.
4. Select and validate a realtime messaging transport before replacing polling.
5. Configure production infrastructure and the HTTPS API endpoint.
6. Keep checkout disabled until gateway, signed-callback and reconciliation
   tests exist.
7. Run the release APK workflow, install on a physical Android device, and
   complete acceptance checks before calling the app release-ready.

## Reporting rule

Progress percentages describe verified implementation and tests only. A
planned feature, documentation item, or unexecuted deployment task does not
increase the seven-axis completion estimate.
