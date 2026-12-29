# Operational blockers and required owner decisions

## Account deletion and retention

The live system already records deletion requests in `private.account_deletion_requests` and supports cancellation. No automatic account deletion worker is enabled.

Do not deploy a destructive processor until the operator approves and publishes a retention schedule covering:
- paid orders, invoices, payment/refund receipts, tax/accounting records;
- wallet and virtual-currency ledger entries and chargeback/fraud evidence;
- active and expired subscriptions, entitlements, and marketplace transactions;
- moderation, abuse-prevention, and legal-hold records;
- user content, private messages, media objects, backups, and support tickets;
- the grace/cancellation period, deletion completion SLA, and recovery window.

The safe implementation should preserve legally required financial records, sever or pseudonymize direct identity links where lawful, delete non-required personal content and storage objects, revoke sessions, remove FCM tokens, and write an immutable deletion audit event. It must be idempotent and process only requests whose retention checks are complete. No period is invented in this document.

## Zarinpal refund processing

The database already contains an approved refund-request workflow and a privileged `record_verified_refund` routine. A live provider refund must not be initiated until the current merchant's authorized API product, OAuth client credentials, GraphQL endpoint/schema, refund eligibility rules, settlement state, and reconciliation identifiers are confirmed from the merchant's current Zarinpal documentation/account.

The refund worker must:
1. claim only moderator-approved requests and lock the request/order;
2. obtain a server-side OAuth token using secret credentials;
3. submit an idempotent refund with the exact approved amount and original payment reference;
4. query provider status until a definitive state is returned;
5. verify provider transaction/refund IDs and exact amount;
6. call `record_verified_refund` only after independent provider confirmation;
7. reconcile provider settlement reports and retry safely without double-refunding.

No OAuth credentials, GraphQL endpoint, refund request, or provider confirmation are available in the repository connection. No real refund has been attempted.

## FCM delivery

The live database now has a private token registry and an outbox queue. The `fcm-dispatch` Edge Function source uses FCM HTTP v1 OAuth service-account authentication and an authenticated worker header. It is not deployed or scheduled. Before deployment, configure `FCM_SERVICE_ACCOUNT_JSON` and `GAPINO_PUSH_WORKER_SECRET` as Edge Function secrets, then create a secure scheduled invocation that supplies the worker header. Never put these secrets in Flutter, GitHub source, or SQL literals.

## Theme migration

`GapinoPalette` is the canonical brand palette. The app shell's repeated background, panel, red and gold literals now reference it. Feature-page one-off colors remain to be migrated in a page-by-page pass; semantic colors (success, warning, error) should remain distinct from brand colors.
