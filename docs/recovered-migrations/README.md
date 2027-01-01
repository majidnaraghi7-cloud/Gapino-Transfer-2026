# Gapino migration source recovery

## Purpose

This directory preserves SQL text recovered read-only from the live Supabase migration ledger for historical migrations whose source files were not present in the checked Git branches.

- Supabase project: `jibcjtvvzkixdcxzpzkm`
- Ledger inspected: `supabase_migrations.schema_migrations`
- Snapshot date: 2027-01-01
- Recovered SQL files: 39 (38 fill source gaps; 1 is a duplicate archival copy of an existing source-backed migration)
- Live migration records: 69

## Important safety boundary

These files are archival recovery copies under `docs/recovered-migrations/`. They are deliberately **not** placed in `supabase/migrations/` and must not be treated as pending migrations. They represent SQL statements already recorded as applied in the live project's migration ledger.

Do not replay them against production, mark them applied again, or move them into the active migration directory without a separate reconciliation review. The original ledger version and original migration name are preserved in each filename, separated by `__`.

## Reconciliation

The checked source trees in `unified-repair/2026-12` and the social/commerce PR branch contain exact-name source files for 31 live migration records. The archive contains 38 migrations with no matching source file in those checked trees, plus one duplicate archival copy. Together, 31 source-backed records and 38 recovered gaps account for all 69 live migration names.

This is a filename/source-presence reconciliation, not a claim that every historical migration has passed a fresh SQL replay test. Some older migrations were applied through a workflow that stored a version different from the timestamp embedded in the original migration name; the ledger version is therefore retained separately.

## Next verification

1. Compare every recovered file byte-for-byte with its corresponding ledger `statements[1]` value.
2. Map the 30 source-backed migrations to their exact branch/path/commit.
3. Review historical SQL for secrets, environment-specific values, and unsafe replay assumptions before considering any migration packaging.
4. Keep production unchanged until the user explicitly authorizes a specific operation.
