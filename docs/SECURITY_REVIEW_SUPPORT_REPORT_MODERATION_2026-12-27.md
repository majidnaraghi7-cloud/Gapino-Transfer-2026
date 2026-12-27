# Support, Reports, Moderation, and Refund Review
Date: 2026-12-27
Branch: `unified-repair/2026-12`
Scope: read-only review of Flutter service calls and live PostgreSQL function definitions/ACLs. No live database, Auth, or Edge Function changes were made.

## Executive summary
The reviewed support and moderation RPCs have explicit server-side authorization. Their public-schema entry points are SQL invoker wrappers with an empty search path; privileged implementations live in the private schema, use SECURITY DEFINER with an empty search path, and perform ownership or moderator checks in the function body. The inspected ACLs list `postgres` and `authenticated`; no `anon` or `PUBLIC` execute grant was present in the returned ACLs.

## Support workflow
- `private.create_support_request`: requires `auth.uid()`; validates category, subject, and body; takes a per-user advisory transaction lock; caps open/in-progress requests at five; inserts the request and its first public message in one transaction.
- `private.list_my_support_requests`: returns only rows whose `user_id = auth.uid()`.
- `private.get_support_thread`: requires authentication and verifies the caller owns the request or is a moderator. Non-moderators only receive non-internal messages; moderators may see internal notes.
- `private.reply_support_request`: locks the request row, permits only its owner or a moderator, rejects closed requests, and honors `p_is_internal` only for moderators. A normal user cannot create an internal note by passing `true`.
- `private.list_support_requests` and `private.update_support_request_status`: moderator-only; status changes are constrained and recorded in `private.support_request_audit`.

## User reports
- `private.list_gapino_reports` and `private.review_gapino_report` require an authenticated moderator.
- Review locks the report row, validates the requested state, records reviewer/time, and appends an audit record to `private.report_review_audit`.
- Flutter `SupabaseAccountService` validates report target type, UUID shape, reason length, and detail length before submission. The server remains the authorization boundary.

## Refund moderation
- `private.list_order_refund_requests` and `private.review_order_refund` require an authenticated moderator.
- Review locks the request and only accepts a row still in `requested`; it records the decision in `private.payment_refund_audit`.
- **Approval is not a provider refund.** It only changes the request's review status. The previously completed payment audit remains applicable: no deployed Zarinpal refund processor was found, and provider-verified refund processing is still a separate release blocker. The UI and support workflow must not describe an approved request as money already returned.

## Flutter account-boundary review
- `SupabaseAccountService` and `SupabaseWalletService` capture the current user ID before sensitive reads/writes and check that the authenticated account has not changed after the request.
- Moderator RPCs are called through the same account-bound service; the database independently enforces moderator authorization.
- No new authorization policy or live database change is proposed by this review.

## Remaining work
1. Implement and verify the provider-side refund execution/reconciliation workflow before any request can be described as completed.
2. Continue reviewing UI state and lifecycle handling for support/report/moderation pages.
3. Keep all privileged authorization checks in database functions; do not rely on hidden UI routes or client-side owner flags.

## Verification boundaries
This review used read-only SQL inspection of function definitions, configuration, and ACLs plus source inspection of Flutter services/pages. No SQL mutation, migration, test, Flutter analyze, app execution, APK/AAB build, or deployment was performed.

## Client wording correction
The order-history and refund-moderation UI now explicitly label an `approved` refund request as a managerial approval only, and state that money is not returned until the provider refund flow is executed and server-confirmed. This is a wording safeguard, not a refund processor implementation.
