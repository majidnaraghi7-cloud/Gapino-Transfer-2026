# Gapino migration source recovery

## Purpose

This directory preserves SQL text recovered read-only from the live Supabase migration ledger for historical migrations whose source files were not present in the checked Git branches.

- Supabase project: `jibcjtvvzkixdcxzpzkm`
- Ledger inspected: `supabase_migrations.schema_migrations`
- Snapshot date: 2027-01-01
- Recovered SQL files: 41 (40 distinct live migration versions are represented; 1 is a duplicate archival copy of an existing source-backed migration)
- Live migration records: 69

## Important safety boundary

These files are archival recovery copies under `docs/recovered-migrations/`. They are deliberately **not** placed in `supabase/migrations/` and must not be treated as pending migrations. They represent SQL statements already recorded as applied in the live project's migration ledger.

Do not replay them against production, mark them applied again, or move them into the active migration directory without a separate reconciliation review. The original ledger version and original migration name are preserved in each filename, separated by `__`.

## Reconciliation

The source map contains 31 live migration records with a verified branch, path, and last-touch commit SHA. The archive contains exact ledger copies for the 38 remaining records that had no matching source file, plus two exact ledger copies used to replace divergent source candidates, and one duplicate archival copy of an already source-backed migration. Together, the 31 mapped records and 38 recovered gaps account for all 69 live migration names.

This is a source-presence and ledger-content reconciliation, not a claim that every historical migration has passed a fresh SQL replay test. Some older migrations were applied through a workflow that stored a version different from the timestamp embedded in the original migration name; the ledger version is therefore retained separately.

## Verification completed on 2027-01-01

- Live ledger count was re-read from `supabase_migrations.schema_migrations`: **69 records**.
- All **41/41 archived files** were compared with the matching live `statements[1]` value and matched byte-for-byte. They represent 40 distinct live migration versions; `20261227210441` is the one duplicate archival copy.
- The 31 rows in `source-map.md` were compared with their corresponding live statements:
  - 10 now point to byte-identical SQL, including exact ledger copies archived for versions `20261227122430` and `20261227123600`.
  - 20 are SQL-normalized equivalent; their differences are comments, whitespace, case, or equivalent dollar-quote formatting.
  - 1 differs only by an explicit `NULL::text` default cast versus an uncast `NULL`; this is semantically equivalent for the declared text parameter.
- The earlier candidate file mapped to `20261227122430` explicitly said it had not been applied and contained extra statements; the source map now points to the exact one-statement live ledger copy instead.
- The earlier candidate file mapped to `20261227123600` differed from the applied payment-receipt/refund function; the exact live statement is now preserved in the archive and used by the source map.
- No historical SQL was replayed and no production schema or data was changed.

## Remaining verification

1. Review historical SQL for secrets, environment-specific values, and unsafe replay assumptions before considering any migration packaging.
2. Export a schema-only snapshot using a supported workflow and compare it with the canonical branch; preserve the live migration ledger and never replay recovered history.
3. Keep production unchanged until the user explicitly authorizes a specific operation.
