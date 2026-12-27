# Secure Supabase session migration — interruption-safe state machine

**Status: implementation contract only. No dependency, adapter, session key, platform configuration, or live Auth setting has been changed.**

## Baseline confirmed from this branch

- `supabase_flutter: ^2.15.4`, `shared_preferences: ^2.3.2`, Dart SDK floor `>=3.4.0`.
- No `flutter_secure_storage` dependency and no `pubspec.lock`.
- `Supabase.initialize` currently receives only URL and publishable key; no custom `FlutterAuthClientOptions.localStorage` adapter is supplied.
- Supabase Flutter v2 currently uses SharedPreferences-backed session persistence by default.
- No `android/` platform directory is present in the checked-in branch snapshot.
- The exact resolved package source, current persisted key name, serialization format, Android minSdk, backup rules and Keystore behavior are not established by this source snapshot.

## Non-negotiable invariants

1. Never create an empty secure-storage adapter and switch to it before migration; that can make existing users appear signed out.
2. Never delete or overwrite the legacy session until the secure copy has been read back and proven byte-for-byte equivalent.
3. Never log access tokens, refresh tokens, OTPs, serialized sessions, or secure-store contents.
4. Never silently fall back to plaintext writes after secure storage fails.
5. Keep migration account/session scoped; never combine credentials from different sessions.
6. Make every phase idempotent and safe to resume after process death.
7. Do not infer the old key or serialization from a different Supabase Flutter version or from PR #8.

## Required migration state machine

Persist only non-secret migration metadata (phase/version) separately; all session material remains in the legacy or secure store.

- **DISCOVER** — resolve the exact package version and inspect its source to identify the actual legacy storage key, JSON format, and read/write behavior.
- **READ_LEGACY** — read the legacy session through the compatible storage implementation. If absent, proceed as a new installation; do not fabricate a session.
- **VALIDATE_LEGACY** — decode with the exact SDK serializer and validate required fields/expiry without printing any value.
- **WRITE_SECURE** — write the original serialized value to platform secure storage using a stable app-specific key.
- **VERIFY_SECURE** — read back and compare the serialized bytes exactly. If mismatch or error, retain legacy data and stop migration.
- **ACTIVATE_SECURE** — only after verification, initialize Supabase with the secure adapter and verify the SDK can restore the same user/session identity without emitting credentials.
- **REMOVE_LEGACY** — remove the legacy key only after successful activation and a second secure read-back.
- **COMPLETE** — record a non-secret schema/version marker and make future launches use secure storage.
- **RECOVERY** — on interruption, resume from the last durable phase; never delete the only valid copy. If Keystore invalidation makes the secure copy unreadable, use the product's explicit reauthentication flow, not a plaintext fallback.

The actual implementation must determine whether the SDK exposes enough lifecycle control to perform this migration before normal Supabase initialization. If not, use a version-specific bootstrap wrapper or a controlled one-time compatibility release; do not race two storage adapters.

## Logout, account switching, backup and reinstall

- Sign-out must remove the active secure session through the SDK and clear any migration state that could restore it.
- Account switching must not expose the prior account's session or queued operations.
- Exclude session secrets and secure-storage metadata from Android cloud/device backup where supported and appropriate.
- Define behavior for reinstall, device transfer, Keystore invalidation, OS restore, and secure-store unavailability.
- No token, OTP, password, publishable/service-role credential, or serialized session may enter analytics, crash reports, debug logs, clipboard, or ordinary preferences.

## Exact prerequisites before implementation

1. Restore and inspect the authoritative `pubspec.lock` and Flutter/Dart toolchain versions.
2. Restore the Android platform project and inspect Gradle, Android Gradle Plugin, minSdk, manifest, backup/data-extraction rules and signing configuration.
3. Inspect the exact resolved `supabase_flutter` / `supabase` / `gotrue` package sources to establish `LocalStorage` interface and default key/serializer.
4. Select a `flutter_secure_storage` version compatible with the actual SDK/platform baseline; pin dependency resolution.
5. Design and review interruption-safe migration and recovery before changing bootstrap.
6. Obtain explicit authorization for migration tests, Flutter analysis, app execution and build. These remain prohibited under current project instructions.

## Acceptance cases (not run)

- Existing legacy session migrates and restores the same account.
- Failure before secure write leaves legacy session intact.
- Failure during secure write or read-back leaves legacy session intact.
- Process termination at every phase resumes without losing the only valid session.
- Secure initialization failure does not silently write new secrets to plaintext.
- Logout removes active secure session and does not resurrect it on next launch.
- Account switch cannot restore or leak previous account state.
- Keystore invalidation and restore/reinstall lead to documented reauthentication behavior.
- Logs and crash artifacts contain no session material.

## Explicit non-claims

This contract is not an implementation and does not prove the exact legacy storage key or SDK serialization. No package was added, no lockfile was generated, no Android files were changed, and no session was migrated. No tests, Flutter analysis, app execution, CI dispatch, build, Supabase operation, deployment, merge or release was performed.



## Implementation status — 2026-12-27

A custom Supabase `LocalStorage` adapter now moves the existing session from SharedPreferences into `flutter_secure_storage`. It validates the session payload, writes and reads back the encrypted copy, then removes the plaintext legacy copy. If verification fails, startup fails closed and the legacy value is preserved for retry. Phone/email OTP resend and global refresh-session revocation are exposed in the app.

The Android scaffold sets minSdk 23 for the secure-storage plugin. The migration and plugin have not yet passed a successful Flutter analysis/test/emulator run; the current GitHub quality workflow is in progress. PKCE verifier storage and account recovery provider configuration still require review.


The settings UI now also requests verified email and phone changes through Supabase Auth; the old contact remains active until the provider confirms the new contact. OTP resend controls use a 60-second client cooldown, while server/provider rate limits remain authoritative.
