# Preview build permission and release gate

## Authorized preview-build scope

Until the first production release of Gapino, the project may produce a **private preview/test build** for the founder and the development review workflow.

This is a limited, manually controlled permission:
- A preview build is produced only after an explicit request in the conversation.
- It is for private installation and functional review, not public distribution.
- It must use a separate preview version/channel and must not overwrite or be confused with the production release.
- It does not authorize publishing to Cafe Bazaar, Myket, Play Store, or any public store.
- It does not authorize live Supabase schema changes, production secrets changes, Edge Function deployment, payment execution, or account deletion.
- Before a preview build, confirm the exact branch/commit and ensure that no production credentials or service-role secrets are packaged in the client.
- Build/test/analyze restrictions remain in force unless the founder's explicit preview-build request covers the specific operation.

## Current release blockers

1. FCM: Firebase Android configuration, server-side credentials, delivery Edge Function/worker, and scheduled/retry processing remain to be configured and deployed.
2. Comments: client service/UI exist, but the schema and RLS migration in this branch is source-only and has not been applied to the live database.
3. Video: client upload/player code exists, but private Storage bucket MIME configuration and end-to-end authorization/streaming have not been verified for MP4.
4. Account deletion: do not activate a worker until retention periods, financial record preservation, cancellation window, legal basis, and audit requirements are approved.
5. Zarinpal refunds: provider-side GraphQL OAuth integration, idempotent refund submission, status polling/webhook verification, and financial reconciliation remain undeployed.
6. Theme: continue replacing page-level fixed colors with shared semantic theme tokens.
7. Legal: final terms/privacy/retention documents require verified operator details, actual data flows, contact details, and jurisdiction-specific review.

## Operational safety

The source migration is not applied automatically. No live database, Auth/Storage settings, secrets, payment provider, or deployed Edge Function is changed by this document.
