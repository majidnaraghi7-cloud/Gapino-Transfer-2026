# Account deletion: retention and safe worker gate

Status: deletion worker and SQL are proposals on the development branch only. Nothing has been applied to Supabase or deployed.

## Verified database blockers

The live schema contains financial and audit relationships that make a blind Auth-user deletion unsafe:

- `public.store_orders.purchaser_id` and `recipient_id` reference `profiles(id)` with `ON DELETE RESTRICT`.
- `public.store_gifts.sender_id` and `recipient_id` use `ON DELETE RESTRICT`.
- `public.discount_redemptions.purchaser_id` and `recipient_id` use `ON DELETE RESTRICT`.
- `public.moderation_audit.actor_id`, `private.report_review_audit.actor_id`, and `public.reports.reviewed_by` have restrictive/no-action profile references.
- Several user financial records (wallet accounts, Gold subscriptions/transactions, reward claims and user items) are configured to cascade with profile deletion. Deleting the profile without first settling or archiving these records could destroy balances and audit history.

## Safe processing model

1. Record the request and a 14-day grace period.
2. Revoke active sessions and stop new account activity before processing.
3. Review unpaid orders, open refund requests, wallet/coin balances, Gold entitlements, store gifts, discount redemptions, owned channels/pages/groups, reports and audit records.
4. Apply an approved retention/anonymization policy to financial and moderation records. Preserve records required for accounting, fraud prevention, dispute handling and law; remove or pseudonymize unnecessary personal data.
5. Record a documented server-side retention review. The proposed worker now refuses to claim a request unless `ready_to_delete=true` and `retention_reviewed_at` is set.
6. Delete private media and the Auth account only after all blocking references and entitlements have been resolved. Record completion/failure and retain an auditable request record.

## Why the worker is not enabled

The current database has no approved retention duration, no approved pseudonymization model for financial records, and no owner-approved policy for remaining balances or active subscriptions. A worker that simply calls `auth.admin.deleteUser` would fail on restrictive foreign keys or risk cascading away records. The review gate is intentionally closed by default.

## Decision needed before production

The publisher must approve the applicable legal jurisdiction, financial-record retention period, treatment of unspent coins/Gold and gifts, and whether a pseudonymous customer ledger is required. This is a release gate, not a code-only task.
