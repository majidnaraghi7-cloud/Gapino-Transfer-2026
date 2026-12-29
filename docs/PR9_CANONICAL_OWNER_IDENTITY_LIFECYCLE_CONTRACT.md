# PR #9 — Canonical owner identity lifecycle contract

**Status:** source review and design contract only  
**Date:** 2026-12-27  
**Branch:** `release-readiness/2026-12`

## Current repository evidence

The branch contains `backend/database/migrations/202612270002_protect_owner_identity.sql`. It creates a trigger that rejects UPDATE changes to `private.app_owner.owner_uuid` and `owner_name`. The trigger function uses a restricted search path and revokes direct EXECUTE from PUBLIC, anon and authenticated.

This migration is branch-only and has not been applied to the live project. It protects two fields on UPDATE only. It does not by itself establish the full owner identity lifecycle or prevent other privileged paths from changing ownership.

The repository does not contain a complete replayable Supabase migration chain or the full authoritative definition of `private.app_owner`, its Auth binding, all triggers, grants, delete paths, owner-check helper and owner-management routines. The deployed `owner-bind` Edge Function was reported in a prior read-only inventory, but its source was not found at the expected repository path during this branch review. Do not infer its implementation from its name or deployment status.

## Required canonical identity model

1. Exactly one canonical owner record must exist for the production project.
2. The owner UUID must be bound to the exact authenticated Supabase Auth user through a server-controlled immutable binding.
3. Display name `Majid Naraghizadeh` is presentation metadata; it is not an authentication factor or authorization secret.
4. A fixed UUID alone is not proof of identity. Every privileged operation must validate the current authenticated principal against the canonical binding.
5. Owner privileges must never be granted from client-provided UUIDs, profile metadata, phone strings, email strings, display names or device claims.
6. Owner account recovery and replacement must use a documented, strongly authenticated, audited break-glass process—not a normal client RPC.

## Lifecycle protections still required

- Prevent unauthorized INSERT of a second owner row.
- Prevent DELETE, TRUNCATE, replacement or delete-and-recreate attacks against the canonical owner record.
- Protect every Auth binding field, not only the owner UUID and display name.
- Ensure all owner-check functions fail closed if the record is missing, duplicated, malformed or bound to a different Auth user.
- Restrict all owner-management functions and Edge Function secrets to server-side operators.
- Ensure SECURITY DEFINER functions use a fixed safe `search_path`, explicit `auth.uid()` validation, narrow EXECUTE grants, and no caller-controlled dynamic SQL.
- Audit every owner privilege change, recovery, binding change and administrative action.
- Ensure ordinary profile edits cannot affect canonical owner identity or role claims.
- Verify backup/restore and migration procedures preserve the canonical binding without allowing a second owner.

## Authentication and device policy

Phone possession, email possession, passkeys and device biometrics are authentication/recovery signals only when verified by trusted platform/server mechanisms. A client-side check, SIM label, device identifier or biometric UI result must never independently confer owner privileges.

A new device must authenticate through Supabase Auth and then be checked against the canonical owner binding on the server. Device enrollment, revocation and recovery should be auditable. Avoid relying on phone-number ownership alone as the sole recovery factor.

## Required evidence before SQL or deployment

Obtain the exact live definitions and dependencies for:

- `private.app_owner` including every column, constraint, index, trigger and grant;
- the canonical Auth binding field and all routines that read/write it;
- `private.is_gapino_owner()` and every owner-only SECURITY DEFINER routine;
- the deployed `owner-bind` function source, deployment configuration and secret dependencies;
- policies and grants for owner tables and related admin tables;
- operational recovery, backup and audit procedures.

Then compare all insert/update/delete paths and test against an isolated database. Do not apply a partial trigger migration as if it were complete owner protection.

## Acceptance criteria

- No ordinary authenticated user can create, delete, replace or rebind the canonical owner.
- Owner status is derived only from the verified Auth UUID and server-side canonical record.
- Display name, phone text, email text, client metadata and device identifiers cannot grant privileges.
- Every owner-only function rejects missing/mismatched owner binding.
- Recovery/rebinding requires a documented break-glass process and creates an immutable audit event.
- Concurrent and interrupted migration/recovery operations cannot create duplicate owner records.
- Backup/restore preserves exactly one valid binding.

## Non-actions

No live owner record, Auth user, binding, Edge Function, secret, policy, trigger, migration, test, build or deployment was changed in this pass.


## Recovery and privilege-boundary supplement — 2026-12-27

See [PR10_OWNER_RECOVERY_AND_PRIVILEGE_BOUNDARY.md](PR10_OWNER_RECOVERY_AND_PRIVILEGE_BOUNDARY.md) for the separation between authenticated principal, canonical owner record and public founder presentation; new-device checks; account-switch invalidation; and the two-person audited break-glass recovery process. The existing two-field UPDATE trigger remains partial and branch-only. No owner status may be inferred from display name, phone/email text, client metadata, device claims or a hard-coded UUID.
