# Gapino — Notification Account-Switch and Push Delivery Audit

Date: 2026-12-27
Branch: `fix/gapino-update-story-duplicate-2026-12-27`
Method: static review of `lib/features/notifications_page.dart`, `lib/api_service.dart`, and the previously recorded Supabase table/Edge Function inventory. No runtime or provider test was performed.

## 1. Account-switch race fixed in the review branch

The previous notification page loaded rows asynchronously without remembering which authenticated user initiated the request. If the account changed while the page remained mounted, a response started under the previous session could be installed into the currently visible page. The realtime channel was also created once for the initial user and was not rebound when Auth changed.

The review branch now:
- snapshots the authenticated user ID for each load;
- discards success and error completions if the active account changed;
- listens to Supabase Auth state changes;
- clears visible notification rows immediately on account change/sign-out;
- removes the previous realtime channel and subscribes using the new account ID;
- ignores realtime callbacks if their channel's account is no longer active;
- guards mark-read UI completion against an account switch;
- cancels the Auth listener and removes the active channel on dispose.

This is a client-side stale-state/privacy guard. RLS on the notifications table remains the authoritative data-access boundary.

## 2. Current delivery model

The Flutter page reads `public.notifications` and refreshes through a user-filtered Postgres Changes subscription. This supports in-app/realtime refresh while the app is connected; it does not establish operating-system push delivery when the app is backgrounded or terminated.

The previously inspected Edge Function inventory contained only `owner-bind`. No push-delivery Edge Function or clear device-token registration table was found in the reviewed inventory.

## 3. Missing push lifecycle

Before OS push can be called operational, the project needs:
1. platform permission/consent lifecycle for Android and iOS;
2. FCM/APNs token registration bound to the authenticated user and device installation;
3. token rotation, invalid-token removal, logout revocation and account-switch rebinding;
4. a server-side outbox/worker with retry, deduplication and delivery status;
5. re-check of block, privacy, membership and notification preferences at dispatch time;
6. payload minimization so message content and sensitive profile details are not exposed in lock-screen notifications by default;
7. provider credential storage outside the client and outside source control;
8. operational metrics, failure queues, retention and deletion policies.

Do not use client-submitted push tokens or client-generated notification events as proof of delivery or authorization.

## 4. Safe next order

1. Preserve the account-switch guard.
2. Design a device-installation registry with unique token ownership, token versioning and revocation semantics.
3. Define event-to-notification mapping and user preference rules.
4. Implement server-side outbox and provider adapters only after provider/credential ownership is approved.
5. Reconcile retries and token rotations; enforce block and membership checks at send time.
6. After the test hold is lifted, validate account switching, revoked tokens, duplicate events, offline delivery and background/terminated app behavior.

## 5. Non-actions

No device token, provider credential, push provider, Edge Function, SQL table, RLS policy, Auth setting or live notification was changed. No push was sent. No tests, app execution, Flutter analysis, CI workflow or APK/AAB build was run.
