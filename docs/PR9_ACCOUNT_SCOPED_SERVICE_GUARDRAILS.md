# PR9 Account-Scoped Service Guardrails

## Scope

This change is limited to the PR9 branch. It does not modify live Supabase configuration, schema, policies, or data.

## Source corrections

- Reconstructed `lib/services/supabase_account_service.dart` after discovering a truncated username-validation expression and a duplicated trailing fragment in the committed source.
- Restored the complete username validation rule: 3–24 lowercase ASCII letters, digits, or underscores.
- Added account snapshots and post-await identity checks to profile reads/writes, profile provisioning, reports, notification reads, and notification-read updates.
- Added the same account-boundary checks to wallet reads and RPC mutations in `supabase_wallet_service.dart`.
- Added account-boundary checks around avatar/chat image uploads and signed chat-image URL creation in `supabase_media_service.dart`.

## Security interpretation

These client-side checks prevent stale results from being returned to a screen after the authenticated identity changes. They are defense-in-depth only. Supabase Auth, row-level security, storage policies, and server-side authorization remain the actual security boundary.

A mutation may already have reached the server before a client detects an account switch. The post-await check prevents the old operation's result from being presented as belonging to the new account; it cannot roll back a server-side operation. Idempotency and transactional guarantees must be enforced server-side.

## Verification status

- Source files were read back from the PR branch after commit.
- The repaired account service no longer contains the truncated regular expression or the duplicated trailing block.
- Wallet and media services contain the account identity checks.
- No Flutter analyze, tests, app execution, CI dispatch, APK/AAB build, or live Supabase operation was run. Those remain gated pending explicit user authorization.

## Nested route boundary

- `lib/main.dart` now wraps nested route content in an account-session boundary.
- The boundary captures the authenticated UUID when the route opens, listens for Auth state transitions, and replaces the route content with an account-changed notice when the UUID differs.
- This prevents already-loaded profile, notification, wallet-history, and store screens from remaining interactive under a different signed-in account. Messages retain their additional page/service-level checks.
- The boundary is client-side presentation protection; it does not replace server-side RLS or authorization.
