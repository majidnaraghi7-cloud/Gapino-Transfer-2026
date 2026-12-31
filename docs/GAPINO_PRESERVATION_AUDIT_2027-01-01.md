# Gapino Preservation Audit — 2027-01-01

## Purpose
Read-only preservation snapshot for the current production Supabase project and canonical GitHub main. This document records observed state and safe next steps. It does not authorize production changes.

## Canonical source
- Repository: `majidnaraghi7-cloud/Gapino-Transfer-2026`
- Canonical branch: `main`
- Source baseline: `67adc70283dae7f67b742d82be68b5ecdddfb3db`
- Main documentation head at audit: `85287aba60be9856437ac375aa9ce5e0ad1a5d86`
- Pre-transfer main backup branch: `backup/gapino-main-before-latest-transfer-2027-01-01`
- Do not force-push or rewrite canonical history.

## Supabase project state observed
- Project ref: `jibcjtvvzkixdcxzpzkm`
- Project status: `ACTIVE_HEALTHY`
- PostgreSQL: 17.12
- Public base tables: 38; all 38 have RLS enabled.
- Private base tables: 18.
- Database functions across public/private: 131.
- Policies across public/private: 86.
- Storage buckets: `avatars`, `chat-attachments`, `post-media`, `story-media`; all observed as private.
- Eight active coin packages observed.
- Supabase development-branch listing returned no branches.
- Migration ledger returned 70 applied entries.

## Critical source-of-truth discrepancy
The canonical GitHub `supabase/migrations` directory currently contains only one SQL migration file, while the live Supabase migration ledger contains 70 entries. Do not replay, fabricate, squash, or mark historical migrations as applied to production to hide this drift. First obtain a schema-only snapshot from the live database and reconcile it with the migration history. Preserve production data and the migration ledger.

## Edge Functions observed
Active deployed functions:
- `zibal-checkout`
- `zibal-callback`
- `create-checkout-order`
- `owner-bind`
- `media-orphan-cleanup`
- legacy `zarinpal-checkout`
- legacy `zarinpal-callback`

The ASA adapter exists in GitHub at `supabase/functions/send-sms/index.ts`, but `send-sms` was not present in the deployed Edge Function inventory at audit time. Do not claim SMS is live. Required server-side secrets and Auth Send SMS Hook configuration must be verified in the Supabase dashboard without exposing secret values. Provider HTTP status 200 is accepted/queued, not proof of handset delivery.

Zibal functions are deployed, but deployment presence alone is not end-to-end payment verification. Do not retire legacy payment functions until pending transactions are checked and Zibal test/live verification is complete.

## Security observations
- Supabase security checks report leaked-password protection disabled.
- Eight SECURITY DEFINER functions are executable by authenticated users and trigger a warning. Source inspection found explicit owner, campaign-owner, or authenticated-user checks in their bodies. Do not blindly revoke EXECUTE or alter function security modes; review each function's grants and authorization behavior before any change.
- Performance checks returned no warnings at the time of audit.
- Main branch protection could not be inspected through the connected GitHub integration (403); this is unknown, not evidence that protection is absent.

## Preservation rules
1. No destructive SQL, bulk updates, data resets, or migration replay against production without a reviewed plan and explicit approval.
2. No secrets, service-role keys, webhook secrets, OTPs, or payment credentials in GitHub or chat.
3. Keep the pre-transfer main backup and all source branches until parity and build verification are complete.
4. Treat `main` as the only canonical source for new work. Integrate the divergent visual-polish branch only through a separate candidate branch and reviewed file-level diff; never overwrite main with it.
5. Before any schema change, obtain and verify an independent backup/export appropriate to the current Supabase plan, then test the migration against a non-production environment.
6. After each approved change, verify schema, RLS, relevant function behavior, logs, and application compatibility.

## Next safe work
1. Confirm Supabase backup/PITR availability and retention from the project dashboard; this audit did not verify backup restoration capability.
2. Export a schema-only snapshot and compare all schemas, functions, triggers, policies, grants, and storage rules against source.
3. Reconstruct the complete migration history in version control from verified artifacts only; do not manufacture old migration SQL from names.
4. Audit the eight SECURITY DEFINER functions individually, preserving intended access.
5. Verify ASA secrets/hook configuration without reading or disclosing secret values, then deploy and test only after a reviewed release plan.
6. Verify Zibal end-to-end in a controlled manner before any legacy payment retirement.
7. Review the visual-polish branch against current main; no visual changes were merged as part of this audit.

## Scope and limitations
This was a read-only audit of metadata and selected schema/function definitions. It did not inspect or export customer records, did not validate a restore, did not send an SMS, did not initiate a payment, did not deploy functions, and did not build or device-test an APK.
