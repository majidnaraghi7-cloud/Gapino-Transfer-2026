# Gapino production parity audit — 2027-01-01

## Verified source baseline

- Canonical product branch: `work/gapino-six-axis-2026-12-29`
- Baseline commit recorded by the source registry: `800cf10e9744c27e19714f4aec53b88f0861e9b1`
- Recovery branch: `backup/gapino-active-2027-01-01-800cf10`
- The recovery branch exists and is kept separate from the product branch.
- This audit is documentation only. It does not change the production database, Edge Functions, secrets, Auth settings, payments, or user data.

## Supabase migration parity

- The live Supabase project currently reports **69 migration-history entries** (re-read from `supabase_migrations.schema_migrations` on 2027-01-01).
- The canonical product branch currently contains **one SQL file** under `supabase/migrations`.
- The SMS preparation branch contains the same single migration file; it does not resolve the gap.
- This is a source-of-truth and recovery gap. Do not fabricate the missing historical migrations or replay migrations against production.
- Read-only parity check: all 41 archived SQL files match the corresponding live ledger `statements[1]` values byte-for-byte and represent 40 distinct migration versions; one archival file duplicates an already source-backed migration.
- The 31 rows in `docs/recovered-migrations/source-map.md` now point to exact or SQL-equivalent source. Ten are byte-identical; 20 are equivalent after removing comments/formatting differences; one differs only by the equivalent explicit `NULL::text` default cast.
- The two problematic source candidates were replaced in the source map with exact ledger copies: version `20261227122430` (the prior candidate was an unapplied proposal) and version `20261227123600` (the prior candidate differed from the live payment/refund function).
- The source map now records the exact branch, path, and last-touch commit SHA for all 31 mapped records. The 38 remaining live records are represented by exact archival recovery copies; two additional archival copies preserve the exact live statements for the two divergent source candidates, and one archive file is a duplicate of an already source-backed migration. Never replay historical migrations or include customer data/secrets in the snapshot.

## SMS — ASA

- ASA is the intended SMS provider. Qasedak is not part of the current plan.
- The prepared `send-sms` Edge Function exists on `work/gapino-latest-baseline-sms-prep-2026-12-31`, not on the canonical product branch.
- The function source validates Supabase Auth Standard Webhooks signatures, normalizes Iranian mobile numbers, and forwards OTP requests to ASA REST v3. It fails closed when secrets are absent.
- The preparation document explicitly states that the Auth Send SMS Hook is not enabled and no OTP delivery has been verified.
- Before deployment/activation, ASA must confirm REST API permission for the account, sender authorization for `21700072`, and any OTP/service-pattern approval. Required credentials and the hook signing secret must be configured only in Supabase server-side secrets.
- Do not enable the Auth hook until those prerequisites are met; a missing secret or rejected provider request would block phone OTP login.

## Payments — Zibal

- Zibal is the intended payment provider. Zarinpal is legacy and is not the target provider.
- Live Supabase currently has active `zibal-checkout` and `zibal-callback` functions.
- The checkout function creates/uses an idempotent server-side order and saves the Zibal track ID. The callback verifies with Zibal, checks the confirmed amount against the order, and calls `record_verified_payment` to record fulfillment.
- No real or controlled end-to-end payment transaction has been verified in this audit. Therefore, do not claim payment acceptance or wallet credit is production-tested.
- Legacy Zarinpal functions remain deployed. Do not delete them until source references, pending/unfinished orders, and Zibal end-to-end reconciliation are checked and a rollback path is documented.

## Supabase security review

- Supabase's current security checks report leaked-password protection as disabled.
- The linter reports eight public `SECURITY DEFINER` functions executable by authenticated users. Source inspection found explicit caller checks in these functions (owner authorization for price administration; campaign-owner checks for campaign analytics/actions; authenticated-user checks for push-token and ad-event operations). The linter warning is still a review item, not proof of an exploitable bypass. Preserve the intended authenticated RPCs only after their authorization predicates and grants are tested; do not revoke them blindly.
- No production security setting was changed during this audit.

## Release gates

1. Reconcile the 70 live migration records with versioned schema/migration source without replaying history.
2. Complete ASA API permission, secret, Send SMS Hook and OTP delivery verification.
3. Run a controlled Zibal checkout/callback test, including duplicate callback/idempotency and exact amount verification.
4. Retire Zarinpal only after the above and pending-order checks.
5. Complete Android dependency resolution, analysis, tests, signed build and real-device acceptance before publishing an APK.

## Audit boundary

This is a read-only audit of live Supabase metadata/functions and GitHub source. No SMS was sent, no payment was initiated, no secrets were read or changed, no database DDL was run, no Edge Function was deployed or deleted, and no APK was built.
