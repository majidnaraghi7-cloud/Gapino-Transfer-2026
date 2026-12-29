# Supabase Access Review: Protected Tables and Auth

Date: 2026-12-27
Scope: Read-only inspection of the production schema and grants. No live changes were made.

## Public tables with RLS enabled and no policies

The following tables currently have RLS enabled and zero policies:

- `public.advertisement_campaign_daily_metrics`
- `public.discount_campaigns`
- `public.discount_codes`
- `public.discount_redemptions`

The grant inspection showed no direct table privileges for `anon` or `authenticated` on these four tables. The discount tables grant table privileges to `service_role`; the metrics table does not show ordinary client grants and is written by the privileged advertisement event function.

### Interpretation

RLS enabled with no policies blocks ordinary PostgREST access, but that is not automatically a defect. The current grants suggest these tables may be intentionally backend-only. Do not add broad policies just to make the advisor warning disappear: discount codes and redemption records are sensitive commercial data, and metrics should not be directly writable by clients.

### Follow-up required

1. Trace the checkout and discount validation Edge Functions and confirm they use server-side authorization.
2. Confirm no mobile client reads or writes discount tables directly.
3. Confirm campaign metrics are only updated through the controlled event function or trusted server paths.
4. If client access is genuinely required, design narrow per-operation policies after reviewing table relationships and ownership; do not grant blanket access.

## Private schema tables

The following private-schema tables also have RLS enabled with no policies:

- `private.account_deletion_requests`
- `private.app_owner`
- `private.gold_plan_price_history`
- `private.media_cleanup_claims`
- `private.payment_provider_events`
- `private.payment_receipts`
- `private.payment_refund_audit`
- `private.payment_refund_requests`
- `private.report_review_audit`
- `private.support_request_audit`
- `private.support_request_messages`
- `private.support_requests`

This can be a valid server-only design. Keep the schema out of client-exposed API schemas and access it only through trusted functions with explicit authorization. Verify schema USAGE and table grants before assuming it is inaccessible.

## Auth hardening

Supabase Security Advisor reports leaked-password protection as disabled. Enable it in the Supabase Dashboard under Authentication password/security settings after confirming project-plan availability and the desired password policy. This is a live Auth setting and must be applied deliberately; it is not changed by this repository commit.

## Change control

This document records findings and follow-up tasks only. No database DDL, grants, RLS policies, Auth settings, production data, tests, Flutter analyze, app execution, or APK/AAB builds were changed or run.
