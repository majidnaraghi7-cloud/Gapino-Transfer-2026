# Auth, media and SDK upgrade readiness review

**Assessment date:** 2026-12-27  
**Branch:** `unified-repair/2026-12`  
**Mode:** source review and documentation only; no tests, package resolution, build, or live backend access.

## Source snapshot reviewed

- `pubspec.yaml` — blob `6c80568634269205f1cc7cf1ae4d82a49c9194bc`
- `lib/services/supabase_auth_service.dart` — blob `6a08324f7dd25dabaf191435f4facf84e018e449`
- `lib/services/supabase_account_service.dart` — blob `010ca52c8e967f8b1599d29b72b09e8d0015122c`
- `lib/services/supabase_media_service.dart` — blob `03ac7271e5565c9516efd02f7fdbf90f0afec803`
- `lib/services/supabase_bootstrap.dart` — blob `f09a957627471187345ad71aec0531cabe9ef80b`
- `lib/main.dart` — blob `153237693a45e1bf13855e0ab592c90e5753d3fe`

The source contents were fetched from the active branch. This is a static review, not a runtime verification.

## Findings and required gates

### A. image_picker upgrade

- Current declaration is `image_picker: ^1.1.2`; latest reviewed stable is `1.2.4`.
- Version 1.2.4 requires Flutter 3.41 / Dart 3.11 or later. The declared Dart lower bound `>=3.4.0` is therefore insufficient unless the app's actual SDK baseline is raised.
- The current app calls `pickImage` for chat attachments and avatars. No `retrieveLostData()` call was found in `main.dart`.
- The plugin documentation recommends checking `retrieveLostData()` at startup because Android may recreate the app after the picker activity. Version 1.2.4 also documents this as a one-time read that clears returned lost data.
- Gate: add startup recovery only after designing how recovered media is bound to the correct account, conversation/profile operation, and durable operation ID. Do not automatically upload recovered files into whichever account happens to be active after restart.
- Android support for the current plugin line is API 24+; the real app minSdk remains unknown because the Android project is absent.

### B. Supabase Flutter upgrade

- Current declaration is `supabase_flutter: ^2.15.4`; latest reviewed stable is `2.18.6`.
- The changelog indicates 2.18.5 fixes cancellation of an armed reconnect after a dropped socket during app pause; 2.18.0 adds `RealtimeLifecycleOptions`; 2.17.0 extracts shared code and adds passkey and session URL/persist-session capabilities.
- The reviewed bootstrap uses default `Supabase.initialize(url:, publishableKey:)` and does not configure a custom auth storage adapter or lifecycle options.
- The app listens to `onAuthStateChange` in the auth gate and messaging/profile screens. Any upgrade must preserve event handling, account-switch invalidation, and realtime pause/resume behavior.
- Gate: inspect the full transitive dependency graph and changelog for the exact selected version, then validate session restore, OTP login, sign-out, account switching, realtime reconnect, and app pause/resume on the restored Android baseline.

### C. Session storage and secure local persistence

- The app currently relies on Supabase Flutter's default session persistence. No explicit secure storage adapter is configured in `SupabaseBootstrap`.
- `flutter_secure_storage 11.2.0` is not a drop-in replacement for the app's durable outbox. It is suitable for small key/secret material only when integrated with an encrypted local database and a defined key lifecycle.
- The 11.x migration is significant: v11 removed deprecated cipher algorithms and legacy Android options; upgrading directly from pre-v10 encrypted data can make existing data unusable. v11 requires Android API 24+; v11.2.0 uses Flutter's compileSdk setting rather than pinning compileSdk 37.
- Gate: do not switch session storage or add secure storage until the real Android baseline is restored and a migration/rollback/key-loss plan is reviewed. Preserve existing user sessions safely or explicitly design a forced reauthentication migration.

### D. Phone OTP and abuse controls

- `requestPhoneOtp` normalizes the phone number and calls `signInWithOtp`; there is no client-side cooldown or attempt counter in this service.
- Client-side cooldown alone is not a security control. OTP send/verify rate limits, abuse detection, and provider cost controls must be enforced server-side and verified against the actual Supabase Auth configuration.
- The six-digit code validation is input hygiene, not proof of server-side throttling or stronger authentication.
- Gate: verify server-side per-phone, per-IP/device and global rate controls, OTP expiry/replay behavior, provider configuration, and monitoring. Do not expose secrets or bypass server protections.

### E. Profile provisioning and report attribution

- OTP verification calls `ensureProfile`, which performs a client upsert into `profiles`. Its safety depends on authoritative RLS and schema constraints; those cannot be proven from this source file.
- `submitReport` sends `reporter_id` from the client. The database must ignore/reject spoofed attribution and derive reporter identity from `auth.uid()`; client-supplied identity is not authoritative.
- Gate: reconcile both operations against the complete live migration/policy history before treating them as secure. No live database changes were made.

### F. Avatar upload ambiguous outcomes

- `updateAvatar` uploads a new object, then updates `profiles.avatar_path`. If the metadata update throws, the catch block immediately attempts to delete the newly uploaded object.
- A network error can be ambiguous: the database update may have committed even if the client did not receive its response. Immediate object deletion could then leave a profile pointing to a missing avatar.
- Gate: do not treat an exception as proof of rollback. Retain the object on ambiguous outcomes, reconcile the profile reference server-side, and permit deletion only after a reference-aware cleanup claim proves the object is unreferenced. This should align with the existing media orphan cleanup proposal.
- The same rule applies to old avatar deletion: the server cleanup process must check every supported avatar reference, not merely the profile row.

### G. Chat image recovery and operation identity

- `_sendImage` uploads first and inserts the message afterward. The storage path uses a timestamp generated inside `uploadChatImage`; the caller does not provide a stable operation ID.
- No durable picker recovery or image outbox identity was found. If the app is killed or the session changes between upload and message insert, an orphan object can remain.
- Gate: generate a stable operation UUID before media selection/upload; persist it in an account-scoped durable outbox; pass it through upload and message creation; bind retries to the same payload; reconcile ambiguous outcomes; use reference-aware server cleanup only.

## Recommended sequence

1. Restore the authoritative Flutter and Android project metadata, including the actual Flutter/Dart, Gradle wrapper, AGP, Kotlin, JDK, compileSdk, targetSdk, and minSdk values.
2. Resolve and commit a lockfile from that exact baseline; do not infer transitive versions from caret constraints.
3. Review the selected Supabase Flutter version against auth, realtime, and session restoration callsites.
4. Raise the SDK baseline before considering image_picker 1.2.4; design account-bound picker recovery before adding `retrieveLostData()`.
5. Implement encrypted durable outbox/key lifecycle as a separate architecture task; do not use SharedPreferences for critical operation state.
6. Reconcile OTP throttling, profile RLS, report attribution, and media reference policies against authoritative migrations before any live change.
7. Only after explicit user authorization, perform dependency resolution, static analysis, tests, and Android builds.

## Source references

- Supabase Flutter changelog: https://pub.dev/packages/supabase_flutter/changelog
- image_picker changelog: https://pub.dev/packages/image_picker/changelog
- image_picker Android recovery guidance: https://pub.dev/documentation/image_picker/latest/index.html
- flutter_secure_storage changelog: https://pub.dev/packages/flutter_secure_storage/changelog
- Dependency matrix: `docs/PR10_DEPENDENCY_VERSION_COMPATIBILITY_MATRIX.md`

## Branch-only corrective changes recorded after review

Two narrow source changes were committed to avoid destructive cleanup after ambiguous network/database outcomes:

- `lib/services/supabase_account_service.dart`: removed immediate deletion of the newly uploaded avatar when the profile update throws. The update may have committed even if the response was lost; the object is retained for reference-aware reconciliation.
- `lib/services/supabase_messaging_service.dart`: removed immediate deletion of the uploaded chat image when message insertion throws. The insert may have committed even if the response was lost; the object is retained for reference-aware reconciliation.

These changes reduce the risk of deleting media that a committed database row already references. They do not solve durable operation identity, transactional writes, or orphan cleanup by themselves.

## Explicit non-actions

No dependency declaration or Android platform file was changed. No package resolution, lockfile generation, Flutter analysis, tests, CI/workflow, build, deploy, live Supabase operation, or PR merge was performed. The two source edits were committed to the working branch and fetched back for content verification only; runtime behavior remains unverified.
