# PR #9 — Transactional direct-conversation RPC contract

**Status:** design contract only — no SQL authored or applied  
**Date:** 2026-12-27  
**Branch:** `release-readiness/2026-12`

## Problem

The current client flow creates a conversation row and then creates membership rows in separate requests. A network interruption, policy rejection, process termination, or session transition between those requests can leave a conversation without its intended members. Client-side compensating deletion is not an atomic rollback and can itself fail.

## Required server contract

Implement one Postgres transaction exposed through one narrowly scoped RPC. The RPC must perform all validation and writes in a single transaction and return the canonical conversation UUID only after both conversation and membership records exist.

### Inputs

- The target user UUID (or a validated public username resolved server-side).
- Optional idempotency key generated once by the initiating client.
- No caller-supplied creator UUID. The creator must be derived from `auth.uid()`.

### Preconditions

1. Caller must be a non-anonymous authenticated account if anonymous auth is enabled.
2. Caller and target must be distinct, existing, eligible accounts.
3. Enforce blocks, privacy settings, contact/DM restrictions, account status, and any rate limits on the server.
4. Normalize and validate any idempotency key.
5. The function must not trust UI-provided role, owner, sender, or membership fields.

### Atomic transaction

1. Acquire a transaction-scoped lock or rely on a verified unique constraint to serialize duplicate create requests.
2. Resolve or create the canonical direct conversation.
3. Insert both participant membership rows in the same transaction.
4. Verify exactly the expected participants are present and that the caller remains authorized.
5. Persist the idempotency mapping, if used, and return the canonical conversation ID.
6. Any failure rolls back the conversation, membership rows, and idempotency record together.

### Idempotency and uniqueness

- Enforce one canonical direct conversation per normalized participant pair, if that matches product requirements.
- Use a deterministic ordered pair or a dedicated unique key; do not rely on client-side pre-checks.
- Repeating the same request must return the same canonical conversation ID.
- Reusing an idempotency key with a different target/payload must return a conflict.
- A retry after a lost response must not create another conversation.

### Authorization implementation

- Prefer `SECURITY INVOKER` with narrowly designed RLS policies and grants.
- If the exact schema makes a privileged function unavoidable, treat it as a public API security boundary: use a fixed safe `search_path`, derive caller identity from `auth.uid()`, explicitly validate every participant and operation, revoke EXECUTE from PUBLIC/anon, and grant only to the intended authenticated role. Do not add `SECURITY DEFINER` merely to bypass an RLS failure.
- Keep service-role credentials out of the Flutter client.
- Return only the conversation identifier and minimal non-sensitive status.

## Required schema evidence before SQL

The repository does not contain a complete mirror of the live Supabase migration history. Before writing migration SQL, obtain the exact current definitions for:

- conversation and membership tables, columns, foreign keys, uniqueness constraints and triggers;
- all SELECT/INSERT/UPDATE/DELETE RLS policies and grants on those tables;
- current direct-conversation creation behavior and any existing RPCs;
- block/privacy/account-status tables and helper functions;
- any existing uniqueness rule for direct participant pairs.

Do not guess table names, column names, enum values, or policy names from the Flutter client.

## Acceptance criteria

- Two concurrent identical create requests produce one canonical conversation.
- A failure at any write stage leaves no partial conversation or membership rows.
- A caller cannot add an arbitrary third participant or create a conversation as another user.
- Blocked/private/ineligible targets are rejected server-side.
- A lost RPC response followed by retry returns the original conversation.
- RLS and grants prevent direct client writes that bypass the RPC contract, where appropriate.
- Tests cover concurrency, rollback, account switching, idempotency conflicts, and authorization only after explicit authorization to test.

## Non-actions

This document is a design contract. No SQL, migration, live schema, policy, grant, RPC, data, test, deployment, or release was changed.