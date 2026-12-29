# Notification privacy and account-boundary contract

**Status: source-review and implementation contract only. No notification RPC, push provider, RLS policy, preference schema, or live database object was changed.**

## 1. Confirmed source behavior

- `SupabaseAccountService.notifications()` selects a fixed set of fields and filters rows by `user_id = current Auth UUID`; after the request it checks that the same account remains active.
- `markNotificationRead()` updates only the selected notification ID under the same `user_id` filter, requests the affected row, and checks the account again after the await.
- `NotificationsPage` loads its initial future once and does not subscribe directly to Auth state changes. A request that completes while the old account is active can still be held by the page's Future after a later account switch unless the route is invalidated/recreated. Service-level post-await checking is not a permanent UI isolation boundary.
- Notification preferences in `SettingsPage` are stored as device-wide `SharedPreferences` keys (`gapino_notifications`, `gapino_sound`). They are local UI preferences, not per-account server preferences and not proof that push delivery is disabled.
- The repository does not establish a deployed push-token registration/revocation lifecycle, delivery authorization, notification payload minimization, or server-side preference enforcement.

These are source observations, not proof of deployed RLS behavior or of a live cross-account data exposure.

## 2. Account-bound UI lifecycle

- Each notification route captures the authenticated UUID when created and listens for Auth state changes.
- On sign-out or account UUID change, immediately clear displayed notification rows, pending futures, loading/error state and in-flight read markers; invalidate the route or replace its future for the new account.
- Do not treat token refresh for the same UUID as an account switch.
- Before and after every awaited mutation, verify the original UUID remains active before updating UI.
- Avoid keeping notification content in a global cache. Any future cache key must include the authenticated UUID and have explicit logout/account-switch invalidation.
- A notification ID alone is not an authorization credential.

## 3. Server-side read/write boundary

- RLS SELECT must restrict each notification row to its recipient (or a narrowly defined trusted service context).
- UPDATE must permit only the recipient to change the allowed read-state fields; recipient, actor, kind, body, target, creation time and delivery metadata must be immutable to ordinary clients.
- Do not grant ordinary clients INSERT, DELETE or arbitrary UPDATE unless a narrowly scoped policy explicitly requires it.
- Read acknowledgements should be idempotent and server timestamped; client wall-clock time must not be trusted for audit.
- Reconcile any SECURITY DEFINER function for fixed `search_path`, schema-qualified references, strict grants and `auth.uid()`-derived recipient identity.

## 4. Payload privacy and deep links

- Push payloads should contain only opaque notification identifiers and minimal routing hints; fetch private content after authenticated app launch.
- Never put private message bodies, sensitive report details, access tokens, signed media URLs or secrets into push payloads, analytics, crash logs or lock-screen previews by default.
- Validate target type/ID again after navigation; enforce the target's current privacy and membership rules at read time.
- Expired, deleted, blocked, or no-longer-visible targets should show a safe unavailable state without leaking whether a private object exists.
- Rate-limit delivery and avoid duplicate notifications through a server-side event/outbox identifier and unique delivery constraint.

## 5. Per-account preferences and device token lifecycle

- Distinguish device-local sound/display settings from account-level notification categories and server-side push opt-in.
- If preferences are intended to follow an account across devices, store them in a recipient-owned server record with strict RLS and account-scoped reads/writes. Do not silently interpret current device-wide SharedPreferences as authoritative server consent.
- Push tokens are device credentials: bind each token to the authenticated user and installation, rotate on provider changes, and revoke/unbind on logout, account switch, token invalidation and user-requested opt-out.
- A token must never remain associated with the previous account after another user signs in on the same device.
- Store no service credentials in the client. Server delivery should use provider credentials only in trusted infrastructure.

## 6. Required evidence before implementation

Obtain the exact deployed notification table schema, constraints, triggers, RLS policies and grants; notification creation sources; push provider/Edge Function implementation; device-token table; preference model; delivery retry/outbox/idempotency design; and all relevant migrations. The current repository snapshot does not contain enough evidence to safely invent a notification RPC or push-token schema.

## 7. Acceptance scenarios (not run)

- User A's notifications are never displayed after User B signs in on the same device.
- Sign-out clears visible notification content and in-flight page state immediately.
- A user cannot read, update, forge or delete another user's notification by changing an ID or request body.
- Ordinary clients cannot alter actor, recipient, content, target or creation metadata.
- Push tokens are unbound from A before being associated with B.
- A disabled category or opted-out device receives no corresponding push after server acknowledgement.
- Push payloads and logs contain no private content or credentials.
- A notification deep link rechecks authorization at destination time.
- Duplicate event retries do not create duplicate deliveries.

## 8. Explicit non-claims

No live notification rows, RLS policies, grants, push tokens, provider settings, Edge Functions, secrets or delivery jobs were inspected or changed in this pass. This contract does not claim that a live cross-account leak exists. No test, Flutter analysis, app execution, CI dispatch, build, deployment or merge was performed.

## Repository inventory update — 2026-12-27

- The checked branch tree contains only one Supabase Edge Function directory: `media-orphan-cleanup`. No push-delivery Edge Function, notification-token registration/revocation function, or notification delivery worker is present in the repository tree inspected.
- `pubspec.yaml` declares Flutter, HTTP, SharedPreferences, Supabase Flutter, and image_picker; it does not declare a Firebase Messaging or other push-notification client package in this snapshot.
- The checked repository tree contains no Firebase/FCM configuration candidate such as `google-services.json`, and no push-specific Android configuration file was found by filename inventory. Android platform files are not present in the checked tree snapshot used for this review.
- `supabase/config.toml` configures only `media-orphan-cleanup` and sets `verify_jwt = false` for that function. This is not a push implementation and does not establish that no provider exists outside the repository.
- Therefore push notifications are not evidenced as implemented in this branch. Before describing them as available in a store listing, add a reviewed provider/client integration, authenticated token lifecycle, server-side delivery worker, privacy-safe payload contract, per-account preference semantics, and end-to-end verification.
- This is a repository-only inventory. It does not inspect or prove the absence of provider settings, secrets, functions, or jobs in the live Supabase project or external provider consoles. No dependencies were installed, no Android configuration generated, and no tests/build/runtime or live operations were performed.
