# GAPINO — Working Baseline and Recovery Checkpoint

**Checkpoint date:** 2026-12-24  
**Purpose:** Preserve a known starting point for future debugging, rollback, and continuation.  
**Repository:** `majidnaraghi7-cloud/Gapino-Transfer-2026`  
**Working branch:** `work/gapino-superapp-redesign`  
**Checkpoint commit (branch HEAD):** `6587b78bb754265ac51c0772882e3b7399eef66c`  
**Main branch commit observed at checkpoint:** `429958764418c7fac6ffd80b05d3c167c581b353`  
**Pull request:** [PR #1 — Rebuild main as the approved Gapino super-app](https://github.com/majidnaraghi7-cloud/Gapino-Transfer-2026/pull/1)  
**PR state:** Open, Draft, not merged.  
**Latest completed CI evidence:** [Run 51436849597](https://github.com/majidnaraghi7-cloud/Gapino-Transfer-2026/actions/runs/51436849597) — PHP validation and Flutter analysis passed; widget test compilation failed due to a missing `gold_hub.dart` import and obsolete test-view setter methods. A grouped test correction was committed afterward; that correction has not yet been validated by a new run.

> This document records the verified repository position and product decisions at this checkpoint. It is not a claim that the app is production-ready, that an APK has been built, or that all listed features have passed device tests.

## 1. Safe recovery point

The safest continuation point is the exact working-branch commit:

`5ef2526fb65e5b7faa1b6785744773ec763259ea`

For recovery:
1. Inspect the branch and commit above before making changes.
2. Keep work on `work/gapino-superapp-redesign`; do not force-push or rewrite history.
3. Compare any suspect change against this checkpoint and restore only the affected file(s), rather than resetting the whole branch.
4. Keep PR #1 Draft until all quality and release gates below are met.
5. Do not merge to `main` without explicit approval and passing validation.

## 2. Product decisions in force

- Gapino remains a feature-rich Android super-app, not merely a messenger or mini-game launcher.
- Main navigation has five destinations: **Home, Conversations, Discover, Ads, Account**.
- **Discover** is the shared destination for the Daily Challenge, the two approved games, and Knowledge.
- Exactly two games are in the active product scope: **Speed Race** and **Mystery Case**.
- Hafez fortune content and Books/Films catalogues are removed from launch navigation and shortcuts. Their source files are retained for controlled rollback; they must not be reintroduced into the launch experience without a new decision.
- Gold subscription, wallet, coins, purchases, and transaction history belong under one **Gapino Gold** destination; do not create competing top-level destinations.
- Ads and service listings belong in the Ads destination. Do not represent a full marketplace as production-ready until moderation, contact, payment/dispute rules, and server-side controls are ready.
- Admin functions require server-side authorization.
- The maker's displayed Latin name must be exactly **Majid Naraghizadeh**.

## 3. Changes included by this checkpoint

### Daily Challenge
- A Daily Challenge entry was added to Discover and a shortcut was added to the dashboard.
- The daily session selects five questions deterministically for the day from the existing question bank.
- Each correct answer awards 20 points (maximum 100).
- The current score, completed day, and streak are stored locally with SharedPreferences.
- The UI explains that scores are local and that a real leaderboard requires a secure server implementation.
- Progress restoration/loading guards were added.
- Result persistence now handles storage errors and resets the saving state in a `finally` block.
- A widget test was added for restoring a completed same-day result.

**Important limitation:** Local scores and streaks are not verified, cross-device, anti-cheat protected, or globally ranked. Do not present them as such.

### Discover and launch content
- Discover presents Daily Challenge, Games, and Knowledge.
- The old Hafez, Books, and Films launch entry points were removed from the agreed launch experience; source pages remain in the repository.
- The active games catalogue is restricted to Speed Race and Mystery Case.

### CI workflow
- The repeated Flutter Scene asset-pipeline initializer was removed from the Android build workflow because authored GLB/FScene/FMat source assets are not yet committed. Reintroduce an appropriate asset-build step when real authored scene assets are added.
- The Android Flutter GPU manifest configuration remains in the workflow.
- Backend PHP syntax validation, Flutter analysis, widget tests, production API URL enforcement, release APK build, and artifact upload remain part of the workflow.
- The production API URL is intentionally required to be HTTPS. Do not bypass this gate with a fake endpoint.

## 4. CI and release evidence at checkpoint

Latest run: [51436849597](https://github.com/majidnaraghi7-cloud/Gapino-Transfer-2026/actions/runs/51436849597)

At the last status check:
- PHP setup and backend PHP syntax validation had succeeded.
- Java setup had succeeded.
- Flutter setup was still running.
- Android platform generation, dependency completion, Flutter analysis, tests, production API configuration check, APK build, and artifact upload had not yet completed.

Previous run 51436198733 was cancelled at the Flutter Scene initialization step; analysis and tests were skipped. It is not evidence of a passing build. The test corrections at commit `f96c586b57e46c2424c51383b8bfeb192ed21bed` import `gold_hub.dart` and use the supported `TestFlutterView` property setters (`physicalSize` and `devicePixelRatio`); rerun validation is still required.

**No release APK or Android device validation is confirmed by this checkpoint.**

## 5. Known incomplete / higher-risk areas

### App-wide release readiness
- Flutter analysis and complete widget tests must pass on the final head.
- Android release APK must build and its artifact must be verified.
- App must be exercised on real Android devices; CI compilation alone is not device validation.
- Production API configuration, backend deployment, database migrations, authentication, rate limiting, security hardening, monitoring, and abuse controls remain release gates.

### Messaging
- Existing code includes chat hub/thread flows, OTP-related UI/API foundations, conversation requests, group management, message actions, local cache/outbox, and periodic polling.
- WebSocket/live delivery, push notifications, typing/read receipts, secure media upload, presence, pagination, outbox idempotency/account-switch safety, and two-account end-to-end testing still require verification or completion.
- A six-second polling implementation is not equivalent to a production real-time messaging system.

### Games
- The Flutter Scene implementation is a visual experiment, not a completed 3D game.
- Godot work exists in the separate experimental branch `work/gapino-godot-android-spike`; it is proof-of-concept work, not a validated production integration.
- Mystery Case needs complete 3D inspection/interrogation/conclusion flows and polished authored assets.
- Speed Race still needs complete gameplay, opponent behavior, collision, progression, settings, and reliable Android performance.
- Both games require actual Android export/integration, lifecycle, memory, frame pacing, touch-control, and device testing.
- Do not call either game complete or genuinely production-ready until these gates pass.

### Gold, wallet, ads, and marketplace
- Server-backed balances and plans must be verified with authenticated integration tests.
- Payment checkout remains disabled until a real verified payment provider is integrated.
- Marketplace launch requires moderation and operational dispute/contact flows.

## 6. Next execution order

Follow the user's requested order: finish small remaining items in batches, then tackle difficult infrastructure.

1. Complete the current CI run; fix any Flutter analysis or widget-test failures in one grouped change.
2. Finish small, bounded UI and state-handling defects across Home, Discover, Conversations, Ads, Account, and Gold.
3. Verify existing API/UI flows and add focused tests; do not mark server-dependent features complete based only on local UI.
4. Stabilize the backend/API and security foundations.
5. Complete and validate both 3D games and their Android integration.
6. Run full release and real-device validation before considering PR merge.

## 7. Repository references

- Product architecture and acceptance criteria: `docs/GAPINO_SUPERAPP_PRODUCT_AUDIT.md`
- Android build workflow: `.github/workflows/build-apk.yml`
- Daily Challenge and main app integration: `lib/main.dart`
- Widget tests: `test/widget_test.dart`
- Flutter 3D experiment: `lib/games/real_3d_games.dart`
- Godot Android experiment: branch `work/gapino-godot-android-spike`
- Integration proposal: [PR #1](https://github.com/majidnaraghi7-cloud/Gapino-Transfer-2026/pull/1)

## 8. Checkpoint integrity

This checkpoint is a recovery note, not a backup archive of every repository file. Git commit `5ef2526fb65e5b7faa1b6785744773ec763259ea` is the authoritative source snapshot. Keep this note updated whenever a new stable milestone is reached, recording the exact commit SHA, CI run URL and actual conclusions.


## Checkpoint amendment — test compatibility fix

- Commit `f96c586b57e46c2424c51383b8bfeb192ed21bed` adds the missing `gold_hub.dart` import to `test/widget_test.dart` and replaces unsupported `setPhysicalSize` / `setDevicePixelRatio` calls with `physicalSize` / `devicePixelRatio` property assignments.
- The correction has been committed but is not yet confirmed by CI. The previous run tested commit `5ef2526fb65e5b7faa1b6785744773ec763259ea`, not this amended head.


## Checkpoint amendment — documentation alignment

- Commit `43a33d4b4ae951a4c03d90c2fa328bc0b2805a7e` rewrites the repository README to reflect the approved five-destination navigation, two-game scope, local-only Daily Challenge, and verified release blockers. It removes stale claims about old game categories and marks the app as active development rather than production-ready.
- Commit `6587b78bb754265ac51c0772882e3b7399eef66c` marks the earlier five-section Discover description as superseded and explicitly points to the current three-section launch scope.
- Current branch head at this amendment: `6587b78bb754265ac51c0772882e3b7399eef66c`.
- The latest CI run `51437607588` was started for commit `f96c586b57e46c2424c51383b8bfeb192ed21bed`, before these documentation-only commits. Its result must be recorded separately and must not be interpreted as validating the newer head.


## Checkpoint amendment — repository hygiene and documentation

- Commit `43a33d4b4ae951a4c03d90c2fa328bc0b2805a7e`: README rewritten to match the current product scope and explicitly state unfinished release gates.
- Commit `6587b78bb754265ac51c0772882e3b7399eef66c`: earlier conflicting five-section Discover wording marked as superseded; current launch scope is Daily Challenge, Games, Knowledge.
- Commit `9eb5a22e5fc1907e54309d713df39a0714e1679b`: backend environment example cleaned up (duplicate ADMIN_PHONE removed, HTTPS example URL and explicit CORS origin placeholder added).
- Commit `45cfb6523442b368602af406dec8629067b9ffd8`: duplicate owner/admin bootstrap instructions removed from backend README.
- Branch head before this checkpoint amendment: `45cfb6523442b368602af406dec8629067b9ffd8`.
- Validation run `51437607588` was still running against the test-fix commit `f96c586b57e46c2424c51383b8bfeb192ed21bed`; PHP validation and Flutter analysis passed, and Flutter tests were in progress. Documentation-only commits and backend environment documentation changes after that commit were not covered by this run. Run `51437923422` for the backend-path commit was cancelled and is not a pass.


## Checkpoint amendment — single-answer regression coverage

- Commit `6225c8aeffb57f0b4914fdde76f8f78dbd53ac17` adds a widget regression test verifying that a Daily Challenge question accepts only the first selected answer and does not award points twice.
- Current branch head before this amendment: `6225c8aeffb57f0b4914fdde76f8f78dbd53ac17`.
- The latest known CI run `51437929636` is running on commit `45cfb6523442b368602af406dec8629067b9ffd8`; it does not include this newest regression test. A fresh run against the current head is still required.
