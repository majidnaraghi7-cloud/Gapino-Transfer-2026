# Gapino Integrated Quality Test Plan

Status: preparation only. No tests or CI have been run as part of this plan.

## Execution policy
- Keep automated test execution disabled until the project owner explicitly authorizes the integrated run.
- Run the suite against the development branch head after feature work reaches the agreed implementation threshold.
- Record the exact commit SHA, workflow run URL, toolchain versions, pass/fail counts, and failing test names.
- A source-level review or a committed test is not a passing test result.

## Integrated run order

1. **Static and dependency checks**
   - Resolve Flutter/Dart dependencies from the committed lockfile.
   - Run formatting validation and static analysis.
   - Confirm Android build configuration and required assets.
2. **Flutter unit tests**
   - API/session/outbox tests.
   - Game rules, progression, scoring, and save/restore tests.
   - Wallet and account-isolation tests.
3. **Flutter widget tests**
   - App startup and primary navigation.
   - Discovery showing only the two approved games.
   - Messaging, profile, wallet, advertising, and admin loading/error/retry states.
4. **Backend contract and integration checks**
   - Authentication and authorization boundaries.
   - Account ownership and data isolation.
   - Message delivery, idempotency, and offline queue recovery.
   - Marketplace/ad moderation and wallet transaction integrity.
5. **Android packaging checks**
   - Debug/release compilation as applicable.
   - Manifest, permissions, signing configuration, and asset inclusion.
6. **Manual acceptance**
   - Offline-to-online message resend on a real device.
   - Account switching while requests are in flight.
   - Both games' complete play/restart/progression loops.
   - Accessibility, small-screen layout, and Persian RTL rendering.

## Seven-axis coverage matrix

| Axis | Automated coverage to include | Manual acceptance |
|---|---|---|
| Home / UX | startup, navigation, loading/error states | RTL layout and responsive navigation |
| Messaging | outbox validation, ordering, account ownership, retry | offline compose then reconnect and resend |
| Profile / Account | restore, malformed cache, account switching | profile edit and logout/login lifecycle |
| Discovery / Games | game rules, save/restore, score/progression | play Speed Race and Mystery Case end-to-end |
| Advertising / Marketplace | draft persistence, owner isolation, retry | create/edit/publish/moderate ad with backend |
| Gold / Wallet | balance parsing, transaction history, account isolation | provider-backed purchase/refund only when gateway is configured |
| Admin / Security | role/permission contracts, moderation audit | verify restricted actions with non-admin account |

## Existing test files inspected

- `test/api_service_test.dart`: session restore and offline outbox behavior; outbox payload validation tests have been added.
- `test/real_3d_games_test.dart`: Speed Race reward helper and Mystery Case rules/progression persistence.
- `test/widget_test.dart`: app startup, discovery, and widget-level feature checks.

## Known release gates

- Payment processing is not considered live until a payment provider is configured and verified.
- No release-readiness claim before the integrated automated run and Android device acceptance.
- Failures must be triaged and fixed before a final release candidate is declared.
