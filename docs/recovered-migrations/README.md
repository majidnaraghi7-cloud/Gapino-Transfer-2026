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

## Verification completed on 2027-01-01

- Live ledger count was re-read from `supabase_migrations.schema_migrations`: **69 records**.
- All **39/39 archived recovery files** were compared with the matching live `statements[1]` value and matched byte-for-byte.
- The 39 archived files comprise 38 previously missing source copies plus one archival duplicate, as described above.
- The 31 source-backed files listed in `source-map.md` were also compared with their corresponding live ledger statements:
  - 8 matched byte-for-byte.
  - 17 differed only in comments/whitespace after SQL normalization.
  - 6 had substantive normalized SQL differences and require manual reconciliation.
- One of the six substantive cases is the mapping for ledger version `20261227122430`: its mapped source filename contains timestamp `202612270001`, and the live recorded statement is only the RLS-enable statement. Treat this mapping as unresolved until its exact origin is verified.
- No historical SQL was replayed and no production schema or data was changed.

## Remaining verification

1. Resolve the six substantive source/ledger differences and confirm exact source provenance/commit for the 31 source-backed records.
2. Review historical SQL for secrets, environment-specific values, and unsafe replay assumptions before considering any migration packaging.
3. Keep production unchanged until the user explicitly authorizes a specific operation.
