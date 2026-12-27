# Gapino — Messaging Block Enforcement and Privileged RPC Audit

Date: 2026-12-27
Project: active Supabase project (read-only catalog inspection)
Branch: `fix/gapino-update-story-duplicate-2026-12-27`

## Scope and method

Inspected live PostgreSQL function definitions, execute privileges, and RLS policies for direct/group conversations, messages, blocks, reports, moderator/owner helpers, and checkout order creation. This was catalog-only/read-only inspection. No RPC was invoked, no message was sent, and no policy, grant, function, or live row was changed.

## 1. Direct-message block enforcement — positive finding

The public message INSERT policy requires both:
- `sender_id = auth.uid()`
- `private.is_conversation_member(conversation_id)`

The membership predicate checks that the caller is a conversation member and, for direct conversations, rejects membership when either side of the pair has blocked the other via `private.is_blocked_pair`. The direct-conversation creation function also checks the symmetric block predicate before returning or creating a conversation.

The block trigger removes follow relationships in both directions. The message-notification trigger independently excludes recipients where either side has blocked the other and respects mute state.

**Conclusion:** the inspected Supabase direct-message path has server-side bilateral block enforcement for message access/insertion, not merely a Flutter UI check. Existing direct-conversation rows may remain stored, but the membership predicate makes the blocked pair fail the inspected access predicate.

## 2. Group conversation behavior — semantics need product decision

For group conversations, the membership predicate checks active group membership rather than applying the direct-message bilateral block predicate to every pair of group participants. The notification trigger still suppresses notifications for a blocked sender/recipient pair.

This is not automatically a vulnerability: blocking a person in a shared group can reasonably mean suppressing direct contact/notifications rather than removing all shared group content. The product must explicitly define whether a block should also hide that person's messages inside shared groups. If the intended rule is stronger, it requires a carefully scoped group-message visibility policy and must not accidentally break group membership or moderation.

## 3. Moderator and owner authorization

The inspected internal administrative SECURITY DEFINER functions use a restricted `pg_catalog, pg_temp` search_path and check either `private.is_gapino_owner()` or `private.is_gapino_moderator()` before privileged work. The moderator helper derives elevated roles from JWT `app_metadata.role` values (`admin` or `moderator`) and also recognizes the bound owner. It does not rely on user-editable `user_metadata`.

The owner price-change RPC requires the bound owner specifically. Store/catalog/campaign management and the dashboard use moderator authorization. The dashboard returns recent order, gift, wallet-transaction, and user identifiers; access to that response should therefore be treated as privileged financial/operational data, with MFA/AAL2 step-up and audit requirements still outstanding from the owner-readiness audit.

The public wrappers inspected for these administrative functions are SECURITY INVOKER wrappers around the internal functions. The current public-schema SECURITY DEFINER inventory returned only `create_checkout_order` and an `rls_auto_enable` helper; neither was executable by anon or authenticated in the privilege check.

## 4. Checkout order creation — deliberately server-only at present

The live `public.create_checkout_order(...)` function is SECURITY DEFINER with a restricted search_path, explicitly requires `auth.role() = 'service_role'`, and is not executable by anon or authenticated according to the current privilege catalog. It creates pending order snapshots and reserves eligible discounts; it does not itself prove payment settlement.

The separate PHP backend audit found its checkout endpoint is still a placeholder (HTTP 501), and no provider callback/settlement route was observed. Therefore, the current architecture has no verified end-to-end client-to-provider checkout path. Do not grant authenticated execute on this service-role-only function to make the UI work. A trusted server endpoint must authenticate the user, derive purchaser identity from the verified session rather than trusting a client-supplied UUID, call the order function with server credentials, and separately verify provider callbacks before fulfillment.

## 5. Remaining work

1. Decide and document the intended block semantics for shared groups.
2. Complete owner/moderator MFA/AAL2 step-up, recovery, session revocation, and sensitive-action audit controls.
3. Build the trusted checkout/provider callback and idempotent fulfillment lifecycle before enabling payment UI.
4. Keep server-side RLS and RPC predicates authoritative; client-side role flags are presentation hints only.
5. After the verification hold is lifted, test direct messaging across both block directions, existing conversations after a new block, shared-group behavior, moderator denial, owner-only price changes, and checkout denial for client roles.

## Non-actions

No SQL mutation, migration, grant change, RPC invocation, provider configuration, payment, deployment, tests, CI, app execution, Flutter analysis, or APK/AAB build was performed.
