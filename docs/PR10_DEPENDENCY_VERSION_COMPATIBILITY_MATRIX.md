# Gapino dependency and toolchain compatibility matrix

**Assessment date:** 2026-12-27  
**Branch:** `unified-repair/2026-12`  
**Status:** Research/design only — no dependency or platform changes made.

## Scope and evidence rules

This matrix compares the current branch's declared dependency constraints with current stable package listings and official Flutter/Dart release information available on the assessment date. A package's latest published version is not automatically a safe upgrade. Final resolution requires the real Android project, a generated lockfile, dependency solving, source review, and permitted validation. None of those validation steps has been performed.

## Current branch baseline

The fetched `pubspec.yaml` declares:

- Dart SDK constraint: `>=3.4.0 <4.0.0`
- `http: ^1.2.2`
- `shared_preferences: ^2.3.2`
- `supabase_flutter: ^2.15.4`
- `image_picker: ^1.1.2`
- `flutter_lints: ^3.0.0`
- `flutter_launcher_icons: ^0.14.4`

The reviewed branch snapshot has no `pubspec.lock` and no `android/` Gradle project. The legacy ZIP inspected separately also lacks both. Therefore exact resolved transitive versions and Android plugin compatibility remain unknown.

## Version findings

| Component | Current branch | Latest stable listing/release found | Assessment |
|---|---:|---:|---|
| Flutter SDK | Not pinned in repo | 3.50 (official release, paired with Dart 3.14) | Candidate baseline for a future controlled upgrade; exact patch release not established by the sources reviewed |
| Dart SDK | `>=3.4.0` | 3.14 | Candidate SDK baseline; update environment constraint only with coordinated dependency resolution |
| `supabase_flutter` | `^2.15.4` | `2.18.6` | Candidate; review changelog and auth/storage behavior before adoption |
| `image_picker` | `^1.1.2` | `1.2.4` | Candidate; inspect Android activity-recreation recovery behavior |
| `shared_preferences` | `^2.3.2` | `2.5.6` | Candidate for noncritical preferences only; never use for durable outbox, wallet operations, or critical state |
| `http` | `^1.2.2` | `1.7.0` | Candidate; inspect changelog and callsites |
| `flutter_secure_storage` | Not declared | `11.2.0` | Candidate for small secret/key material only, not as the encrypted outbox database; published package lists Dart >=3.8 |
| `firebase_core` | Not declared | `5.3.0` | Optional only if Firebase is selected as part of the notification architecture |
| `firebase_messaging` | Not declared | `17.2.0` | Optional and migration-sensitive; v17 has breaking changes and replaces token registration APIs with installation-ID registration APIs |

## Compatibility and architecture decisions

1. Flutter 3.50 is an official stable release paired with Dart 3.14. The evidence reviewed establishes the major/minor release, not a specific `3.50.4` patch; do not pin that patch based on an unverified claim.
2. `flutter_secure_storage 11.2.0` requires Dart 3.8 or later according to its published versions page. Dart 3.14 satisfies that declared SDK floor, but Android configuration and key lifecycle still require review.
3. `shared_preferences 2.5.6` explicitly warns that writes are asynchronous and not guaranteed to be persisted after return. It is unsuitable for durable message retry identity, financial idempotency keys, or the offline outbox.
4. `firebase_messaging 17.2.0` requires Dart 3.12 or later and includes breaking changes in v17.0. Its changelog documents the new installation-ID registration model and an Android minSdk 24 requirement. Do not add it without deciding whether FCM is actually the chosen push provider and planning API migration.
5. The current app already uses Supabase. Adding Firebase solely because a newer plugin exists would create another provider/configuration surface without proving a product need. Keep push-provider selection as an explicit architecture decision.
6. No AGP, Gradle, Kotlin Gradle Plugin, JDK, compileSdk, targetSdk, or app minSdk version is approved by this matrix. The Android project and wrapper are absent, so selecting values now would be guesswork. The `min_sdk_android: 21` under `flutter_launcher_icons` is an icon-generation setting and is not proof of the app's actual Android minSdk.
7. Package versions should be locked only after restoring the authoritative Android baseline, reviewing each changelog for breaking changes, and resolving the full dependency graph.

## Proposed staged adoption order

- Stage A — restore authoritative Flutter/Android project metadata and establish the actual SDK/toolchain baseline.
- Stage B — evaluate `supabase_flutter`, `image_picker`, `http`, and `shared_preferences` upgrades against actual callsites; keep preferences restricted to noncritical settings.
- Stage C — select encrypted database/outbox storage separately; use secure storage only for encryption-key material and define key-loss/account-switch behavior.
- Stage D — decide whether FCM is required; if selected, plan the v17 registration migration, Android manifest/configuration, backend token lifecycle, notification authorization, and account logout cleanup.
- Stage E — generate and commit `pubspec.lock`, then perform dependency resolution, static analysis, tests, and Android builds only after the user explicitly authorizes those operations.

## Sources reviewed

- Flutter 3.50 release: https://flutter.dev/blog/whats-new-in-flutter-3-50
- Dart 3.14 announcement: https://dart.dev/blog/announcing-dart-3-14
- Supabase Flutter: https://pub.dev/packages/supabase_flutter
- image_picker: https://pub.dev/packages/image_picker
- shared_preferences: https://pub.dev/packages/shared_preferences
- http: https://pub.dev/packages/http
- flutter_secure_storage: https://pub.dev/packages/flutter_secure_storage
- flutter_secure_storage versions / Dart SDK floor: https://pub.dev/packages/flutter_secure_storage/versions
- firebase_core: https://pub.dev/packages/firebase_core
- firebase_messaging: https://pub.dev/packages/firebase_messaging
- firebase_messaging changelog: https://pub.dev/packages/firebase_messaging/changelog

## Explicit non-actions

No `pubspec.yaml` dependency was changed. No lockfile or Android project was generated. No package resolution, scanner, Flutter analysis, tests, CI/workflow, build, deployment, live Supabase operation, or PR merge was performed.


## Compatibility clarifications from source-level follow-up

- `image_picker 1.2.4` explicitly requires Flutter 3.41 / Dart 3.11 or later; the app's current declared Dart lower bound is 3.4.0, so the constraint must be raised as part of a coordinated SDK upgrade. The package's Android support is API 24+.
- `image_picker` Android recovery guidance recommends calling `retrieveLostData()` at startup. The current `main.dart` has no such call. Recovery must be account- and operation-bound; do not blindly upload a recovered file under whichever account is currently signed in.
- `flutter_secure_storage 11.2.0` requires Android API 24+. Its v11 migration removed legacy cipher algorithms and options; existing data from pre-v10 formats must be migrated through the documented intermediate upgrade path before v11.2.0. Version 11.2.0 uses Flutter's compileSdk setting rather than pinning compileSdk 37.
- A source-level review found the current bootstrap uses Supabase's default session persistence without a custom secure-storage adapter. Secure storage should not be treated as an automatic drop-in replacement or as the encrypted durable outbox itself.
- See `docs/PR10_AUTH_MEDIA_AND_SDK_UPGRADE_READINESS.md` for the detailed callsite review and migration gates.
