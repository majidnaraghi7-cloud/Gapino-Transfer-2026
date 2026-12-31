# Gapino Preservation Audit — 2027-01-01

## Purpose
Read-only preservation snapshot for the current production Supabase project and canonical GitHub main. This document records observed state and safe next steps. It does not authorize production changes.

## Canonical source
- Repository: `majidnaraghi7-cloud/Gapino-Transfer-2026`
- Canonical branch: `main`
- Source baseline: `67adc70283dae7f67b742d82be68b5ecdddfb3db`
- Main documentation head at audit: `85287aba60be9856437ac375aa9ce5e0ad1a5d86`
- Pre-transfer main backup branch: `backup/gapino-main-before-latest-transfer-2027-01-01`
- Do not force-push or rewrite canonical history.

## Supabase project state observed
- Project ref: `jibcjtvvzkixdcxzpzkm`
- Project status: `ACTIVE_HEALTHY`
- PostgreSQL: 17.12
- Public base tables: 38; all 38 have RLS enabled.
- Private base tables: 18.
- Database functions across public/private: 131.
- Public policies: 86. Additional policies observed in `cron`, `realtime`, and `storage`: 20 (106 total across the inspected non-system schemas).
- User-defined triggers observed: 44 in `public`, plus platform-managed triggers in `auth`, `realtime`, and `storage`.
- Storage buckets: `avatars`, `chat-attachments`, `post-media`, `story-media`; all observed as private.
- Eight active coin packages observed.
- Supabase development-branch listing returned no branches.
- Migration ledger returned 70 applied entries.

## Backup availability correction and limitation
The current Supabase backup guide states that Free Plan projects should regularly export their data and maintain off-site backups; automatic daily backups are listed for Pro, Team, and Enterprise plans. Free Plan database backups are not available for download. The project dashboard backup inventory and an actual restore were not verified through the connected tools. Therefore, no independent, restorable production backup has yet been confirmed. Do not enable PITR or upgrade the plan without the owner's explicit cost approval. A schema-only dump alone is not a complete backup: it omits table data, custom roles, migration history, and Auth/Storage schema changes; Storage object bytes also require separate preservation.

## Critical source-of-truth discrepancy
The canonical GitHub `supabase/migrations` directory currently contains only one SQL migration file, while the live Supabase migration ledger contains 70 entries. Do not replay, fabricate, squash, or mark historical migrations as applied to production to hide this drift. First obtain a schema-only snapshot from the live database and reconcile it with the migration history. Preserve production data and the migration ledger.

## Edge Functions observed
Active deployed functions:
- `zibal-checkout`
- `zibal-callback`
- `create-checkout-order`
- `owner-bind`
- `media-orphan-cleanup`
- legacy `zarinpal-checkout`
- legacy `zarinpal-callback`

The ASA adapter exists in GitHub at `supabase/functions/send-sms/index.ts`, but `send-sms` was not present in the deployed Edge Function inventory at audit time. Do not claim SMS is live. Required server-side secrets and Auth Send SMS Hook configuration must be verified in the Supabase dashboard without exposing secret values. Provider HTTP status 200 is accepted/queued, not proof of handset delivery.

Zibal functions are deployed, but deployment presence alone is not end-to-end payment verification. Do not retire legacy payment functions until pending transactions are checked and Zibal test/live verification is complete.

## Additional schema and trigger observations
- Metadata-only inventory confirms 44 user-defined triggers attached to `public` tables; the listed wallet ledger/bucket consistency, transaction immutability, price-audit, profile-wallet creation, and direct-conversation membership guards are enabled.
- The wallet ledger trigger maintains purchased and bonus coin buckets separately, spends bonus coins first on supported negative transactions, and rejects insufficient balances. A separate assertion trigger checks non-negative buckets and total-balance consistency. This is source inspection only, not a transaction test.
- The scheduled price-change admin RPCs explicitly require an authenticated Gapino owner. Campaign analytics checks campaign ownership or Gapino owner; campaign management checks campaign ownership; push-token registration/removal requires an authenticated user; ad-event tracking requires authentication and deduplicates events by campaign/user/type/day. These are code-level observations, not penetration tests.

## Security observations
- Supabase security checks report leaked-password protection disabled.
- Eight SECURITY DEFINER functions are executable by authenticated users and trigger a warning. Source inspection found explicit owner, campaign-owner, or authenticated-user checks in their bodies. Do not blindly revoke EXECUTE or alter function security modes; review each function's grants and authorization behavior before any change.
- Performance checks returned no warnings at the time of audit.
- Main branch protection could not be inspected through the connected GitHub integration (403); this is unknown, not evidence that protection is absent.

## Preservation rules
1. No destructive SQL, bulk updates, data resets, or migration replay against production without a reviewed plan and explicit approval.
2. No secrets, service-role keys, webhook secrets, OTPs, or payment credentials in GitHub or chat.
3. Keep the pre-transfer main backup and all source branches until parity and build verification are complete.
4. Treat `main` as the only canonical source for new work. Integrate the divergent visual-polish branch only through a separate candidate branch and reviewed file-level diff; never overwrite main with it.
5. Before any schema change, obtain and verify an independent backup/export appropriate to the current Supabase plan, then test the migration against a non-production environment.
6. After each approved change, verify schema, RLS, relevant function behavior, logs, and application compatibility.

## Next safe work
1. Obtain an owner-controlled logical backup/export that includes required schema, roles, data, migration history, Auth/Storage schema changes, and separately preserved Storage objects; verify restoration in a separate non-production project. Free-plan automatic backup availability must not be assumed.
2. Export a schema-only snapshot and compare all schemas, functions, triggers, policies, grants, and storage rules against source.
3. Reconstruct the complete migration history in version control from verified artifacts only; do not manufacture old migration SQL from names.
4. Audit the eight SECURITY DEFINER functions individually, preserving intended access.
5. Verify ASA secrets/hook configuration without reading or disclosing secret values, then deploy and test only after a reviewed release plan.
6. Verify Zibal end-to-end in a controlled manner before any legacy payment retirement.
7. Review the visual-polish branch against current main; no visual changes were merged as part of this audit.

## Scope and limitations
This was a read-only audit of metadata and selected schema/function definitions. Current Supabase documentation was checked for backup-plan behavior; no dashboard backup list, downloadable backup, or restore test was accessible through the connected tools. It did not inspect or export customer records, did not validate a restore, did not send an SMS, did not initiate a payment, did not deploy functions, and did not build or device-test an APK.


## Visual-polish branch review (2027-01-01 follow-up)
- Compared `work/gapino-visual-polish-2026-12-31` against current `main` at file level. GitHub reports the branch diverged: 11 commits ahead and 15 behind; it is not a safe fast-forward candidate.
- Critical functional regression: in `lib/main.dart`, the visual branch removes the active Gold checkout handler and replaces the Zibal purchase button with `onPressed: null`. This would disable Gold purchases. Keep the canonical `main` implementation.
- Other observed edits are largely presentation-focused: crimson/champagne palette and theme refinements, ad-image preview and ad-list imagery, chat bubble/input styling, story image aspect ratio, and admin ad-image framing.
- `lib/widgets/gapino_visual_background.dart` adds reduced-motion handling. This is a candidate improvement, but it should be transplanted as a narrowly reviewed patch rather than merging the branch.
- No files from the visual branch were merged or copied into `main` during this review.
- Recommendation: create a fresh candidate from the current `main` only after the production backup limitation is addressed; selectively port cosmetic changes, preserve Gold checkout and all backend/service code, then run static analysis/build and focused payment/chat/story/ad checks.


## Wallet and game-coin source review (2027-01-01 follow-up)
- In canonical `lib/main.dart`, `GameScore` stores the game coin balance in device-local `SharedPreferences` under `gapino_coins`, initializes a default balance of 120, awards coins from local game scores, and debits locally when unlocking stages. This is not server-authoritative wallet accounting.
- Canonical `lib/services/gold_service.dart` currently exposes Gold subscription plans and a Zibal checkout for `gold_subscription`; the inspected file does not implement coin-package checkout or server-side purchased/bonus coin balance retrieval.
- `lib/services/game_progress_service.dart` also persists game progress locally. That is acceptable for non-monetary progress if intended, but must not be treated as proof of server-side wallet state.
- This is a source-code finding, not proof that no separate wallet implementation exists elsewhere. A repository-wide source inventory and end-to-end account test are still required before changing anything.
- Do not merge or rely on the local game coin value for paid entitlements. Before release, reconcile the game UI with the server wallet ledger and ensure purchased coins, bonus coins, stage unlocks, and paid actions are authorized and recorded server-side. Preserve current data while doing so; no wallet rows were read or changed during this review.


## Payment, coin fulfillment, chat quota, and ASA follow-up
- Live deployed Edge Functions were read without exposing environment secrets. `zibal-checkout`, `zibal-callback`, and `create-checkout-order` are active. The checkout path validates the authenticated user, delegates order creation to the service-role-only database RPC, reads the server-calculated order amount, and creates/reuses a Zibal track reference. The callback verifies with Zibal, checks exact IRR amount, then calls the idempotent `record_verified_payment` RPC.
- The database fulfillment function handles Gold subscriptions, coin packages, and approved advertisement campaigns. For coin packages it uses the immutable order product snapshot and updates the server wallet, then writes a `gold_transactions` ledger entry. The wallet bucket trigger classifies positive `purchase` entries as purchased coins and rejects inconsistent balances. This is a promising server-side foundation; it is still source inspection, not an end-to-end live payment test.
- Important client integration gap remains: canonical Flutter `GoldService` currently creates only `gold_subscription` checkout. The inspected `ChatService.openDirectChat` calls `get_or_create_direct_conversation` directly. The live RPC checks authentication, discoverability, blocking, and pair locking, but its definition does not charge coins or enforce the owner's specified six-free-new-conversation-requests-per-day quota. No daily private-chat quota/usage table was found in `public` or `private` schemas. Therefore the chat monetization requirement is not proven implemented and must be added in a reviewed candidate after backup/restore readiness.
- The ASA adapter is still only in canonical source; live deployed function inventory does not include `send-sms`. Its source verifies the Supabase Auth Hook Standard Webhooks signature and fails closed without the four ASA/hook secrets. The repository's ASA setup note says ASA must first confirm REST API permission and sender authorization, and the Supabase Send SMS Hook must remain unconfigured until credentials and provider access are ready. No secrets were read, no hook configuration was changed, and no SMS was sent.
- No production changes were made in this follow-up. Payment, wallet, and chat findings are source/metadata review only; no customer records or transaction rows were inspected.


## Continuity and ownership-transfer clarification (2027-01-01)

The owner's clarified objective is to preserve, maintain, and support the latest Gapino source and its live backend. Supabase is not the Android app builder; it is the managed backend currently used by the Flutter app (database, Auth, Storage, and Edge Functions). GitHub remains the canonical source-control and build-automation home.

### Current verified source handoff
- Current canonical main head: `85287aba60be9856437ac375aa9ce5e0ad1a5d86`.
- The recursive Git tree confirms that main contains the Flutter app source, assets, Supabase function source, one checked-in migration file, build/check workflows, and a legacy backend folder. This is a source repository snapshot, not a verified installable release.
- The Android APK workflow is manual (workflow_dispatch) and performs dependency installation, analysis, tests, and release APK packaging. The separate Flutter checks workflow watches the older `work/gapino-six-axis-2026-12-29` branch for push events and PRs targeting main; its trigger should be aligned with the canonical workflow once the owner authorizes a CI-only change.
- The README and backend README contain older roadmap/status statements. PROJECT_BASELINE.md is the newer authority where they conflict; refresh the README only through a reviewed documentation change.

### Supabase continuity options
1. Preferred: keep the existing healthy Supabase project and retain owner access. First export and verify a restorable backup, then reconcile the 70-entry live migration ledger with authentic SQL artifacts. No production reset or replay.
2. If only the Supabase organization/account ownership must change, evaluate the official project-transfer path. It requires the source organization Owner and a qualifying member role in the target organization; project transfer prerequisites must be checked in the dashboard. It is not equivalent to moving GitHub email or repository ownership.
3. If a new Supabase project is required, create a separate destination project and migrate into it only after an owner-controlled backup. Database roles/schema/data, Auth configuration, Storage object bytes, Edge Functions, secrets, Auth hooks, OAuth/redirect settings, and scheduled jobs require separate inventory and migration steps. Restore to a non-production destination first and verify parity before changing the app's Supabase URL/keys.
4. If Supabase cannot be retained, choose and validate a replacement backend before modifying Flutter configuration. A GitHub account transfer alone cannot replace database, Auth, Storage, realtime, or server-side payment logic.

### GitHub account/email fallback
- The canonical repository is currently under majidnaraghi7-cloud; the connected GitHub account inventory also exposes the primary MNaragh account. This gives a possible existing-account route, but it does not prove that the target account has repository ownership or admin permissions.
- Do not create a duplicate repository or switch the app's remote until target-account access, repository transfer/fork strategy, Actions settings, secrets, branch refs, backup branches, issues/PRs, and commit history have been verified.
- A GitHub repository transfer preserves source history but requires rechecking Actions secrets, environments, deploy keys, webhooks, app installations, and permissions. Secrets are not to be copied into source files or chat.
- The repository should remain public, per the owner's explicit instruction. Do not change visibility or transfer ownership without explicit approval.

### Release-continuity sequence
1. Keep current main and its recovery branches untouched.
2. Complete source inventory and establish a reproducible CI build on the canonical branch.
3. Secure and verify backend backup/restore; reconcile schema and migration history from authentic artifacts.
4. Verify ASA OTP and Zibal payment configuration without exposing credentials; verify coin-package client flow and six-free-chat quota before release.
5. Create a reviewed release candidate, run analysis/tests/build, then physical-device and end-to-end checks.
6. Only after the release candidate passes, decide whether to publish from the current GitHub account or transfer the repository to the alternate account.

No repository ownership, Supabase organization, project, app configuration, production data, secrets, or deployment was changed by this clarification.
