# Gapino — Profile Privacy, Discoverability and Personal Data Lifecycle Contract

Date: 2026-12-26
Branch: design/no-ci-completion
Status: design-only. No code, database object, privacy setting, endpoint or external service is changed by this contract.

## 1. Purpose and product boundaries

Define consistent privacy rules for account identity, public profile fields, phone-number discovery, contact permissions, profile audiences, data export/deletion and device-local data.

Preserve the approved current placement of Messaging, YOU & ME and related destinations. This contract does not move, remove or rename any navigation item.

Privacy must be enforced by the server for every supported access path. A client toggle, hidden widget, local cache filter or UI-only preference is not an access-control mechanism.

## 2. Current repository evidence

The existing static review records:
- profile display name and bio are saved locally in SharedPreferences; the inspected API has no profile read/update route;
- database profile columns exist (`display_name`, `avatar_url`, `bio`), but the inspected `/v1/me` response is not a public-profile contract;
- exact phone lookup is rate-limited but has no explicit discoverability-consent check;
- `auth()`, `/v1/me` and OTP verification include phone and internal `is_admin` / `is_blocked` fields in account/session payloads;
- no explicit profile/avatar/bio visibility model or account export/deletion lifecycle was found in the inspected API;
- the client caches account identity and message data locally, so account switching and deletion require deliberate cache isolation/cleanup.

These observations describe inspected repository files only, not any deployed environment.

## 3. Data classification

Treat fields according to purpose and audience:

### Public profile candidates
- display name;
- avatar;
- short bio;
- optional public profile handle;
- explicitly published social content.

These fields are still subject to the profile's audience setting and applicable blocks/restrictions.

### Private account and security data
- phone number and OTP destination;
- authentication/session tokens and session identifiers;
- recovery and account-linking data;
- device identifiers and push tokens;
- security events, risk signals and support case details.

Never include these in general profile DTOs, public discovery responses, logs, analytics events or lock-screen notifications.

### Restricted operational data
- moderation reports, appeals, evidence and reviewer notes;
- account restriction details not intended for public display;
- staff identity/role and audit events.

Access only through server-authorized, least-privilege workflows. Do not expose these fields through ordinary profile or account APIs.

## 4. Recommended default privacy settings

Defaults should be conservative and explained at the point of choice:

| Setting | Recommended initial default | Enforcement |
|---|---|---|
| Find me by phone number | Off | Server lookup predicate |
| Profile visibility | Registered users, limited fields | Server audience check |
| Bio visibility | Same audience as profile, user may narrow | Server response filtering |
| Avatar visibility | Same audience as profile, user may narrow | Server media authorization |
| Online/last-seen status | Nobody / hidden until user opts in | Presence service |
| Follow approval | Private account: manual approval | Server relationship state |
| Story audience | Followers/connections chosen per story; no public default | Server content authorization |
| Contact upload/sync | Off until explicit OS and in-app consent | Device permission plus server consent record |
| Phone display on profile | Never | DTO omission |
| Read receipts | User-controlled, with clearly described reciprocal behavior | Server messaging policy |

These are proposed product defaults, not current behavior. Product owner approval is required before implementation, particularly for the registered-user profile audience and presence/read-receipt semantics.

## 5. Phone-number discoverability and contact matching

### 5.1 Consent model

Phone-number lookup must not reveal account existence merely because a number is valid or an account exists.

Recommended behavior:
- lookup by phone is disabled for accounts unless the account owner opts in;
- setting text explains what other users can discover and what fields are returned;
- opt-out takes effect immediately for new lookups and discovery results;
- lookup responses use a privacy-preserving generic result when no match is discoverable;
- rate limits remain in place as abuse protection, not as a substitute for consent;
- a block relationship overrides discoverability in both directions.

Do not return phone number, internal account flags, email, session state or private metadata in lookup results.

### 5.2 Contact upload

Do not upload an address book by default. If contact matching is later offered:
- require a separate, clear opt-in after explaining purpose and data handling;
- request the minimum OS permission and allow denial without blocking core app use;
- prefer privacy-preserving matching designs; never store raw address-book contents as a general contact database;
- document hashing limitations: unsalted or predictable hashes of phone numbers are not anonymization;
- provide a clear disconnect/delete control and propagate revocation to derived matching data;
- never use contact data for advertising or unrelated profiling.

### 5.3 Search and alternative discovery

Offer user-controlled alternatives such as a public handle, QR/invite link or explicit share link, each with revocation and abuse controls. Do not make a private account discoverable through an alternate path after phone lookup is disabled.

## 6. Profile API and DTO contract

Proposed routes (not implemented):
- `GET /v1/me/profile` — current user's complete editable profile view;
- `PATCH /v1/me/profile` — update only allowed profile fields;
- `GET /v1/profiles/{public_handle}` — audience-filtered profile;
- `GET /v1/me/privacy` — current user's privacy preferences;
- `PATCH /v1/me/privacy` — update permitted preferences;
- `GET /v1/users/lookup` — existing phone lookup route, redesigned to apply discoverability consent and block rules.

Separate public profile DTO from private account/security DTO. Never return `is_admin`, `is_blocked`, phone, tokens, recovery state or staff capabilities in a public profile response. A client-visible capability response, if needed, is advisory display data only; every privileged action is re-authorized server-side.

Profile updates must:
- derive account identity from the authenticated session;
- allowlist writable fields; reject unknown/security-owned fields;
- normalize whitespace and reject control characters and invalid Unicode edge cases;
- enforce one canonical set of field limits on server and client;
- use explicit null/clear semantics;
- update server timestamps and return the canonical saved representation;
- handle concurrent edits through version/updated-at preconditions or documented last-write semantics;
- distinguish local draft, pending sync, server-confirmed and failed states in the UI.

### 6.1 Proposed initial field limits

These values are design proposals to reconcile current client/database mismatches and require product approval:
- display name: 1–30 user-perceived characters;
- bio: 0–160 user-perceived characters;
- public handle: 3–24 characters, normalized and unique, with reserved-word rules;
- avatar: approved image formats and bounded dimensions/bytes, with server-side content validation.

Do not assume a byte count equals a user-perceived character count. The server must validate normalized Unicode consistently.

## 7. Audience and authorization matrix

Apply one shared authorization policy across profile, content and social services:

| Viewer relationship | Profile fields | Private content | Contact actions |
|---|---|---|---|
| Owner | Full own data | Own data | Manage settings |
| Blocked / blocker pair | Minimal privacy-safe unavailable result | Denied where policy requires | Denied |
| Approved follower of private account | Fields allowed by owner settings | Only content shared with approved followers | Allowed within follow rules |
| Unapproved follower request | Limited public fields only | Denied | Request/withdraw only |
| Ordinary registered user | Limited profile fields | Denied unless audience allows | Follow/message only if settings permit |
| Anonymous visitor | No account data by default | Denied | Sign-in required |
| Moderator/support staff | No routine profile access | Case-scoped access only when authorized | No impersonation |

The matrix is a target policy; exact public fields and the treatment of existing direct conversations require product approval. Platform suspension and user blocks take precedence over all ordinary audience permissions.

Every content endpoint must re-check authorization at request time. Cached data or an old signed URL must not bypass a revoked audience grant or account restriction.

## 8. Presence, receipts and privacy-safe notifications

- Online/last-seen status is a separate preference from profile visibility.
- Presence should be coarse-grained and rate-limited; do not expose precise activity timelines.
- Read receipts are a separate messaging preference with clear reciprocal behavior and no misleading local-only switch.
- Push/lock-screen content should default to privacy-safe text that does not reveal message bodies, phone numbers, report status or sensitive profile details.
- Respect OS notification permission independently from in-app category preferences.
- Do not infer consent from a default boolean or an OS permission alone.

## 9. Local cache, offline queue and account switching

- Partition every cache and pending outbox item by immutable account ID.
- Never display one account's cached profile, messages, contact matches or private content after another account signs in.
- Do not flush an offline outbox until the active session is server-validated and the queue owner matches the authenticated account.
- On logout, clear credentials and private in-memory state; define whether encrypted local message history is retained only on explicit user choice.
- On account switch, isolate or clear private cache and pending operations before rendering the next account.
- Offline mode must clearly distinguish cached/unverified content from current server-authorized content.
- Avoid storing phone numbers in general profile caches or analytics.

## 10. Access, correction, export and deletion lifecycle

Proposed user-facing account data routes (not implemented):
- `POST /v1/me/data-export-requests`;
- `GET /v1/me/data-export-requests/{request_id}`;
- `POST /v1/me/deletion-requests`;
- `GET /v1/me/deletion-requests/{request_id}`.

Sensitive requests require recent re-authentication and clear confirmation. Do not expose a destructive one-tap account deletion action without explaining consequences.

### 10.1 Export

Define a portable export containing the user's eligible profile, account data, user-authored content and relationships, with clear exclusions for other users' private data, moderation secrets and legally restricted records. Export delivery must be private, expiring, access-controlled and auditable.

### 10.2 Deletion

Use a staged, auditable lifecycle:
1. request received and identity re-verified;
2. explain consequences and any applicable retention exceptions;
3. revoke sessions and device/push credentials;
4. stop new account activity and prevent further discovery;
5. delete or de-identify eligible profile/content data across PHP, Supabase, Storage, notification and analytics systems;
6. clean account-owned device caches/outbox according to the documented local cleanup design;
7. retain only narrowly required records for a documented legal/security purpose, access-restricted and time-bounded;
8. complete backups according to a disclosed backup-expiry lifecycle, without promising immediate erasure from immutable backups;
9. provide a completion receipt and any retained-category explanation.

Do not silently convert deletion into indefinite suspension. Define the effect on messages already delivered to other participants, group content, financial ledger records, reports and appeals before enabling deletion.

### 10.3 Correction and account recovery

Provide a way to correct eligible profile data. Phone-number changes and account recovery require verified ownership and conflict handling; they must not be implemented as ordinary profile edits. Never expose another account's existence or data during conflict resolution.

## 11. Retention, minimization and access logging

Before activation, define a retention schedule by data category, purpose and legal basis:
- account identity and security/session events;
- profile and published social content;
- messages and attachments;
- contact matching artifacts;
- reports, moderation decisions and appeals;
- support cases;
- exports and deletion requests;
- analytics and diagnostic logs;
- backups and object-storage versions.

Collect the minimum necessary. Do not invent retention durations in code or promise a duration before policy/legal review. Record privileged access to sensitive data, but ensure audit logs do not duplicate message bodies, OTPs, tokens or unnecessary personal data. Limit audit access and define tamper resistance and expiry.

## 12. Cross-service consistency

The accepted Phase 1 sequence is PHP-first for OTP/auth integration, with Supabase treated as a separate trust domain until the identity bridge is approved.

- Do not assume PHP JWT is a Supabase Auth token.
- Each service must enforce its own authorization using a verified identity mapping; never trust client-provided user IDs.
- Do not copy private profile fields into public Supabase tables or make private Storage buckets public.
- Define propagation/reconciliation for profile edits, privacy opt-outs, blocks, deletion and session revocation across every service that stores derived data.
- A partial failure must be visible and retryable; do not report deletion or privacy change as complete while a connected data plane still exposes the old state.
- No migration, RLS change, grant, trigger, function or Auth configuration is authorized by this contract.

## 13. Acceptance evidence before activation

- Phone lookup returns discoverable accounts only, with consent checked server-side.
- Opt-out propagates to all lookup/discovery paths and cannot be bypassed by alternate endpoints.
- Public profile responses never contain phone, tokens, internal flags or private operational data.
- Profile audiences and blocks are enforced consistently across profile, content, messages and social routes.
- Profile editing is server-confirmed and uses one validation contract.
- Contact upload is off by default and separately revocable if introduced.
- Cache/outbox data is account-isolated and never flushed before session validation.
- Export/deletion requests are authenticated, auditable, status-tracked and propagated across connected services.
- Retention exceptions and backup expiry are disclosed and enforced.
- All acceptance points receive security/privacy regression testing only after the owner lifts the current verification hold.

## 14. Dependencies and implementation order

1. Confirm identity/session authority, account recovery and PHP/Supabase mapping.
2. Approve exact privacy defaults, profile audiences and field limits.
3. Implement minimal DTOs and server-backed profile read/update.
4. Add phone discoverability consent and enforce it in lookup/discovery.
5. Implement block precedence consistently before expanding social discovery.
6. Define contact matching only if product value justifies the privacy cost.
7. Implement account cache isolation and session-validated outbox behavior.
8. Define cross-service export/deletion and retention semantics before enabling account lifecycle controls.
9. Add privacy settings UI only when matching server enforcement is available.

## 15. Explicit hold and non-actions

This document is a design contract only. It does not change source code, schema, migrations, RLS, policies, grants, triggers, functions, Auth/SMS settings, profile values, user preferences, contact data, external services or deployed systems. It does not move Messaging or YOU & ME.

No tests, app execution, Flutter analysis, PHP/Composer execution, SQL mutation, migration, endpoint call, RPC, production probe, deployment, workflow dispatch, APK/AAB build or account operation was performed. The owner's hold remains active; `main` remains outside the work scope.
