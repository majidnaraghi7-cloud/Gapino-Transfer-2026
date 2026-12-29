-- Security hardening for the private Gold price audit history.
--
-- Verified against the current Supabase project before authoring:
--   * table owner is postgres
--   * anon/authenticated have no direct table grants
--   * the only discovered application routine referencing this table is
--     private.admin_set_gold_plan_price(), SECURITY DEFINER and owned by postgres
--   * that routine checks auth.uid() and private.is_gapino_owner()
--
-- Therefore the table remains inaccessible through direct client SQL while
-- the owner-only SECURITY DEFINER routine retains its controlled access.
-- This migration is committed to the release branch only; it has NOT been
-- applied to the live Supabase project.

begin;

alter table private.gold_plan_price_history
  enable row level security;

comment on table private.gold_plan_price_history is
  'Private owner-only Gold plan price audit history. Direct client access is intentionally denied; changes are performed through the owner-guarded SECURITY DEFINER routine.';

commit;
