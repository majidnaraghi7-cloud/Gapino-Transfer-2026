# Gapino — Live RLS Policy-by-Policy Static Audit

**Date:** 2026-12-26  
**Project:** `jibcjtvvzkixdcxzpzkm`  
**Scope:** Read-only snapshot of `pg_policies` in the live `public` schema. The query returned 69 policies. No policies, grants, functions, tables, data, or migrations were changed. No tests or application execution were run.

## Executive assessment

The 69 returned policies consistently target `authenticated`. Many use `(select auth.uid())` with ownership, participant, membership, visibility, or manager predicates. This is a useful baseline, but it does not establish end-to-end authorization: helper-function bodies, table grants, Storage policies, and backend service paths must be reviewed together.

The most important policy-level follow-ups are:

1. **Block enforcement is not consistently represented in content and messaging policies.** The profile SELECT and follow INSERT policies explicitly consider bilateral blocks. The visible policies for posts, stories, likes, conversation creation/membership, and message delivery do not consistently repeat that check. A trusted helper may enforce it elsewhere, but that must be verified before concluding it is enforced.
2. **Post-like visibility is broader than the parent post visibility.** `post_likes_select_visible_post` checks only whether the referenced post exists. It does not repeat the post's visibility, profile visibility, follower relationship, or block predicates. Authenticated users may therefore be able to read like rows for posts they cannot read, depending on table grants and actual query paths.
3. **Post-like insertion similarly checks only that a post exists.** It does not visibly require that the caller can read the post or that neither party has blocked the other.
4. **Direct-conversation membership creation needs a targeted abuse review.** The direct-conversation branch allows the creator to insert another participant; the visible expression does not check bilateral blocks. Confirm that a trigger/helper or backend gate does not provide the missing restriction.
5. **Report intake does not visibly constrain initial status or target shape.** The INSERT policy binds `reporter_id` to `auth.uid()`, but does not constrain status, moderation fields, or exactly one target. Table constraints and privileged functions may add controls; inspect them separately.
6. **Some UPDATE policies intentionally permit broad row edits within ownership/membership.** For example, notification self-update and follow-recipient update bind the row to the same user but do not visibly limit changed columns. Column grants, triggers, or API contracts may constrain fields; verify these controls.

These are static policy-expression findings and review hypotheses, not proof of a remotely exploitable vulnerability. Effective access also depends on SQL grants, function behavior, triggers, API usage, and whether the custom PHP API or Supabase Data API is the actual client path.

## Table-by-table review

| Table | Policies observed | Static assessment / follow-up |
|---|---|---|
| `blocks` | select participant; insert self; delete self | Owner-bound insert/delete and participant-only read. No update policy. Verify uniqueness, self-block prevention, and whether all social/messaging paths consult bilateral blocks. |
| `channel_members` | select; insert manager-or-self-public; delete manager-or-self; update manager | Manager checks are centralized in helpers. Public self-join is constrained to subscriber/active. Verify helper bodies, role/status transition restrictions, and whether blocked users can join/interact. |
| `channel_posts` | select; insert manager; update author-or-manager; delete author-or-manager | Insert requires both author identity and channel-manager capability. Select allows public channels or membership. Block relationships are not visibly considered. Verify visibility of posts in channels whose membership changes. |
| `channels` | select visible; insert owner; update owner; delete owner | Owner identity is protected on update. Public visibility and membership grant reads. Block policy is not visibly included. Check owner role transitions and soft deletion/lifecycle. |
| `conversation_members` | select member; insert authorized; update self-read; delete self-or-creator | Membership-based access is present. Direct-conversation creator can add another user; visible predicate lacks bilateral block check. Self-update only preserves user_id, so confirm which other columns are mutable and whether role/status changes are constrained. |
| `conversations` | select member; insert creator; delete creator | Creation binds creator and validates direct/group shape. Group conversation creation depends on group membership. No visible bilateral block check on direct conversations. Confirm a user cannot create unwanted direct conversations with a blocker/blocked user. |
| `follows` | select participant; insert self; update recipient; delete participant | Insert includes bilateral block exclusion and expected initial status based on profile visibility. UPDATE preserves followed_id but does not visibly restrict status transitions/columns; review accepted/pending state machine and who can approve. |
| `gold_subscriptions` | select self | Read-only self policy. No client INSERT/UPDATE/DELETE policy is visible, which is appropriate if server-authoritative subscription writes are intended. Verify grants and trusted billing/webhook path. |
| `gold_transactions` | select self | Read-only self policy. Keep balance/ledger writes server-only and idempotent; verify grants and privileged function paths. |
| `group_members` | select group; insert manager-or-self-public; update manager; delete manager-or-self | Public self-join is constrained to member/active. Verify manager helper and role/status changes. Bilateral block checks are not visible in membership predicates. |
| `groups` | select visible; insert owner; update manager; delete owner | Owner/manager checks are present. Public group visibility is broad by design. Review blocked-user interaction and owner transfer/deletion semantics. |
| `messages` | select member; insert member; update sender | Read/insert require conversation membership and sender identity. Bilateral block checks are not visible in these expressions. Update preserves sender and membership but may permit editing other message columns; define allowed mutable fields and deletion/edit window. |
| `notifications` | select self; update self-read | Self-scoped read/update. Update policy preserves user_id but does not visibly constrain update to read-state columns. Prefer column-level grants or a narrow RPC for marking read. |
| `page_members` | select member-or-owner; insert manager; update manager; delete manager-or-self | Manager-gated writes, but self-delete is allowed. Verify membership lifecycle, role/status constraints, and whether members need visibility into other members. |
| `pages` | select visible; insert owner; update owner; delete owner | Owner identity is preserved. Public pages are readable to authenticated users. Block predicates are not visibly included. |
| `post_likes` | select visible-post; insert self; delete self | SELECT and INSERT check only parent-post existence, not the parent's effective visibility or bilateral blocks. This is a high-priority policy review item. |
| `posts` | select visible; insert author-or-page-member; update author; delete author-or-page-manager | SELECT handles public/follower/page-member visibility. INSERT validates author and page membership; UPDATE preserves author. Bilateral block exclusion is not visible in these expressions. Check whether page-member posts and follower posts respect blocks consistently. |
| `profiles` | select visible; insert self; update self | SELECT handles public/follower visibility and bilateral blocks. UPDATE preserves id but does not visibly restrict which profile columns can be changed; protect trust, moderation, phone, and other private/system fields with column grants or server-controlled updates. |
| `reports` | insert own; select own | Reporter identity is bound. No client update/delete policy. INSERT does not visibly constrain target exclusivity, status, severity, or moderation-only fields. Ensure defaults/check constraints and server-only moderation workflow. |
| `reward_claims` | select self | Read-only self policy. Claim writes should remain server-authoritative and idempotent. Verify execute grants on claim functions and transaction locking. |
| `reward_definitions` | select active | Authenticated users can read active definitions only. Verify client roles cannot mutate reward definitions and that reward values are not trusted from the client. |
| `store_items` | select active | Authenticated users can read active items only. Verify pricing/availability changes and purchases are server-authoritative. |
| `stories` | select visible; insert self; delete self | Insert constrains author and expiry to future and at most seven days. SELECT checks expiry and visibility/follow status, but bilateral blocks are not visibly checked. No update policy. Review story-media Storage parity and deletion/expiry cleanup. |
| `user_items` | select self | Read-only self policy. Verify purchase writes and item ownership are only changed through trusted, idempotent server-side functions. |
| `wallet_accounts` | select self | Read-only self policy. Verify client roles cannot directly insert/update/delete wallet balances; all mutations must use trusted functions with concurrency protection. |

## Cross-cutting observations

### Positive patterns

- All policies in this returned inventory target `authenticated`; no `anon` policy appeared in this `public` policy result.
- Many owner-scoped policies use `(select auth.uid())`.
- Most owner-changing UPDATE paths preserve the original owner/author/user identifier in `WITH CHECK`.
- Messaging SELECT and INSERT predicates require conversation membership.
- Wallet, transaction, subscription, reward-claim, and user-item policies are read-only for the client in this inventory.
- Follow INSERT explicitly rejects either direction of a block relationship.
- Profile SELECT explicitly rejects either direction of a block relationship for non-self reads.

### Items not answered by this query

- Whether the PHP API bypasses Supabase RLS through a server credential or its own PostgreSQL role.
- Exact table grants and column-level grants for every client/server role.
- Whether SECURITY DEFINER helper bodies perform block, membership, and status checks correctly.
- Trigger-enforced invariants, FK/check/unique constraints, and mutable-column protections.
- Storage bucket policies and object-path ownership/visibility.
- Whether the app currently calls Supabase directly or only through PHP.
- Whether policies are tested with real owner/non-owner/member/blocked-user identities.

## Recommended remediation order (design only)

1. **P0 — Confirm effective access path and grants:** map Flutter → PHP/Supabase and enumerate table/column grants for `anon`, `authenticated`, service/server roles. RLS is not a substitute for least-privilege grants.
2. **P0 — Block semantics:** define one consistent bilateral-block rule for profile discovery, follows, posts, stories, likes, direct conversations, group/channel membership, and message send/read. Decide whether historical content remains visible after a block.
3. **P0 — Parent visibility parity for likes:** make like read/write access depend on the caller's effective ability to access the parent post, not merely row existence.
4. **P1 — Direct-message abuse controls:** ensure direct conversation creation and participant insertion cannot bypass bilateral blocks, privacy settings, request/accept rules, or rate limits.
5. **P1 — Column/state integrity:** restrict client updates to intended fields for notifications, follows, memberships, profiles, and messages; protect status, role, moderation, trust and billing fields.
6. **P1 — Reports:** constrain target shape and initial status at the database boundary; reserve moderation state changes and audit history for authorized server-side actors.
7. **P2 — Helper and trigger review:** inspect every referenced `private.*` helper and trigger body against these policies, especially SECURITY DEFINER functions and search_path/EXECUTE grants.
8. **P2 — Verification after authorization:** build positive/negative RLS tests for owners, unrelated users, followers, non-followers, blocked pairs, group/channel members, removed members, moderators, and unauthenticated roles.

## Hold and change log

The user's standing hold remains active. Do not run tests, app execution, Flutter analysis, PHP/Composer, migrations, schema/policy/grant/function changes, or APK builds until explicit approval. This document is a static audit only. No live database or repository runtime code was modified.
