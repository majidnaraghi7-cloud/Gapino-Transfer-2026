# PR #9 — Secure Supabase session storage compatibility gate

**Status:** implementation prerequisite / static audit  
**Date:** 2026-12-27

## PR #9 current source baseline

- `pubspec.yaml` declares `supabase_flutter: ^2.15.4` and `shared_preferences: ^2.3.2`.
- It does not declare `flutter_secure_storage`.
- `lib/services/supabase_bootstrap.dart` calls `Supabase.initialize(url:, publishableKey:)` without custom `authOptions`.
- Therefore PR #9 has no app-defined secure session-storage adapter. The Supabase Flutter v2 default is SharedPreferences-backed session persistence.

## Official SDK capability

The Supabase Flutter v2 documentation describes custom `LocalStorage` through `FlutterAuthClientOptions(localStorage: ...)`, and provides a `flutter_secure_storage` adapter example. This confirms that secure storage is technically supported by the v2 API family; it does not mean PR #9 currently uses it.

Reference: Supabase Flutter package documentation, Custom LocalStorage section:
https://pub.dev/packages/supabase_flutter

## Why PR #8 adapter must not be copied as-is

PR #8 contains `lib/supabase_secure_storage.dart`, whose adapter:
- uses a custom hard-coded key `gapino_supabase_auth_session`;
- does not migrate the existing default Supabase SharedPreferences session;
- does not read back and verify a migrated session before removing any legacy value (no migration is implemented);
- is therefore not a safe drop-in replacement for PR #9's existing session persistence.

PR #8's manifest also moves to Dart SDK `>=3.9.0`, `supabase_flutter: ^2.18.6`, and `flutter_secure_storage: ^10.3.4`. PR #9 currently declares Dart SDK `>=3.4.0` and `supabase_flutter: ^2.15.4`. Those manifest changes must not be copied wholesale or assumed compatible with PR #9's baseline.

## Safe implementation gate

Before changing PR #9 source:
1. Confirm the exact dependency resolution and compatible `flutter_secure_storage` version for the repository's declared Dart/Flutter floor.
2. Implement a PR #9-specific v2 `LocalStorage` adapter and verify its exact SDK interface against the resolved package version.
3. Design an idempotent migration from the current Supabase SharedPreferences session key to secure storage. Do not silently sign users out by switching to a new empty key.
4. Write the secure value, read it back, and compare it before removing the legacy session value. If secure storage fails, fail closed without plaintext fallback and preserve a recoverable sign-in path.
5. Review Android minimum SDK, plugin configuration, backup/restore behavior, Keystore invalidation and error handling against the actual platform files. Those files are currently absent from the repository baseline.
6. Preserve the existing phone OTP flow and ensure no token, OTP, service key or credential is logged.
7. Add migration, interruption, restore, invalidation and logout regression coverage after the owner explicitly authorizes testing.

## Explicit non-actions

No secure-storage dependency, adapter, session migration, Android platform file, manifest, backup rule, lockfile, Auth setting, live database, CI workflow, test, Flutter analysis, app execution, APK build, deployment or merge was changed or run in this audit.

## Updated SDK and dependency findings — 2026-12-27

- Current repository declaration remains `supabase_flutter: ^2.15.4`, `shared_preferences: ^2.3.2`, Dart SDK floor `>=3.4.0`; no lockfile is present in the branch tree.
- The current pub.dev listing identifies stable v2.18.6 and v3.0.0 development prereleases. Supabase's v3 breaking-change announcement describes a major API migration; do not adopt v3 prereleases in this release branch.
- The v2 API exposes `FlutterAuthClientOptions(localStorage: ...)` and the `LocalStorage` interface with `initialize`, `accessToken`, `hasAccessToken`, `persistSession`, and `removePersistedSession`. The package README confirms that the default is SharedPreferences and shows a custom `flutter_secure_storage` adapter.
- The current PR8 adapter is not copied. The exact resolved package version, dependency constraints, platform setup and default persisted-session key must be verified from the exact resolved package source before writing a migration.
- The repository tree still contains no `android/` platform files. Android minSdk, manifest, backup/data-extraction rules, Gradle plugin and Keystore behavior therefore cannot be assessed from this branch.
- **Decision:** keep secure-storage implementation deferred. Do not add a new empty storage adapter, which could make existing users appear signed out. A future migration must read the old SharedPreferences value, validate/decode it, write to secure storage, read it back and compare it, then only after successful verification remove the legacy value. On secure-store failure, preserve the old session and surface a recoverable error; do not silently fall back to plaintext for new writes.
- Official references:
  - https://pub.dev/packages/supabase_flutter
  - https://pub.dev/documentation/supabase_flutter/latest/supabase_flutter/FlutterAuthClientOptions-class.html
  - https://pub.dev/documentation/supabase_flutter/latest/supabase_flutter/LocalStorage-class.html
  - https://supabase.com/changelog/supabase-flutter-v3


## Implementation decision after current-branch review — 2026-12-27

No adapter or dependency was added in this pass. The source still has no `pubspec.lock`, and the repository baseline has no Android platform directory. The precise resolved Supabase package source, persisted SharedPreferences key, Flutter/Gradle configuration, Android minSdk, backup/data-extraction rules, and Keystore behavior therefore cannot be proven from the checked-in tree.

Adding `flutter_secure_storage` and switching to a new empty key now could sign out existing users or create an unsafe partial migration. The next safe step is to recover the exact dependency lock/resolution and Android platform project, then implement a version-pinned, read-verify-delete migration with an interruption-safe state machine. Until those prerequisites exist, keep the current session adapter unchanged and mark secure session storage as a release blocker.

Related contract: `docs/PR9_SECURE_SESSION_STORAGE_COMPATIBILITY_GATE.md`.


## Interruption-safe migration contract — 2026-12-27

A separate state-machine contract now defines DISCOVER → READ_LEGACY → VALIDATE_LEGACY → WRITE_SECURE → VERIFY_SECURE → ACTIVATE_SECURE → REMOVE_LEGACY → COMPLETE, with interruption recovery and no plaintext fallback. See [PR10 secure session migration state machine](PR10_SECURE_SESSION_MIGRATION_STATE_MACHINE.md). This remains a design gate: the exact old storage key/serializer, resolved package source, lockfile, and Android platform settings are not present in the branch snapshot. No adapter or dependency was added.


## Account lifecycle dependency — 2026-12-27

The branch auth service currently exposes ordinary `signOut()` but no verified global session revocation workflow. Account deletion, deactivation and export are not evidenced in the reviewed account/auth services. Added `docs/PR10_ACCOUNT_LIFECYCLE_DELETION_AND_DATA_RIGHTS.md` to define server-authoritative lifecycle states, resumable deletion, data inventory, export boundaries and session revocation. This does not change the secure-session migration prerequisite: preserve and verify existing sessions before removing legacy storage. No Auth configuration or live account was changed.
