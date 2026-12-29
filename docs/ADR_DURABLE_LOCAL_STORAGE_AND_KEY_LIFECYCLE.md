# ADR: Durable Local Storage and Encryption-Key Lifecycle

- Status: **Proposed architecture; package selection intentionally deferred**
- Date: 2026-12-27
- Scope: offline message outbox, attachment staging metadata, and local recovery state.
- Decision owner: Gapino project owner.

## Context verified in the reviewed branch

- `pubspec.yaml` currently declares `shared_preferences`, `supabase_flutter`, `http`, and `image_picker`; it does not declare a secure local database or secure-key plugin.
- `pubspec.lock` is absent from the branch.
- The `android/` platform directory and Gradle configuration files are absent from the branch.
- The existing offline messaging contract explicitly prohibits storing message bodies or attachment bytes in plaintext preferences.
- Therefore, selecting a package version or editing platform-specific setup now would rely on an unknown Flutter/Android baseline.

## Architecture decision

Use a repository abstraction backed by an encrypted local database for durable outbox records. The database encryption key must be generated locally using a cryptographically secure random source and protected by the Android Keystore through a maintained platform secure-storage integration. The database file and attachment staging area must be excluded from cloud/device backup unless a reviewed backup design explicitly supports encrypted key recovery.

This is an architectural direction, **not a package/version selection and not an implementation claim**.

## Data placement

| Data | Storage | Rule |
|---|---|---|
| Outbox metadata and state | Encrypted database | Owner-scoped; unique operation UUID; transactional state updates |
| Message text payload | Encrypted database field | Immutable after first submission; remove/compact after confirmed acceptance per retention policy |
| Staged image bytes | App-private file storage | Never public; path referenced from encrypted DB; bounded retention |
| Database encryption key | Android Keystore-backed secure key wrapper | Never store raw key beside database or in preferences |
| Supabase access/refresh tokens | Supabase SDK session mechanism only | Never copy tokens into outbox records or custom logs |
| UI cache | In-memory only or non-sensitive preferences | Not authoritative and not a delivery queue |

## Key lifecycle

1. On first secure-store initialization, generate a random database key; do not derive it from user password, phone number, device identifier, or project constants.
2. Store the key using Android Keystore-backed protection; database access must fail closed if key retrieval fails.
3. On normal app restart, retrieve the protected key and open the encrypted database.
4. On logout/account switch, pause all workers and partition records by authenticated owner. Do not delete another account's records or replay them as the new owner.
5. Define explicit user-facing policy for logout retention, account deletion, and shared-device use before production.
6. If the Keystore key becomes unavailable (device reset, app data restore without key, key invalidation), do not silently create a new key and overwrite the old database. Enter a recoverable locked state, explain that local pending items cannot be decrypted, and preserve the encrypted file for a deliberate recovery/cleanup decision.
7. Do not export the key in backups. If encrypted backup/restore is ever required, design a separate user-controlled recovery protocol; do not weaken the device key protection.

## Required platform hardening

- Verify minimum Android API and package support from the actual restored Gradle project.
- Exclude database, WAL/SHM files, staged attachments, and key material from Android Auto Backup and device transfer unless a cryptographically sound recovery design is approved.
- Ensure temporary files are created in app-private storage with restrictive permissions.
- Avoid plaintext payloads in logs, analytics, crash reports, debug output, clipboard, and notification content.
- Apply database transactions to outbox insert + initial state, operation claim, retry scheduling, and acceptance transition.
- Use schema versioning and forward-only migrations; never silently drop pending records during local schema upgrade.
- Apply file-size, attachment-count, and total-queue quotas to prevent unbounded local storage use.

## Package selection gate

Before adding dependencies, restore and inspect:
- the complete `pubspec.lock`;
- Flutter and Dart versions used by the repository's intended CI;
- Android Gradle Plugin, Gradle wrapper, Kotlin, Java, minSdk and targetSdk;
- current app signing/application ID and backup configuration;
- license, maintenance activity, platform support, known security advisories, migration support, and recovery behavior of candidate packages.

Evaluate candidates against:
1. audited encryption implementation (not merely a database file password API);
2. Android Keystore integration and key invalidation behavior;
3. transactional writes, WAL behavior, migrations, and corruption recovery;
4. compatibility with the actual Flutter/Dart/Android toolchain;
5. maintained release cadence, documented security response, and acceptable license;
6. ability to keep binary attachments outside database while protecting them in app-private storage.

Do not choose a package based solely on popularity or a README claim. Do not introduce a custom cryptographic format or home-grown encryption.

## Acceptance gates (not run)

- Inspect database file, WAL/SHM, staged files, logs, and backup artifacts for plaintext.
- Confirm key is not present in preferences, app files, logs, or backups.
- Confirm key invalidation fails closed without destructive database recreation.
- Confirm process death during every outbox transaction leaves a recoverable state.
- Confirm account switching cannot expose or submit another owner's records.
- Confirm migration preserves pending operations and rejects unsupported downgrade.
- Confirm uninstall/reinstall and device backup behavior matches the declared retention policy.

## Explicit non-claims

No package has been selected or added. No Android project has been generated or edited. No lockfile has been created. No key, database, outbox, migration, test, Flutter analysis, CI run, APK build, deployment, or live Supabase change has been performed. This ADR records a safe decision boundary until the missing project baseline is restored.
