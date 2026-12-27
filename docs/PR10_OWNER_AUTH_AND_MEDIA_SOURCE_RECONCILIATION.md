# Gapino owner, authentication and media source reconciliation

**Assessment:** 2026-12-27  
**Branch:** `unified-repair/2026-12`  
**Status:** branch-source review and release contract only. No live Supabase/Auth/Storage state was inspected or changed; no SQL, provider setting, dependency, Android platform file, test, analysis, build, deployment or merge was performed.

## 1. Owner security — current conclusion: not yet sufficient for release sign-off

The branch contains `backend/database/migrations/202612270002_protect_owner_identity.sql`. It creates a trigger preventing UPDATE changes to `private.app_owner.owner_uuid` and `owner_name`. The trigger is useful defense-in-depth but is not a complete owner lifecycle boundary:

- It does not by itself establish exactly one canonical owner row.
- It does not prevent INSERT of a duplicate row, DELETE, TRUNCATE, table replacement, or an alternate binding path.
- It does not prove that the owner UUID is bound to the authenticated principal via server-side `auth.uid()`.
- It does not prove that every privileged RPC/Edge Function checks that binding, or that grants/RLS prevent bypass.
- The migration is branch-only and has not been applied; the live schema, trigger state, grants, policies and migration history remain unknown.

The owner recovery contract in `docs/PR10_OWNER_RECOVERY_AND_PRIVILEGE_BOUNDARY.md` correctly separates Auth principal, canonical owner and public founder branding. Its two-person break-glass recovery and audited replacement process remains a design contract, not an implemented operational process.

**Decision:** keep owner identity as **Review required / P0** until the complete live migration history, canonical row constraints, owner-binding function/RPC source, grants/RLS, all privileged callsites and recovery controls are reconciled. The current trigger alone is not enough to call owner security complete.

## 2. Authentication and session lifecycle

Source reviewed:

- `lib/services/supabase_auth_service.dart`
- `lib/services/supabase_bootstrap.dart`
- `pubspec.yaml`
- `docs/PR10_SECURE_SESSION_MIGRATION_STATE_MACHINE.md`
- `docs/PR10_ACCOUNT_LIFECYCLE_DELETION_AND_DATA_RIGHTS.md`

Confirmed branch behavior:

- Phone and email OTP request/verification entry points exist; verification validates a six-digit input and calls `ensureProfile`.
- After profile provisioning failure, the service attempts sign-out only if the same newly authenticated UUID remains active. This avoids signing out a different account that may have signed in during the await.
- A simple `signOut()` wrapper exists.
- The bootstrap supplies only URL and publishable key to `Supabase.initialize`; no custom secure `LocalStorage` adapter is configured.
- `pubspec.yaml` contains `shared_preferences` and `supabase_flutter`, but no `flutter_secure_storage` dependency and no `pubspec.lock` is present in the checked tree.
- The checked tree has no Android platform directory, so minSdk, backup/data-extraction rules, Keystore configuration and signing setup cannot be established from this branch snapshot.
- No resend/cooldown control, password/recovery/change-contact, account deletion/export, or revoke-all-sessions method is evidenced in the reviewed Auth/account services. Provider-side capabilities may exist outside the repository and have not been checked.

**Decision:** OTP UI/service presence is not proof of provider configuration, server-side throttling, replay resistance, recovery or secure local session persistence. Do not switch session storage until the exact resolved SDK serializer/key, Android baseline and interruption-safe migration can be established. Preserve current sessions; do not make a blind secure-storage adapter swap.

## 3. Media and Storage source review

Source reviewed: `lib/services/supabase_media_service.dart`.

Positive client-side controls:

- Uploads require an authenticated user and caller-supplied expected owner UUID.
- Image byte signatures are checked against JPEG/PNG/WebP MIME declarations.
- Avatar and chat image uploads enforce byte-size limits and account consistency after upload.
- Avatar paths are scoped under the current user UUID; chat image paths include conversation UUID and uploader UUID.
- Signed URL lifetimes are clamped to 60–3600 seconds.
- Avatar URL generation checks that the path owner equals the current account.
- Chat URL generation validates path shape and conversation ID; comments explicitly rely on Storage SELECT policy to authorize conversation membership.

Remaining concerns:

- These checks are client-side path/input validation, not Storage authorization. The deployed bucket privacy, SELECT/INSERT/UPDATE/DELETE policies and membership checks remain unverified.
- Chat URL creation validates the conversation segment but does not independently query membership in the client; Storage RLS must enforce that the authenticated user is a member.
- Client-side owner path checks do not prove a user cannot access another user's objects by direct Storage API calls.
- User-facing delete methods can remove objects directly; deletion safety depends on policy and reference lifecycle. They must not be used as a substitute for reference-aware cleanup after ambiguous database outcomes.
- The existing cleanup Edge Function is dry-run/claim-gated by prior repository review; its proposal and function are not proof of live deployment or scheduled operation.

**Decision:** media client validation is useful, but private media remains **Review required / P0–P1** until all four bucket policies, object ownership rules, chat membership authorization, reference tables and cleanup claims are reconciled against the live schema.

## 4. Cross-cutting account boundary

The OTP verification service checks the same account UUID after profile provisioning and conditionally cleans up only its own session. Other source reviews record route-level account-switch guards in selected messaging/profile pages, but they do not prove every route, service, cache, notification future, signed URL or queued operation is account-isolated.

Acceptance must cover account A sign-out/account B sign-in, in-flight operations, cached private content, upload completion, realtime subscriptions, notification routes, and pending retry/outbox records. Server RLS and Storage policies remain mandatory.

## 5. Required next evidence and implementation order

1. Obtain the complete ordered live Supabase migration history and current definitions for `private.app_owner`, owner binding, triggers, grants, RLS and all owner-only RPCs/functions.
2. Read the actual deployed owner-binding function and enumerate every privileged operation; fail closed for absent/duplicate/mismatched owner state.
3. Reconcile Supabase Auth provider settings, OTP expiry/rate limits/replay semantics, recovery and session revocation.
4. Restore the authoritative Android project and dependency lock; inspect the exact resolved Supabase SDK storage interface and legacy serializer.
5. Implement and review interruption-safe secure session migration only after the above facts are known.
6. Reconcile all Storage buckets and policies, including chat membership checks and object lifecycle/cleanup.
7. Only with explicit authorization, run isolated tests, analysis and build verification. No such authorization is granted by this document.

## 6. Explicit non-claims

This review does not establish a live vulnerability or certify production security. It does not inspect live Auth users, provider settings, database policies, Storage buckets, Edge Function deployments, secrets, cron jobs or logs. No live data or configuration was changed. No tests, Flutter analysis, app execution, CI dispatch, build, deployment, merge or release was performed.
