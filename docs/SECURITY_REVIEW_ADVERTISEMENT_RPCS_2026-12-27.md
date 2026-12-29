# Advertisement RPC Security Review

Date: 2026-12-27
Project: Gapino Supabase production project
Scope: Read-only review. No database grants, function definitions, Auth settings, or production data were changed.

## Findings

Supabase Security Advisor reports three public SECURITY DEFINER functions executable by the authenticated role:

- `public.get_advertisement_campaign_analytics(uuid)`
- `public.manage_advertisement_campaign(uuid, text)`
- `public.track_advertisement_event(uuid, text)`

The database definitions were inspected. All three currently set an empty search_path (`SET search_path TO ''`) and qualify application relations with schema names.

### Per-function controls observed

1. `get_advertisement_campaign_analytics`
   - Rejects unauthenticated callers.
   - Checks that the campaign owner matches `auth.uid()`, or that `private.is_gapino_owner()` is true.
   - Reads metrics only after that check.

2. `manage_advertisement_campaign`
   - Rejects unauthenticated callers.
   - Selects the campaign using both campaign ID and `owner_id = auth.uid()`, with a row lock.
   - Supports only pause, resume, and stop transitions matching the current status.
   - Note: the owner exception used by analytics is not present here; confirm that this is intentional for the founder/admin workflow before changing it.

3. `track_advertisement_event`
   - Rejects unauthenticated callers and invalid event types.
   - Accepts only active campaigns with approved underlying advertisements and valid time windows.
   - Uses a private deduplication table with campaign, user, event type, and UTC date to suppress duplicate events.
   - Updates daily metrics only after a new deduplication row is inserted.

## Interpretation

The advisor warning is a privilege-review warning, not proof that these functions are exploitable. The observed function bodies contain meaningful authentication, ownership, status, and deduplication checks. The current ACL reported by PostgreSQL lists execution for `postgres` and `authenticated`; no explicit `anon` grant was observed.

Because these RPCs appear intended for authenticated app use, do not blindly revoke authenticated execution or convert them to SECURITY INVOKER: doing so may break legitimate campaign analytics, controls, or event tracking.

## Safe remediation plan

1. Trace every client and server call site for the three RPCs.
2. Confirm whether each RPC must be callable by all authenticated users or only a narrower role.
3. Review the exact implementation and privileges of `private.is_gapino_owner()`.
4. Review table grants and RLS on campaign, advertisement, metrics, and deduplication tables.
5. If any function is not needed by the client, revoke its execute grant from `authenticated`; otherwise retain only the narrow required grant and keep explicit authorization checks.
6. Consider moving privileged-only functions to a non-exposed schema and invoking them through a trusted server path where appropriate.
7. Re-run the Supabase Security Advisor after an approved migration.

## Separate Auth warning

Supabase reports `auth_leaked_password_protection` as disabled. Enable the leaked-password check in Authentication password/security settings after confirming plan availability and user-facing password policy. This is a dashboard Auth configuration change and is not included in this repository-only review.

## Change control

No production database change, Auth setting change, test, Flutter analyze, app execution, or APK/AAB build was performed as part of this review.
