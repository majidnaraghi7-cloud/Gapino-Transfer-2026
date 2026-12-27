# PR9 Supabase service/schema contract gap

## Why this gate exists

The repository does not contain a complete, replayable Supabase schema for the active Flutter services. The presence of `backend/database/schema.sql` must not be mistaken for the Supabase project's live schema.

`backend/README.md` describes that SQL file as the PostgreSQL schema for the separate PHP REST API foundation and instructs operators to apply it to the PHP backend database. The SQL defines a legacy `users` identity model and legacy report/message columns. It does not define the Supabase Auth-backed tables and RPCs used by the current Flutter client.

## Active Flutter service contract observed in source

- **Messaging:** `profiles`, `blocks`, `conversations`, `conversation_members`, `messages`.
- **Account:** `profiles`, `reports`, `notifications`.
- **Wallet:** `wallet_accounts`, `gold_transactions`, `store_items`, `coin_packages`, `gold_subscriptions`.
- **Wallet RPCs:** `purchase_store_item`, `claim_reward`, `transfer_wallet_coins`.
- **Storage buckets:** `avatars`, `chat-attachments`.

These names and fields are client expectations, not proof that the live Supabase project has matching definitions, grants, RLS policies, indexes, constraints or RPC signatures.

## Concrete mismatch warning

The legacy PHP `backend/database/schema.sql` defines `reports` using `reporter_id`, `target_user_id`, `message_id`, `reason`, `status`, and `created_at`. The current Supabase account service writes `reporter_id`, `target_type`, `target_id`, `reason`, and `details`. This is not a valid basis for changing either schema: they are different backend contracts and must remain separate until the Supabase migration history is inspected.

The mirrored SQL also does not define the wallet tables or RPCs listed above. The legacy PHP messages table has a sender/client-message unique index, but that does not prove that the Supabase messages table has the same index or replay semantics.

## Required read-only reconciliation before integration testing

1. Obtain the complete Supabase migration history and exact SQL bodies for the target project.
2. Compare each active service query, selected column, insert/update payload, RPC parameter and storage bucket with that authoritative schema.
3. Verify RLS policies and grants for every exposed table and Storage bucket; check that each write has both row ownership and immutable identity constraints.
4. Verify wallet RPCs are transactionally safe, authorize the caller from `auth.uid()`, bind request IDs to the complete payload, and return stable replay results.
5. Verify the Supabase message idempotency unique constraint and same-payload replay behavior before implementing offline retry.
6. Keep the PHP/JWT database contract separate. Do not copy PHP SQL into Supabase or assume that a Supabase migration can be applied to the PHP database.
7. Only after schema reconciliation, prepare isolated test-account coverage. Live changes remain separately gated.

## Current boundary

This document records a source-to-schema gap only. No Supabase project was queried or changed in this pass. No migration was applied, no SQL was executed, and no tests, Flutter analysis, CI dispatch, build, deployment or merge was performed.
