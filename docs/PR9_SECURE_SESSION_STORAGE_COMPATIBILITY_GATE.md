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
