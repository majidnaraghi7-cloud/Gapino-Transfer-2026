# Gapino — WP-03 Profile, Privacy, Discovery and YOU & ME Delivery Sequence

Date: 2026-12-26
Branch: `design/no-ci-completion`
Status: documentation-only delivery plan. No source or runtime implementation is authorized.

## 1. Purpose and fixed navigation boundary

This plan turns the existing profile/privacy and social-graph blueprints into an ordered, file-aware implementation sequence for WP-03.

The existing YOU & ME destination and its approved navigation position are preserved. Messaging is also preserved exactly where it currently appears. This work concerns the behavior and data behind those surfaces; it does not move, remove, rename or redesign navigation.

The current no-test/no-execution/no-database/no-build hold remains active.

## 2. Source-grounded baseline

The reconciled repository reviews and contracts record these limitations:

- `lib/features/you_and_me_page.dart` stores profile display name and bio locally in SharedPreferences; following state and sample follower/following counts are local/sample data.
- The inspected Flutter API client contains phone lookup and conversation-related methods but no established public-profile read/update, follow graph, social search, block or feed API integration.
- PHP has an authenticated exact-phone lookup route with rate limiting, but the inspected query does not enforce an account-owner discoverability-consent predicate.
- The inspected conversation-creation path checks target account existence/platform-block status but does not establish bilateral user-to-user block enforcement.
- Profile fields exist in the database model, but the inspected API does not provide a complete public-profile contract or privacy-audience model.
- No server-backed follow graph, personalized feed, story publication or social reaction lifecycle is proven by the inspected YOU & ME implementation.
- PHP-first is the accepted Phase 1 authentication sequence; it is not a permanent cross-service identity decision. PHP and Supabase credentials remain distinct.
- The PHP backend remains a development foundation, not production-approved.

These are repository findings, not claims about a deployed production service.

## 3. Entry gates

Do not cut over local UI state to server-authoritative behavior until the applicable gates are evidenced and accepted.

### G0 — Identity and session (WP-00/WP-01)

- Approved API origin and environment ownership.
- Server-validated PHP session and revocation semantics.
- Secure credential storage and account-generation isolation.
- Server derives actor identity; clients cannot choose the acting account by sending a user ID.
- No PHP bearer token is passed to Supabase Auth, Storage or Realtime.

### G1 — Privacy policy decisions

Owner approval is required for:
- initial profile audience and exact public fields;
- public handle rules and reserved names;
- phone discoverability default (recommended off);
- private-account follow approval;
- block precedence and what each side can see;
- contact matching, if offered at all;
- online/last-seen and read-receipt semantics;
- export, deletion, retention and backup-expiry policy.

The conservative defaults in the source privacy contract are proposals, not existing user settings.

### G2 — Server enforcement

- Every profile, lookup, relationship and content endpoint enforces the same privacy and block rules.
- Opt-out and block changes take effect on all relevant paths.
- DTOs exclude phone numbers, tokens, internal flags, staff fields and private operational data.
- Account state and privacy are checked at request time, not inferred from cached client state.

### G3 — Domain ownership

- One authoritative writer for profile/privacy and one for social relationships.
- Flutter local state is a draft/cache/projection only.
- Any Supabase projection or realtime delivery is non-authoritative until the identity bridge and ownership contract are approved.

## 4. File-by-file delivery sequence (future authorized source phase)

The paths below are proposed targets. Before any future edit, reconcile them against the current tree and avoid creating duplicate implementations.

| Order | File / area | Planned responsibility | Stop condition |
|---|---|---|---|
| 1 | `backend/public/index.php` and shared route middleware | Add server-owned profile/privacy/relationship route boundaries and consistent actor derivation | Stop if session authorization is not complete |
| 2 | PHP profile and privacy service/repository (new modules after tree review) | Read/update allowlisted profile fields; enforce audience and field limits | Stop if owner has not approved field/audience rules |
| 3 | PHP discovery/relationship service and repository | Consent-aware phone lookup, handle search, follow request/approval, unfollow and block | Stop if block precedence or privacy defaults remain unresolved |
| 4 | `backend/database/schema.sql` plus separate reviewed migration proposal | Describe profile versioning, privacy preferences, normalized handles and relationship states | No schema or migration change without separate explicit DB authorization |
| 5 | `lib/api_service.dart` | Add typed profile/privacy/search/relationship calls through the single WP-01 transport | No guessed endpoint or direct second client |
| 6 | `lib/features/you_and_me_page.dart` | Replace sample/local authoritative claims with repository-backed state while retaining local drafts | Do not imply server sync before confirmation |
| 7 | Profile domain models/repository/controller (new files only after tree review) | Normalize DTOs, loading/empty/offline/stale/error states and version conflicts | Stop if data ownership or error semantics are ambiguous |
| 8 | Existing profile and settings surfaces | Add profile edit and privacy controls tied to server-confirmed preferences | A local-only toggle must never imply access-control enforcement |
| 9 | Discovery/search presentation | Add handle search and consent-gated phone discovery | No contact upload by default; no account-existence oracle |
| 10 | YOU & ME social surfaces | Add follow/follow-request states and only then feed/story entry points | Feed/stories remain unavailable until their own content and moderation gates pass |

## 5. Profile contract

### 5.1 Separate private account from public profile

The authenticated account/session DTO and public profile DTO must be separate types.

Public profile responses must never include:
- phone number or OTP destination;
- access tokens, session IDs or recovery information;
- internal `is_admin` / `is_blocked` flags;
- moderation reports, support notes or staff data;
- private contact/discoverability metadata.

### 5.2 Profile read and update

Proposed routes from the existing privacy contract:
- `GET /v1/me/profile`
- `PATCH /v1/me/profile`
- `GET /v1/profiles/{public_handle}`

The server derives the owner from the PHP session, allowlists editable fields, validates normalized Unicode consistently, defines explicit clear/null semantics and returns the canonical saved version. Concurrent edits require a version/updated-at precondition or a documented conflict rule.

Suggested field limits already documented in the source contract (display name 1–30 user-perceived characters, bio 0–160, handle 3–24) remain proposals pending owner approval. Do not equate UTF-8 bytes with visible characters.

Client states must distinguish local draft, pending sync, server-confirmed and failed/conflict.

## 6. Privacy and discovery behavior

### 6.1 Phone lookup

The existing exact-phone lookup must not disclose account existence merely because a phone number matches.

Target requirements:
- discoverability defaults off unless the owner explicitly opts in;
- lookup response is generic for undiscoverable/nonexistent accounts;
- block pair overrides discoverability in both directions;
- rate limiting remains an additional abuse control;
- never return phone, email, internal flags or session data;
- opt-out applies immediately to all discovery routes and derived indexes.

### 6.2 Handle search

A public handle is an optional, user-controlled discovery path. It must support normalization, uniqueness, reserved names, rate limits, abuse reporting and revocation. A private profile must not become broadly discoverable through handle search if the chosen policy disallows it.

### 6.3 Contacts

Address-book upload/sync is off by default and is not required for core app use. If ever introduced, it needs separate informed consent, minimum OS permission, purpose limitation, revocation and deletion of derived artifacts. Do not store raw address books or treat predictable phone hashes as anonymization.

## 7. Social graph and block precedence

Represent follow as explicit server state, not a local list:
- none;
- request pending;
- approved/accepted;
- rejected/withdrawn;
- removed/unfollowed.

Private accounts require approval if that policy is selected. Counts are server-derived and should not expose hidden relationships where policy forbids it.

A block must override follow, profile audience, discovery, conversation initiation and content visibility consistently. Re-check on every request; stale cache or old deep links must not bypass a block. Platform suspension is distinct from user-to-user block.

Do not expose a moderation or staff relationship as an ordinary social edge.

## 8. Feed, stories and YOU & ME scope boundary

WP-03 first delivers profile, privacy, discovery and relationship foundations. A personalized feed must not be built on sample people, local follow preferences or unmoderated client-generated content.

Feed, reactions, comments, stories and live features require separate server content ownership, audience authorization, moderation/reporting, retention and notification contracts. Existing stories or sample cards remain explicitly labeled as sample/local until these gates pass.

The YOU & ME surface may retain its current design and navigation, but server-backed claims must reflect actual server-confirmed data.

## 9. Cache and account lifecycle

- Partition profile, relationship and discovery caches by immutable account ID.
- Never show account A's private cache after account B signs in.
- Mark offline cached data as stale/unverified; do not treat it as current authorization.
- Revalidate audience and block policy on server requests.
- On logout/account switch, cancel stale requests and isolate or clear private state.
- Profile deletion, privacy opt-out and block propagation must reach all projections and derived indexes.
- Do not claim export/deletion completion until every connected data plane has acknowledged the applicable operation.

## 10. Required later acceptance evidence (not performed)

After explicit authorization lifts the verification hold, test:
- public DTO excludes phone, token, internal flags and operational data;
- profile audience is enforced for owner, approved follower, pending follower, ordinary user, anonymous visitor and blocked pair;
- phone lookup opt-in/opt-out cannot be bypassed through alternate routes;
- handle normalization, uniqueness, reserved names and rate limits;
- block overrides discovery, follow, conversation creation and content visibility;
- concurrent profile edit conflicts are explicit and recoverable;
- account switch cannot reveal prior account's profile or relationship cache;
- offline state never claims current server authorization;
- contact matching remains off unless separately consented;
- export/deletion lifecycle is auditable and consistent across connected systems;
- YOU & ME navigation remains unchanged and sample data is not presented as live social data.

These are acceptance criteria only. None has been run or passed.

## 11. Stop/go checklist

Source implementation may begin only when:
- [ ] WP-01 server-validated session and account isolation are accepted.
- [ ] Profile fields, audiences and privacy defaults are approved.
- [ ] Discoverability and block precedence are approved.
- [ ] PHP route ownership and API response contract are approved.
- [ ] Data retention/export/deletion and support processes are defined.
- [ ] Any database migration has separate explicit authorization and rollback plan.
- [ ] Owner explicitly authorizes source changes and later verification as separate actions.

If any item is unresolved, continue with design/review only.

## 12. Source documents reconciled

- `docs/PROFILE_PRIVACY_DISCOVERABILITY_AND_DATA_LIFECYCLE_CONTRACT.md`
- `docs/PROFILE_PRIVACY_SOCIAL_GRAPH_AND_DISCOVERY_IMPLEMENTATION_BLUEPRINT.md`
- `docs/SEARCH_DISCOVERY_FOLLOW_GRAPH_AND_PERSONALIZED_FEED_CONTRACT.md`
- `docs/SOCIAL_DISCOVERY_FOLLOW_STORIES_AND_LIVE_PRIVACY_AUDIT.md`
- `docs/REPORTING_BLOCKING_MODERATION_AND_APPEALS_CONTRACT.md`
- `docs/SECURITY_PRIVACY_TRUST_AND_SAFETY_OPERATIONS_CONTRACT.md`
- `docs/WP00_CANONICAL_DATA_OWNERSHIP_MATRIX.md`
- `docs/WP00_API_ENDPOINT_REGISTRY_AND_COMPATIBILITY_MAP.md`
- `docs/WP01_CLIENT_CONFIGURATION_SECURE_SESSION_AND_BOOTSTRAP_CONTRACT.md`
- `docs/WP02_MESSAGING_IMPLEMENTATION_SEQUENCE_AND_INTEGRATION_GATES.md`

## 13. Explicit non-actions

Documentation-only. No Flutter/PHP source, dependency, Android configuration, database schema/data, migration, Auth, RLS, Storage, Realtime, provider, secret, account, profile, privacy preference, contact data, social relationship, message, workflow or production setting was changed. No tests, Flutter analysis, app execution, PHP/Composer command, SQL operation, workflow dispatch, APK/AAB build, deployment or store submission was performed. The user's hold remains active; `main` remains untouched.
