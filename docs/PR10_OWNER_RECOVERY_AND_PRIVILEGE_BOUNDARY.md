# Gapino canonical owner recovery and privilege boundary

**Status: design contract only. No live owner binding, Auth user, Edge Function, secret, policy or database object was changed.**

## 1. Separate three identities

- **Authenticated principal:** the UUID in the verified Supabase Auth session, obtained server-side as `auth.uid()`.
- **Canonical application owner:** the single server-controlled owner record and its immutable binding to the authenticated principal.
- **Public founder presentation:** the display string `Majid Naraghizadeh`, branding and About-page text.

These are not interchangeable. A matching display name, phone text, email text, profile field, client metadata, device identifier, local flag or hard-coded UUID must never grant owner privileges. Founder branding in the Flutter UI is presentation only.

## 2. Normal sign-in and new-device flow

1. User completes the configured Supabase Auth factor flow.
2. Server verifies the Auth session; the client never asserts its own owner status.
3. For an owner-only operation, the trusted server function/RPC reads `auth.uid()` and compares it with the canonical owner binding.
4. Missing, duplicate, malformed or mismatched owner records fail closed.
5. The client receives only the minimum result needed to render or proceed; it must not receive service-role credentials or owner-binding secrets.
6. Device biometrics may unlock a locally stored credential where supported, but a client-side biometric success is not a server authorization claim.

A successful ordinary login must not automatically imply administrative access.

## 3. Account switch, sign-out and stale work

- Every sensitive UI route and asynchronous operation captures the starting Auth UUID.
- Before and after each awaited operation, verify that the same Auth UUID remains active before presenting results or continuing dependent work.
- On sign-out or account switch, invalidate account-scoped pages, subscriptions, caches, selected conversation, pending UI state and queued operations for the previous account.
- Never transfer a pending operation, local cache entry, retry key, upload or message from one account to another.
- Server RLS and function authorization remain mandatory; client invalidation is defense-in-depth only.
- A session refresh for the same Auth UUID is not an account switch, but privilege-sensitive calls must still rely on server authorization.

The current app already contains route-boundary and messaging account-change guards. These do not replace RLS or server-side owner checks and are not proof that every page/service is covered.

## 4. Owner recovery is not a normal profile or RPC action

Owner recovery/rebinding must use a break-glass operational procedure outside ordinary user-facing app flows. Minimum controls:

- two-person approval by independently authorized operators;
- strong authentication for each operator, with phishing-resistant MFA where available;
- a documented reason, ticket/reference and explicit scope;
- verification of the target Auth principal through trusted provider records, not user-supplied phone/email strings alone;
- short-lived, least-privilege server-side access; no service-role key in the mobile client;
- transactional change with uniqueness/immutability constraints;
- immutable audit event recording actor, approver, previous/new binding identifiers, reason, timestamp and outcome (never credentials or tokens);
- notification to the owner through previously verified channels;
- immediate review and revocation of stale sessions/devices as policy requires;
- post-change verification and a tested rollback/recovery path.

No ordinary client endpoint may accept a new owner UUID or a boolean such as `is_owner=true`. Emergency access must not be a bypass around audit or approval.

## 5. Canonical record lifecycle requirements

The existing branch migration `backend/database/migrations/202612270002_protect_owner_identity.sql` guards UPDATE changes to `owner_uuid` and `owner_name` only. It is not complete lifecycle protection.

Before deployment, reconcile exact live definitions and enforce:

- one canonical row, protected against duplicate INSERT;
- no ordinary DELETE, TRUNCATE, replacement or delete-and-recreate;
- immutable Auth binding and every identity/role field;
- strict table grants and RLS (including service-role/operator separation);
- every owner-only function checks the server-side binding against `auth.uid()` and fails closed;
- fixed `search_path`, schema-qualified references, narrow EXECUTE grants and no caller-controlled dynamic SQL for SECURITY DEFINER functions;
- audited break-glass path only for owner replacement;
- backup/restore and migration procedures that preserve exactly one valid binding.

The currently checked-in migration is branch-only and has not been applied. Do not treat its two-field UPDATE trigger as satisfying these requirements.

## 6. Required inventory before implementation

Obtain and reconcile the complete ordered migration history and exact deployed definitions for `private.app_owner`, Auth binding columns, owner-check helpers, all privileged RPCs, table grants/RLS, triggers, Edge Function source/config/secrets, operator access, audit records, backup/restore and the legacy PHP/JWT administrative path. The deployed `owner-bind` function source was not found at the expected repository path during this review; its behavior remains unknown.

Do not author replacement SQL or change a deployed Edge Function based only on a function name or a prior inventory snapshot.

## 7. Acceptance scenarios (not run)

- A normal user cannot become owner by changing profile metadata, display name, phone/email text, request body, local storage or client source.
- A non-owner cannot call any owner-only RPC, including by spoofing another UUID.
- Missing, duplicate, malformed or mismatched canonical records deny owner operations.
- INSERT/DELETE/TRUNCATE/recreate and alternate privileged paths cannot replace the owner outside the approved recovery process.
- Two-person recovery is auditable, atomic and idempotent under interruption/concurrency.
- New-device sign-in receives no owner privilege until server binding is verified.
- Sign-out/account switch prevents old account data and pending operations from appearing under the new account.
- Old sessions and device access are revoked according to the recovery policy.
- Backup restore preserves exactly one canonical binding.

## 8. Explicit non-claims

This document does not establish that the current live database has a vulnerability or that current deployed policies are incorrect. It records source-visible gaps and required evidence. No live data, Auth account, Edge Function, secret, policy, trigger, migration, test, build, deployment or merge was changed or performed.
