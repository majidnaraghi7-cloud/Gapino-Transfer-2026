# Gapino — Repository-to-Live Database Migration Reconciliation

**Review date:** 2026-12-26  
**Repository branch:** `design/no-ci-completion`  
**Live Supabase project:** `jibcjtvvzkixdcxzpzkm`  
**Mode:** Static repository inspection plus read-only live catalog/history review. No database changes, migration application, tests, app execution, or build.

## Executive conclusion

The repository does **not** currently contain a reproducible Supabase migration stream for the live Supabase schema.

The checked-in SQL artifacts inspected in this pass are:
1. `backend/database/schema.sql` — a bootstrap schema for the separate legacy PHP PostgreSQL application database.
2. `backend/database/migrations/001_add_supabase_identity_mapping.sql` — a migration for that same PHP database's `users` table, not a Supabase migration.

The repository has no `supabase/` directory at the reviewed branch root. The live Supabase migration-listing tool previously returned zero recorded migrations. Therefore, neither checked-in SQL file should be treated as the canonical migration history or baseline for the live Supabase project's 25 `public` tables.

## 1. Repository SQL inventory

### A. `backend/database/schema.sql`

This file defines a legacy PHP API schema with tables:
- `users`
- `otp_codes`
- `user_lookup_attempts`
- `rooms`
- `conversations`
- `conversation_members`
- `messages`
- `subscriptions`
- `payment_orders`
- `reports`

It also creates `pgcrypto`, several indexes, and inserts four default public rooms.

This schema is structurally different from the live Supabase schema. It uses the PHP `users` identity table and its own conversation/message/subscription/payment/report model. It is not a dump of the live Supabase `public` schema.

**Static bootstrap concern:** the seed statement inserts four default rooms and ends with `ON CONFLICT DO NOTHING`, but the inspected `rooms` table definition has no unique constraint or unique index on the room title or another seed key. Consequently, rerunning the bootstrap SQL can insert duplicate default rooms; `ON CONFLICT DO NOTHING` does not deduplicate rows when no applicable unique/exclusion constraint exists. This should be corrected in a future reviewed PHP-database migration or by a deterministic seed strategy, not by rerunning this file blindly.

Other observations:
- `CREATE TABLE IF NOT EXISTS` makes object creation repeat-tolerant but does not reconcile changed column definitions.
- The file mixes schema setup and seed data, so it is not a clean incremental migration stream.
- The `reports` table here is a different design from Supabase `public.reports`: PHP reports reference `users` and `messages`; Supabase reports use `profiles`, `target_type`, `target_id`, and `target_user_id`.
- The PHP schema's `conversations` and `messages` design differs from the Supabase group-aware conversation model.

### B. `backend/database/migrations/001_add_supabase_identity_mapping.sql`

This file alters the legacy PHP database's `users` table by adding `supabase_auth_user_id` and a partial unique index. Its own comments describe it as a staged mapping field and explicitly say it does not create Supabase Auth users or link existing accounts.

This is a PHP-database migration, despite the Supabase wording in its filename and column. It must not be applied to the Supabase project's `public` schema. The live Supabase identity model uses `public.profiles.id` referencing `auth.users(id)`; the PHP database has a separate `users.id` primary key and phone identity.

Only one file was present in `backend/database/migrations/` at the reviewed branch.

### C. Supabase migration directory

The reviewed repository root has no `supabase/` directory, and no Supabase migration SQL stream was found in the inspected root/directory structure. The live migration-listing tool returned zero entries in the prior live snapshot.

**Result:** the Supabase schema is currently not reproducibly represented by a checked-in migration baseline in this repository.

## 2. Live Supabase model versus PHP model

| Concern | Legacy PHP database | Live Supabase |
|---|---|---|
| User identity | `users.id` UUID; phone unique | `auth.users.id`; `public.profiles.id` FK to Auth |
| OTP | `otp_codes` table in PHP schema | Supabase Auth provider/session model; no equivalence implied |
| Conversations | `conversations`, two-party `conversation_members` | group-aware conversations and membership |
| Messages | message references either room or conversation; optional attachment URL | conversation-based messages with Supabase RLS |
| Groups/channels | rooms are the legacy public chat concept | separate groups, channels and membership tables |
| Payments | `subscriptions`, `payment_orders` | Gold subscriptions, wallet/ledger, rewards/store model |
| Reports | target user/message fields | typed target fields for user/post/story/message/group/channel |

Do not merge these histories or assume a column/table in one database exists in the other.

## 3. Important migration and rollout risks

1. **Wrong-target risk:** applying `001_add_supabase_identity_mapping.sql` to Supabase would target a `users` table that is not part of the described live Supabase public model and is not the intended identity mapping location.
2. **Untracked Supabase baseline:** zero live migration-history entries means future DDL cannot be safely versioned until an accurate baseline is generated and reviewed.
3. **Schema drift:** the PHP bootstrap file is not a versioned migration history and `IF NOT EXISTS` does not reconcile existing definitions.
4. **Seed duplication:** default room rows can be duplicated on rerun due to missing uniqueness enforcement.
5. **Identity ambiguity:** the PHP UUID and Supabase Auth UUID are distinct identity domains; phone equality or a client-supplied UUID is not proof of account ownership.
6. **Rollback gap:** no verified baseline/rollback pair was identified in the inspected files.
7. **Data migration gap:** no approved data transfer mapping exists for legacy rooms/messages/subscriptions/reports to Supabase entities.

## 4. Recommended separate migration streams

### Stream A — PHP PostgreSQL

- Establish the deployed PHP database host/version/schema and current migration state.
- Treat `backend/database/schema.sql` as a bootstrap reference, not a safe repeatable migration.
- Introduce a PHP-specific migration ledger/tooling after confirming deployment conventions.
- Make room seeding deterministic with a stable unique key or an idempotent seed operation.
- Keep `001_add_supabase_identity_mapping.sql` in this stream only, after identity bridge approval, backup, and a verified target schema.
- Reconcile the current PHP report/message/subscription schema with actual route behavior before any change.

### Stream B — Supabase

- Capture a full schema-only snapshot of the live project: schemas, relations, constraints, indexes, functions, triggers, policies, grants/default privileges, publications, extensions, and Storage policies.
- Generate a baseline using the current supported Supabase CLI workflow only after the repository's CLI/config conventions are established.
- Review the generated baseline against the live catalog; it must not recreate or destructively rewrite existing objects when applied to a fresh environment.
- Commit a clearly named Supabase migration directory and document baseline provenance.
- Add future incremental migrations only after baseline reconciliation.
- Keep live and staging projects distinct and define backup/restore and rollback before applying changes.

### Stream C — Cross-system identity/data integration

- Maintain separate PHP and Supabase migration ledgers.
- Define the mapping between PHP `users.id` and Supabase `auth.users.id`/ `public.profiles.id`.
- Link only after independent proof of both account credentials and verified phone ownership.
- Define ownership of each domain (auth, profile, messages, media, Gold, payments) so two systems do not both become authoritative for the same record.
- Do not bulk copy or rewrite data without inventory, backup, reconciliation rules, and explicit approval.

## 5. Actions deliberately not taken

- No Supabase baseline was generated or committed.
- No migration file was renamed, moved, or applied.
- No live SQL DDL, GRANT, REVOKE, seed, or data change was run.
- No PHP schema was executed.
- No tests, PHP/Composer commands, Flutter analysis, app execution, GitHub workflow, or APK build was run.
- The active branch remains `design/no-ci-completion`; `main` was not changed.

## 6. Next read-only work

1. Inspect every checked-in SQL reference and search for SQL embedded in deployment/configuration files to ensure no second migration stream was missed.
2. Compare all live Supabase object definitions to any SQL source snippets in docs and identify which are authoritative, illustrative, or obsolete.
3. Prepare a schema-baseline manifest listing every live object and the repository source (or “no source”) for it.
4. Separately inventory the deployed PHP database and migration mechanism when connection metadata is available; repository files alone cannot establish deployed PHP state.

The user's hold remains active. All database writes, migrations, code execution, tests, and builds remain deferred until explicit approval.


## Revalidation addendum — 2026-12-27

The historical snapshot above is superseded in the following respects:

- The active review branch now contains `supabase/migrations/README.md`; the repository does have a `supabase/` directory, but it contains only the migration-history inventory, not the executable SQL bodies.
- The active Supabase project is healthy and its read-only migration inventory returned **26 remote migration records**, not zero. Exact version/name pairs are recorded in the README.
- The key conclusion remains: there is still no reproducible Supabase migration stream. The 26 remote names are metadata only; exact SQL bodies and a verified pre-existing base schema are missing. Do not generate substitute SQL from names, replay guessed migrations, or treat the PHP SQL files as the Supabase baseline.
- The PHP schema and `001_add_supabase_identity_mapping.sql` remain a separate PHP database domain and are not Supabase migrations.

Current inventory source: `supabase/migrations/README.md`. Current launch implications are tracked in `docs/LAUNCH_BLOCKERS_AND_PARALLEL_EXECUTION_PLAN.md`. All observations remain read-only; no migration, DDL, DML, grant, or deployment was performed.
