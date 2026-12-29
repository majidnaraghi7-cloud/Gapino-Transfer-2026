# PR10 — Group Chat, Offline Queue, Media Cleanup and Auth Readiness Handoff

**Date:** 2026-12-27  
**Branch:** `unified-repair/2026-12`  
**Evidence type:** GitHub source read-back plus previously recorded read-only live Supabase findings. No tests, analysis, app execution, CI, build, or production mutation.

## 1. Group conversation feature — branch implementation status

Source inspection of `lib/services/supabase_messaging_service.dart`, `lib/main.dart`, and repository code search found:
- The messaging service exposes conversation listing, direct conversation creation, message loading/streaming, text/image sending, and the group methods `createGroup`, `listVisibleGroups`, `joinPublicGroup`, and `createOrGetGroupConversation`.
- `MessagesPage` now exposes a Groups action, lists groups visible under RLS, creates private groups, and opens group conversations through the verified RPC contract. Selecting a public group delegates joining to the server-side group RPC path.
- Source read-back confirms this UI is present in `lib/main.dart`; this is not compile, runtime, authorization, or end-to-end test evidence.

**Read-only live contract inspection completed (2026-12-27):**
- Public wrapper and private implementation both expose `get_or_create_group_conversation(p_group_id uuid) returns uuid`; private implementation is SECURITY DEFINER with an empty search_path.
- Public groups use a server-side upsert of the caller's active `group_members` row; private groups require an existing active membership. The RPC creates/reuses the group's conversation and adds the caller to `conversation_members`; the conversation bootstrap trigger separately adds the creator as owner.
- `private.is_conversation_member` requires both conversation membership and active group membership for group conversations. RLS limits group/conversation visibility and membership operations.
- Branch-only client change: `SupabaseMessagingService.createOrGetGroupConversation(groupId, expectedCreatorId: ...)` now calls the exact RPC, checks account continuity, and confirms the returned conversation belongs to the requested group. It does not write membership rows directly.
- Read-back verified after commit `8d6c7895536ab8032161d1dfda7907bfc4d8fc99`.

**Still incomplete:** invitation links, member administration, leave/removal, moderation controls, and full account-switch/RLS verification are not implemented or verified. The current UI supports private group creation and entry into visible groups; public-group joining is performed through the server RPC path. Do not treat source presence as release verification.

## 2. Durable offline messaging — confirmed dependency gap

Current `pubspec.yaml` contains `shared_preferences`, Supabase Flutter, HTTP and image picker; it does not contain an encrypted local database or secure-storage package. The messaging service:
- generates image message IDs inside `sendImageMessage`, so the caller cannot reliably reuse an ID after an ambiguous upload/insert response;
- uploads image bytes separately from message insertion;
- supports a text retry ID, but current UI retention is in page memory, not durable across process death;
- has no durable outbox/replay worker evidenced in the inspected source.

**Implementation gate:** choose and pin a supported encrypted persistence mechanism only after confirming Android platform files and SDK compatibility. Store an account-scoped operation record (conversation, stable client ID, payload digest, state, retry metadata, media reference) without logging message content or credentials. Encrypt sensitive payloads, isolate by Auth UID, clear or quarantine records on account switch/sign-out, and implement bounded exponential backoff with jitter. Reconcile server uniqueness and conflict semantics first. For images, persist upload intent and stable object/message IDs so retries do not create duplicate objects or messages. Never claim offline delivery until end-to-end replay and account-isolation tests pass.

## 3. Media cleanup — branch source is not production capability

The repository contains `supabase/functions/media-orphan-cleanup/index.ts`, but the read-only live Edge Function inventory contains only `owner-bind`; cleanup is not deployed. The cleanup source defaults to dry-run, requires a configured secret, and relies on `claim_media_cleanup_path` before deletion. The claim RPC is not established as deployed in the current live migration history. Four bucket reference lists are hard-coded in the source and must be reconciled against the complete schema before activation.

**Gate:** recover authoritative migrations; verify every reference column, object-key format, concurrent reference creation/deletion locking, tombstone behavior, service-key handling, audit logging, rate/cost bounds, and retention policy. Deploy only after explicit production authorization. Keep all deletion flags disabled; no cron/schedule is configured or claimed.

## 4. Authentication lifecycle — source scope

The inspected Auth service supports phone/email OTP request, verification, profile provisioning and sign-out. The repository dependency manifest has no secure-storage adapter dependency, and the project snapshot has no confirmed Android platform directory or lockfile. No password reset, contact-change, account deletion, session-device management, or complete recovery workflow was evidenced in the inspected service.

**Gate:** recover platform files and lockfile; confirm exact Supabase SDK session-storage contract; design an interruption-safe migration from legacy persistence; implement session revocation, recovery and account deletion with server-side authorization and user confirmation. Verify OTP provider delivery, templates, throttling and abuse limits in a controlled environment before public claims.

## 5. Release work sequence (linear path; parallel tracks)

1. Freeze scope and establish the canonical release branch/PR ancestry; preserve PR10 as Draft until dependency reconciliation.
2. Recover all 26 authoritative live migration sources and reconcile them with current schema, grants, policies, functions and triggers.
3. In parallel, finish group invitation/member lifecycle contracts, auth lifecycle, media references, moderation, wallet and Android platform inputs.
4. Implement schema-dependent server contracts only from reconciled authoritative definitions: direct/group chat privacy and block guards, report actor derivation, wallet replay/fulfillment, media cleanup claims.
5. Complete the remaining client workflows: group invitation/member lifecycle, durable outbox, image retry, block/report UX, auth recovery and entitlement confirmation.
6. Add automated unit/integration/security tests and controlled Supabase test-environment fixtures; test account isolation, RLS, replay, concurrency, block behavior, media reference races, migration rollback and recovery.
7. Restore reproducible Android project inputs, pin Flutter/Gradle/JDK/dependencies, configure owner-controlled signing outside source, and produce release artifacts only after explicit build authorization.
8. Complete privacy disclosures, terms, moderation contact/appeals, data deletion/export, telemetry redaction, backup/restore drill, incident response and rollback plan.
9. Obtain explicit approval for production migrations, deployment, CI/build, PR merge and staged store submission; execute each with evidence and rollback checkpoints.
10. Verify staged rollout, crash/error telemetry, auth delivery, messaging, moderation, payments (if enabled), and rollback before widening distribution.

## 6. Current hard blockers and truthful status

- Full authoritative 26-migration source history is missing from the repository.
- Group UI is present in source (list, private creation, conversation opening); invitations, member lifecycle, moderation and runtime verification remain open.
- Durable encrypted offline outbox is not implemented.
- Image send does not expose a caller-retained idempotency key.
- Media cleanup function is not deployed and its claim RPC/schedule are not verified.
- Auth recovery/session lifecycle and secure session migration remain incomplete.
- Android platform tree and dependency lock are absent from the inspected repository snapshot.
- Tests, analysis, runtime, CI, APK/AAB build, deployment, merge and public release have not been performed under the current permission boundary.

**Release decision: BLOCKED.** This handoff is a source-backed planning artifact, not a completion certificate.


### Additional live group, block and report contract (read-only, 2026-12-27)
- Group creation schema: `groups(id, owner_id, name, description, avatar_path, visibility, created_at, updated_at)`; name length is 2–80, description maximum 1000, visibility is `public|private`. The owner trigger inserts an active owner row in `group_members`.
- Group insert RLS requires `owner_id = auth.uid()`. Group selection permits owner, public visibility, or active group membership. Group-member insertion permits a manager, or a self-join to a public group as active `member`; managers can update membership. Owner/admin role assignment is protected by a trigger. Ownership transfer is explicitly disabled by a trigger.
- No public group create/invite/manage RPC appeared in the inspected function inventory; do not invent one. A future UI must use the exact RLS-protected insert/update/delete semantics and must not offer owner transfer.
- Blocks are actor-scoped: only the blocker can insert/delete their own block; participants can read the pair. Reports allow authenticated users to insert only as themselves; reporters and trusted moderators can read according to policy, and only moderators can update. No Flutter report or block UI callsite was established in the reviewed path.
- These contracts are read-only observations; no live row was inserted, updated, or deleted.

### Branch-only group service expansion — 2026-12-27
- Added `createGroup`, `listVisibleGroups`, and `joinPublicGroup` to `SupabaseMessagingService` on the unified repair branch.
- Group creation supplies the authenticated `owner_id` and relies on the database owner trigger for initial owner membership; no client-side owner membership write is performed.
- Group listing relies on the live `groups` SELECT RLS policy. Public joining inserts only the caller as an active regular `member`; private invitations, manager promotion, owner transfer, leave/removal and moderation controls are intentionally not implemented because no complete supported contract was established.
- The updated service was fetched back from GitHub and the four expected group methods were found. This is source read-back only, not Dart analysis, runtime or RLS verification. MessagesPage group UI is now wired but remains untested.

### Group UI connection — 2026-12-27
- `MessagesPage` now exposes a Groups action beside new direct conversation. It lists groups visible under the live groups SELECT policy, opens a group conversation through `get_or_create_group_conversation`, and creates private groups through the RLS-protected `groups` insert followed by the same RPC.
- The UI does not create invitation links, promote roles, remove members, or expose private groups to non-members. Public group joining is delegated to the RPC's server-side public-group membership path.
- GitHub source write and static read-back completed; compile/test verification is still pending. No test, analyze, runtime or CI was run.
