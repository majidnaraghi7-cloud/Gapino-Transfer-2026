# Gapino — Live Supabase Database Snapshot and Remaining Work

Review date: 2026-12-26
Project: Gapino
Project ref: jibcjtvvzkixdcxzpzkm
Database engine: PostgreSQL 17.12
Scope: read-only catalog inspection and Supabase issue/advisor review.

## Safety boundary

This is a read-only snapshot and planning document. No schema, data, policy, role, grant, extension, storage, auth, function, trigger, or migration was changed. No migration was applied. No application test, PHP execution, Composer check, Flutter analysis, app execution, profiling, or APK build was run.

## Live database snapshot

The connected Supabase project was identified as Gapino and reported ACTIVE_HEALTHY in eu-west-1.

Live catalog inspection returned:
- 25 public base tables.
- All 25 public tables have RLS enabled.
- 69 public RLS policies.
- 17 non-internal triggers on public tables.
- 28 functions across public and private schemas.
- 61 public indexes.
- 0 public views.
- 170 public columns.
- 0 rows reported in each of the 25 public application tables by the table listing.
- Supabase migration history tool returned an empty migration list.

Important distinction: an empty Supabase migration history does not mean the schema is empty. The live database currently has the 25 application tables and their catalog objects, but there is no migration ledger recorded by the Supabase migration listing. Repository migration files and live migration history are separate sources and must be reconciled before any future deployment.

## Current advisor/issue snapshot

The current Supabase issue checks reported:
- Security category: complete, no findings returned.
- Health category: complete, no findings returned.
- Performance category: complete, with one unindexed foreign key and 28 unused-index informational findings.

Specific performance finding:
- `public.reward_claims.reward_id` foreign key has no covering index.

The 28 unused-index findings must not be interpreted as proof that those indexes are unnecessary. The database currently reports zero rows in the application tables and may have little or no representative production traffic. Keep them pending workload evidence; do not drop them based only on this lint.

The security advisor's clean result does not supersede the existing code-level reviews. Earlier static reviews identified function-level concurrency/idempotency concerns, search_path qualification concerns, RLS relationship/block-enforcement gaps, report moderation workflow gaps, and storage access-model questions. These require manual policy and function review.

## Database review remaining

The following work remains before the database can be declared integration-ready:

1. **Migration and schema provenance**
   - Reconcile the empty live migration history with repository SQL/migration files.
   - Identify the authoritative baseline, deployment order, drift, rollback plan, and backup/restore procedure.
   - Verify the actual PHP database is the same system or document its relationship to Supabase.

2. **RLS policy-by-policy authorization review**
   - Review all 69 policies against each product action and actor type.
   - Verify ownership, membership, role boundaries, UPDATE USING/WITH CHECK, anonymous access, and block/report enforcement.
   - Review policies on profiles, follows, blocks, reports, pages, posts, stories, groups, channels, conversations, messages, wallet, rewards, store, and subscriptions.
   - Confirm policy behavior for cross-user reads and media references.

3. **Functions and triggers**
   - Review all 28 public/private functions for SECURITY DEFINER/INVOKER, fixed search_path, schema qualification, EXECUTE grants, authorization checks, input validation, transaction boundaries, concurrency, idempotency, and secret exposure.
   - Review all 17 public triggers for correct timing, recursion safety, owner context, and side effects.
   - Reconcile the known grant_gold/purchase_store_item race and auth.uid search_path concerns from earlier reviews.

4. **Constraints, relationships, and indexes**
   - Reconcile all foreign keys, uniqueness constraints, checks, nullability, delete behavior, and indexes against app workflows.
   - Decide whether to add a covering index for reward_claims.reward_id after checking expected access patterns.
   - Retain unused indexes until representative query statistics and workload evidence justify changes.
   - Review query plans only after the owner lifts the execution/verification hold.

5. **Storage and media access**
   - Reconcile the four private buckets and their policies with profile avatars, public/visible posts and stories, and conversation-member attachment access.
   - Ensure upload, replacement, signed retrieval, deletion, and cross-user viewing match the intended privacy model.
   - Resolve the PHP-token/Supabase-Auth identity bridge before client Storage integration.

6. **Identity, sessions, and operational permissions**
   - Design and approve the PHP-to-Supabase identity mapping, account-link challenge storage, server-side session lifecycle, and least-privilege database roles.
   - Verify deployed runtime grants, migration owner separation, Data API exposure, and secret/configuration boundaries.
   - Do not assume repository migration files have been applied.

7. **Product data and backend coverage**
   - Complete database/API contracts for messaging attachments, pagination, groups/channels, notifications, reports/moderation, Gold ledger, rewards, subscriptions/payments, and ad management.
   - Confirm which features should be database-backed versus provider-managed.
   - Add audit/retention/cleanup strategy for security-sensitive records.

8. **Controlled verification and release**
   - After the owner explicitly lifts the hold, apply reviewed migrations in a backed-up controlled environment, run SQL/security/performance checks, validate API integration, and document rollback.
   - Only then mark database implementation complete.

## Practical completion assessment

The live schema foundation is present: 25 application tables, RLS enabled on all 25, 69 policies, 17 triggers, 28 functions, and 61 indexes. This is meaningful structural progress, not proof of production readiness.

The remaining work is substantial and spans policy semantics, function/trigger correctness, migration provenance, storage authorization, identity/session integration, product workflow coverage, and controlled verification. A single defensible percentage cannot be assigned until the policy/function reviews are itemized and the repository-to-live migration drift is reconciled.

Recommended order:
A. Establish schema/migration provenance and backup/rollback plan.
B. Finish the 69-policy and 28-function/17-trigger reviews.
C. Close identity/session and storage authorization dependencies.
D. Reconcile product workflow coverage and indexes/constraints.
E. Wait for explicit release of the no-test/no-mutation hold before applying any changes or verification.

## Explicit hold

No live database changes are authorized by this document. Do not apply migrations, alter policies, functions, triggers, grants, extensions, storage buckets, auth settings, or data until the owner explicitly approves lifting the hold.
