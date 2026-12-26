# Gapino account-link database privilege design

## Status and evidence boundary

Design-only review of the repository's PHP PostgreSQL schema and account-linking documents. The repository does not establish which database roles exist in the deployed environment, which role the PHP API currently uses, or whether the deployed schema matches the checked-in schema. No live database was inspected or changed.

This document is not a GRANT script and must not be applied as a migration.

## Security objectives

The account-link feature should use the smallest database authority that can perform its job:

- The API runtime must not own tables or have schema-management privileges.
- The runtime must not be a PostgreSQL superuser, database owner, or role with `BYPASSRLS`.
- The account-link flow should update only the one approved identity-mapping field on the authenticated PHP account.
- Challenge records should be readable and mutable only by the account-link service path.
- Audit events should be append-only for the runtime.
- Migration and operational maintenance credentials must be separate from runtime credentials.

PostgreSQL grants alone cannot reliably restrict a broad application role to a particular HTTP route. If the current API uses one database role for every route, that role may already have wider access than the account-link feature needs. A separate narrowly privileged role or carefully reviewed database function boundary would be required for stronger isolation.

## Proposed role separation

Names below are illustrative and must be reconciled with the deployed environment:

- `gapino_owner`: non-login owner of application objects; used only by controlled migrations.
- `gapino_api_runtime`: login role used by the PHP API for ordinary application operations; no DDL, role management, ownership, superuser, or bypass privileges.
- `gapino_link_runtime`: optional dedicated login role for account-link operations only, if the deployment architecture can safely provide a separate connection/pool and prevent general routes from using it.
- `gapino_audit_reader`: optional read-only operational role granted only to specifically authorized staff or monitoring jobs.

Do not create these roles until the actual hosting model, current grants, connection pooling, and secret delivery are known. Do not place database passwords in the Flutter app, repository, or logs.

## Proposed capability matrix

| Object / capability | Migration owner | General API runtime | Dedicated link runtime | Audit reader |
|---|---|---|---|---|
| Existing application tables | DDL/owner as needed | Existing minimum CRUD only | No broad access by default | None |
| `users` | DDL/owner as needed | Existing required operations | Read own account; update only approved mapping column | None |
| `account_link_challenges` | Create/alter | No access by default | Select/insert/update required rows; no delete | None |
| `account_link_security_events` | Create/alter | No access by default | Insert only | Select only |
| Schema/table ownership | Owns objects | Never | Never | Never |
| DDL / role management | Controlled only | Never | Never | Never |

The exact existing API grants must be inventoried before changing them; this proposal does not imply that the current runtime role has the capabilities shown in the table.

## Column-level mapping restriction

If a dedicated link role is used, prefer column-level update authority for the mapping field rather than table-wide update authority. The role must not be able to change `is_admin`, `is_blocked`, `phone`, or other profile/security fields through the account-link path.

The identity mapping column and its unique index are only a constraint boundary, not proof that the caller is authorized. The service must still independently verify both credentials, derive the PHP user from the legacy session, and reject client-supplied identity IDs.

A column-level grant does not enforce every business rule. Transaction sequencing, verified-phone evidence, uniqueness conflicts, and challenge consumption remain service responsibilities or must be enforced by a carefully designed database function.

## Challenge-table privileges

The dedicated link service requires only the operations necessary to:
- create a challenge after the authenticated account and rate limits are checked;
- read and lock the matching challenge;
- increment failed-attempt count;
- mark a challenge consumed after successful proof;
- invalidate a challenge when delivery fails.

The general API role should not read challenge hashes unless its architecture makes separation impossible and the risk is explicitly accepted. The challenge table should not be exposed through client-facing data APIs.

Avoid granting broad table deletion to the runtime. Expiry cleanup should run through a separate controlled maintenance identity or a narrowly scoped function.

## Audit-table privileges

The account-link runtime should receive INSERT but not UPDATE, DELETE, or TRUNCATE on the audit table. The reader should receive SELECT only, with access restricted operationally. The migration owner retains schema ownership.

If audit retention requires deletion, use a separate maintenance identity and a documented retention job. Do not grant the API runtime deletion rights merely for convenience.

Successful mapping, challenge consumption, and the success audit event must still commit atomically. A database role split must not introduce a second independent transaction that can report success without the audit row or mapping.

## Safer database-function alternative

If a separate connection role is not practical, a narrowly scoped stored function may be considered. It must:
- accept only the minimum verified internal identifiers and challenge proof result needed;
- derive and validate ownership from database state rather than trusting client parameters;
- use a fixed, reviewed search path if `SECURITY DEFINER` is used;
- have a non-login owner that is not the application runtime;
- revoke default PUBLIC execute privileges and grant execution only to the intended runtime role;
- avoid dynamic SQL and avoid returning secrets;
- perform mapping, challenge consumption, and audit insertion atomically.

A `SECURITY DEFINER` function is not automatically safer. It increases the importance of owner, search_path, argument validation, grants, and review. Do not introduce one without a separate threat review.

## Required pre-change inventory

Before any grant or migration is considered:
1. Identify the actual PHP database host, database, schema, and PostgreSQL version without exposing credentials.
2. Record the runtime connection role and whether it owns any objects or has elevated attributes.
3. Inventory role memberships, schema privileges, table privileges, column privileges, default privileges, and function execute grants.
4. Confirm whether the application uses one shared connection role for all routes.
5. Confirm the exact deployed schema and migration history; do not assume the repository schema is already applied.
6. Back up the database and document tested restoration before privilege changes.
7. Prepare a rollback plan that restores the previous grants without broadening access beyond the known baseline.

No passwords, connection strings, or secret values should be copied into review documents.

## Static finding and current limitation

The checked-in `backend/database/schema.sql` defines application tables but does not define a complete least-privilege role model. The README describes setup but does not identify deployed role grants. Therefore the current runtime authority cannot be established from repository files alone.

The next implementation decision depends on the hosting provider and whether PHP can use a distinct account-link database connection. Until that is known, no privilege SQL should be authored for execution.

## Explicit hold

This document makes no database connection and performs no role or privilege changes. It does not authorize migrations, GRANT/REVOKE commands, PHP code changes, Supabase configuration, SMS setup, account linking, Flutter integration, tests, PHP execution, Flutter analysis, or APK builds. All remain paused pending explicit approval.
