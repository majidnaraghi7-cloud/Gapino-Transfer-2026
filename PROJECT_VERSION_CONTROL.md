# Gapino — Canonical Source, Recovery and Maintenance Policy

## Verified source of truth

- Repository: `majidnaraghi7-cloud/Gapino-Transfer-2026`
- Active product branch: `work/gapino-six-axis-2026-12-29`
- Verified checkpoint: `800cf10e9744c27e19714f4aec53b88f0861e9b1`
- Recovery branch created from that exact commit: `backup/gapino-active-2027-01-01-800cf10`
- `main` is not the active product baseline.
- This is a source checkpoint, not a release-readiness claim.

## Provider decisions

- Payment provider: Zibal. Do not add new Zarinpal dependencies.
- SMS provider: ASA. Do not add Qasedak or other SMS providers.
- Provider credentials and webhook secrets must remain in server-side secret storage and must never be committed to Git or placed in Flutter.

## Branch and version rules

1. At the start of each work session, read this policy and `ACTIVE_VERSION.json`, then query the current active branch HEAD from GitHub.
2. If HEAD differs from the registry, inspect every intervening commit and compare the complete tree before updating the registry.
3. Create a new backup branch from the exact active SHA before merges, rebases, dependency migrations, schema changes, or other risky operations.
4. Keep each workstream isolated in its own branch created from the latest verified active SHA.
5. Integrate through pull requests targeting the active product branch, never `main` by default.
6. Do not merge divergent branches wholesale. Selectively port changes only after file-level diff review and dependency analysis.
7. Do not force-push, delete, or overwrite active and backup branches.
8. Update `ACTIVE_VERSION.json` and append to `OPERATIONS_LOG.md` only after the new source checkpoint is verified.
9. A branch timestamp or a larger commit count does not establish that a branch contains the newest complete product.
10. Keep a clean recovery point before any production Supabase operation.

## Supabase parity and backup

- The active Supabase project is `jibcjtvvzkixdcxzpzkm`.
- The database currently reports 62 recorded migrations, while the repository's active branch contains only one SQL migration file. This is a critical reproducibility gap.
- Before applying new schema changes, export a schema-only snapshot and reconcile the migration history with the repository. Never fabricate historical migration files from the current schema.
- Record every new migration in Git before applying it to production when feasible; verify the resulting schema after application.
- Back up database schema and data using Supabase-supported backup/export facilities appropriate to the plan. Keep backup artifacts outside Git if they contain user data.
- Review RLS policies, grants, functions, triggers, storage policies and Edge Function configuration as part of every backend release.
- Never expose service-role keys, database passwords, payment merchant credentials, SMS credentials, or webhook secrets in logs or chat.

## Current known integration gates

### ASA SMS
- Adapter source exists in Draft PR #24 on `work/gapino-latest-baseline-sms-prep-2026-12-31`.
- It is not part of the active baseline, is not confirmed deployed, and the Supabase Auth Send SMS Hook is not confirmed active.
- Activation requires ASA REST API permission, sender authorization, server-side secrets, hook signing secret, and end-to-end OTP receipt/fail-closed tests.
- A provider accepted/queued response must not be described as handset delivery.

### Zibal payments
- Zibal checkout and callback functions are deployed in the active Supabase project and the active branch contains the corresponding implementation.
- Live payment is not verified until the merchant credential is configured securely and a real/test transaction confirms amount matching, callback verification, idempotency, and correct wallet credit.
- Do not delete legacy Zarinpal functions until all app references are removed, Zibal passes end-to-end tests, and the retirement can be verified without disrupting pending transactions.

### UI and product branches
- `work/gapino-visual-polish-2026-12-31` diverges from the active baseline (11 commits ahead and 9 behind in the observed comparison). Do not merge wholesale. Review each changed file and selectively port only compatible improvements.
- Keep the approved v1 scope unchanged unless the owner explicitly revises it.

### Android build
- Supabase is the backend and data authority; it does not replace the Flutter Android build pipeline.
- Keep source control on GitHub but avoid making GitHub Actions quota a release dependency.
- Use an independent build path only after its free-tier limits, repository permissions and artifact retention are verified. Do not purchase a service or enable paid billing automatically.
- Do not share an APK until dependency resolution, analysis/tests, release compilation, installation and physical-device smoke tests pass.

## Session closeout checklist

- [ ] Confirm active branch and HEAD SHA.
- [ ] Confirm backup branch points to the pre-change SHA.
- [ ] Record source diff and files changed.
- [ ] Run relevant low-cost checks and record exact results.
- [ ] Confirm no secrets or user data entered Git.
- [ ] Confirm Supabase schema/function changes match source and migrations.
- [ ] Verify provider configuration and end-to-end behavior where applicable.
- [ ] Update registry and operations ledger.
- [ ] Keep the PR open until review and acceptance criteria pass.
