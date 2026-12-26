# Gapino — WP-22 Privacy Center, Personal Data Controls, Consent and Data Rights Contract

Date: 2026-12-26
Branch: `design/no-ci-completion`
Status: documentation-only privacy and product contract. No implementation authorized.

## 1. Purpose

Define a user-facing Privacy Center that explains what personal data Gapino handles, why it is used, which visibility and discovery controls the user can change, how consent is recorded, and how users can request access, correction, export or deletion where legally applicable.

The Privacy Center must connect profile visibility, phone discoverability, contact permissions, social graph, stories, messaging, marketplace, notifications, advertising, support and account lifecycle into one understandable control model. It must not promise rights, deletion or export behavior that the underlying systems cannot actually perform.

This is a target design, not a claim that a complete privacy dashboard or automated data-rights workflow currently exists.

## 2. Current baseline and evidence boundaries

Fresh read-only source snapshots:
- `lib/main.dart`: SHA `b6c1fdc7c77aa4d29f4c82dfc4b240d786eed109`, 3,736 lines.
- `lib/features/you_and_me_page.dart`: SHA `395143c4d7e036341c2671dfd84f91db9bce03d1`, 1,073 lines.

Related contracts reviewed:
- WP-03 profile/privacy/discovery/You & Me;
- WP-14 local data/account isolation/migration;
- WP-18 search/discovery/recommendations/personalization;
- WP-20 support, appeals and recovery;
- WP-21 personal security center;
- Security, Privacy, Trust & Safety Operations Contract.

Static observations from inspected Flutter snapshots:
- Main profile name and bio are read/written through local SharedPreferences keys.
- YOU & ME reads and writes the same local profile name/bio keys; this is a shared local preference pattern, not proof of a server-backed canonical profile.
- YOU & ME includes local following/story/profile behaviors in the inspected source; local counts and sample people are not verified server-side social graph data.
- Main settings include local notification, sound and motion preference persistence. These are not equivalent to OS permission, server-side consent or a complete privacy-preference service.
- The inspected profile surfaces do not establish a complete field-level public/private visibility policy or data export/deletion workflow.

These observations apply only to the exact source snapshots. They do not prove the absence of external systems or uninspected routes.

## 3. Privacy Center principles

1. **Plain-language transparency:** explain what data is used, for which purpose, by which system and for how long.
2. **User agency:** controls must be understandable, reversible where possible and effective on the server when they claim to be server controls.
3. **Purpose limitation:** data collected for account security or support must not silently become advertising or recommendation data.
4. **Minimization:** collect only data required for a stated feature and lawful purpose.
5. **Default safety:** private or limited visibility by default for sensitive fields and new features.
6. **Granular consent:** separate optional purposes rather than one broad “agree to everything” switch.
7. **No dark patterns:** refusal must not be hidden, punished or made needlessly difficult.
8. **Truthful state:** distinguish local preference, OS permission, server consent, contractual basis and legal obligation.
9. **Accountability:** store policy version, purpose, timestamp, source and withdrawal where applicable.
10. **Accessibility:** Persian-first, RTL, plain language, readable controls and reduced-motion support.

## 4. Privacy Center entry points and sections

Expose the Privacy Center through existing approved Settings/Profile entry points without rearranging primary navigation. Suggested sections:
- Privacy overview;
- Profile and personal information visibility;
- Phone/email discoverability;
- Contact access and address-book matching;
- Followers/following and social visibility;
- Stories, posts and public-page audience;
- Messaging and group privacy;
- Marketplace seller/buyer public information;
- Search and recommendation controls;
- Notifications and device permissions;
- Advertising and personalization choices;
- Data access, correction, export and deletion requests;
- Consent and policy history;
- Privacy help and support.

Each control must explain scope, consequences, whether it is local or server-enforced, and when a change takes effect.

## 5. Data inventory and transparency

Maintain a versioned, user-readable data inventory. Each category must state:
- data category and examples;
- source (user input, device, service event, third party);
- purpose and feature;
- whether required or optional;
- authoritative system/processor;
- recipients/processors and transfer category where applicable;
- retention criteria;
- user controls and rights route;
- security classification;
- last policy review date.

Suggested categories:
- account identifiers and authentication metadata;
- profile details and profile media;
- contacts and discoverability signals;
- messages, group membership and social interactions;
- stories, posts, comments and reactions;
- marketplace listings, orders and seller records;
- Gold, purchases, subscriptions and reward ledger;
- game progress, scores and achievements;
- device installation, session and security events;
- notification preferences and delivery endpoints;
- support tickets, appeals and evidence;
- diagnostics, crash reports and service telemetry;
- consent and privacy request history.

Do not state that a data category is collected merely because it appears in a proposed architecture. Mark each category as current, planned, not collected or externally processed based on verified evidence.

## 6. Profile and personal-field visibility

A future field-level policy should define visibility separately for:
- display name;
- avatar/profile media;
- bio;
- optional public links;
- online/last-seen state;
- follow/follower lists;
- stories/posts;
- marketplace seller profile;
- public achievements and game rankings.

Potential visibility levels:
- only me;
- approved followers/friends;
- group/community members;
- signed-in Gapino users;
- public (only for features explicitly designed for public access).

Rules:
- Default sensitive personal fields to the narrowest useful audience.
- Never expose phone number or private email on public profile by default.
- A public display name is not proof of identity.
- Changes must apply to cached views, search indexes, feeds, deep links and media access—not merely hide a UI widget.
- Explain propagation delay if caches/indexes require time to refresh.
- Blocked-user restrictions take precedence over ordinary audience membership.
- Do not let a user infer hidden profile fields from search results, counts or error messages.
- Keep Messaging and YOU & ME placements intact; privacy controls do not relocate either feature.

## 7. Phone discoverability and contact permissions

Phone-number lookup and address-book matching require explicit, separate choices:
- allow other users to find me by verified phone number;
- allow contact matching (if introduced);
- upload/sync contacts (off by default and not required for account use);
- remove previously uploaded/matched contact data;
- explain matching method and retention.

Requirements:
- No silent contact upload.
- No forced contacts permission for login, messaging or ordinary app use.
- OS contacts permission is separate from Gapino consent.
- A user who denies contacts permission retains core functionality.
- Normalize phone numbers securely and avoid revealing whether a number has an account.
- Apply discoverability consent before lookup results are returned.
- Rate-limit lookup and resist enumeration.
- Do not expose a contact's name or phone to other users merely because one person uploaded an address book.
- Provide withdrawal and deletion route for contact-derived data, subject to lawful limits.
- Do not use contact graphs for unrelated ad targeting.

## 8. Social, stories and group audience controls

For each content type, define:
- creator/owner;
- audience selection at creation;
- default audience;
- editability after publication;
- share/re-share policy;
- block/report behavior;
- retention/expiry;
- archive/delete semantics;
- audience changes and cache invalidation.

Stories, live content, groups, channels, communities and public pages must use the contracts in WP-04/WP-16 and the same central authorization policy. A client-side audience label is not access control. Private content must be checked server-side on every read, media grant and notification deep link.

## 9. Search, discovery and recommendation controls

Align with WP-18:
- expose whether the user is discoverable by phone, username or public content;
- provide pause/disable controls for optional personalized recommendations where feasible;
- explain high-level recommendation inputs without disclosing anti-abuse rules;
- support reset of optional recommendation history where lawful and technically supported;
- do not use private messages, sensitive traits, inferred health/religion/politics or contact lists for recommendation ranking;
- provide a clear distinction between organic and paid/promoted results;
- avoid leaking private group membership or hidden profiles through search snippets, autocomplete, counts or ranking;
- do not make disabling personalization degrade core account access.

## 10. Notifications, analytics and advertising consent

Distinguish these separate states:
- in-app notification preference;
- Android OS notification permission;
- server-side device registration;
- optional analytics/diagnostics consent;
- personalized advertising consent where required;
- non-personalized advertising eligibility;
- essential security/service communications;
- legally required processing.

Requirements:
- no single global toggle that conflates unrelated purposes;
- essential security/account processing must not be presented as optional advertising consent;
- refusal of optional analytics or personalized ads must not block core features;
- consent text names the purpose and policy version;
- withdrawal is as easy as granting consent;
- no sensitive support/security/ticket data used for ads;
- ad inventory and consent must respect age-appropriate requirements and applicable law;
- do not claim a consent signal is enforced until server and SDK/provider behavior is verified.

## 11. Data access and portability requests

Offer a guided request to obtain a copy of the user's personal data where required and supported.

A request workflow must:
- verify the requester using an approved authentication/recovery path;
- describe data categories included and excluded;
- identify third-party data or another person's information that cannot be disclosed;
- prepare a machine-readable export and a readable summary where feasible;
- use a short-lived authenticated download grant;
- notify the user through an approved channel;
- expire download links and record access;
- protect export from unauthorized account switching;
- include export generation status and clear failure/retry path;
- avoid putting the export in public storage or ordinary email attachment.

Export must be generated from authoritative sources, not merely the current device cache. It must distinguish local-only data from server-held data and identify data that cannot be recovered from the server.

## 12. Correction and rectification

Provide correction paths for:
- profile details;
- inaccurate account metadata;
- marketplace listing details;
- support-case factual errors;
- other personal data where legally applicable.

Requirements:
- verify authority to change the field;
- record prior/current values only as required for audit and lawful purpose;
- propagate corrections to derived views and search indexes;
- distinguish correction from deletion and from dispute/appeal;
- do not allow profile edits to rewrite immutable financial/security audit records;
- protect other users' content and legal evidence from unauthorized alteration.

## 13. Deletion, deactivation and retention

Do not provide a one-click “delete everything immediately” promise unless every authoritative system and processor supports it.

Separate:
- local sign-out and local cache clearing;
- account deactivation;
- account deletion request;
- deletion of optional content;
- removal from discoverability/search;
- retention required for financial, fraud, safety, legal or dispute purposes;
- backup expiry and disaster-recovery lifecycle;
- anonymization or aggregation where lawful.

A deletion workflow must:
1. explain consequences and irreversible effects;
2. authenticate the requester;
3. identify linked services and active orders/subscriptions/support cases;
4. allow cancellation of pending requests where policy permits;
5. apply a documented retention/legal-hold check;
6. revoke sessions and notification endpoints at the appropriate stage;
7. delete or anonymize eligible records across authoritative systems and processors;
8. propagate to search indexes, caches, media and derived data;
9. preserve only legally justified records with restricted access;
10. record completion, exceptions and backup expiry expectations;
11. provide appeal/contact route for disputed retention.

Never silently delete another user's messages or shared financial records in a way that breaks lawful records or other participants' data rights. Define per-domain deletion semantics and explain what remains visible to conversation participants.

## 14. Consent and policy history

A consent record should include:
- account reference;
- purpose identifier;
- choice (granted/denied/withdrawn);
- policy/notice version;
- timestamp and source;
- locale;
- relevant device/app version where proportionate;
- withdrawal timestamp;
- evidence of user action.

Rules:
- no preselected optional consent;
- no bundled consent for unrelated purposes;
- no retroactive change to historical consent records;
- new purpose or materially changed processing triggers updated notice/choice where legally required;
- policy acceptance is distinct from optional consent;
- consent must not be used as a substitute for another legal basis where consent is not appropriate;
- staff cannot edit a user's consent history to conceal past state.

## 15. Privacy requests and case lifecycle

Proposed states:
- draft;
- submitted;
- identity verification pending;
- under review;
- awaiting clarification;
- processing;
- partially completed;
- completed;
- denied with reason;
- appealed;
- closed.

Every transition is timestamped and audited. User-visible explanations must be distinct from restricted internal notes. Time limits must be set by applicable law and operational capacity, not invented in the app. A request may be linked to WP-20 support, but privacy-rights cases require specialist routing and restricted access.

## 16. Staff, processors and cross-border access

- Define privacy officer/data protection owner and escalation route appropriate to the operating jurisdiction.
- Staff access is role-scoped, purpose-bound, time-limited and audited.
- Support agents cannot browse full exports by default.
- Export/deletion execution requires system-specific authorization and review.
- Processor/subprocessor inventory, contract, location and transfer mechanism must be documented.
- Cross-border access and data residency require legal review.
- Legal requests require authority validation, scope minimization, approval and audit.
- Do not claim a privacy certification or legal compliance status without independent evidence.
- Keep data processing agreements and vendor retention commitments current.

## 17. Proposed conceptual data model

Illustrative only; no DDL authorization:
- `privacy_purposes`: purpose key, description, required/optional classification and policy version.
- `privacy_notices`: localized notice versions and publication state.
- `privacy_consent_events`: append-only user choice, purpose, version, timestamp and source.
- `privacy_field_policies`: field/content type, audience and policy version.
- `privacy_requests`: access/export/correction/deletion request, state, identity verification reference and decision.
- `privacy_request_events`: append-only state and decision timeline.
- `privacy_exports`: scoped export job, object reference, expiry and access audit.
- `data_retention_policies`: domain, purpose, retention criteria, legal hold and deletion method.
- `processor_registry`: processor purpose, data categories, jurisdiction, contract and deletion/return terms.
- `privacy_audit_events`: staff access, export, correction, deletion and policy actions.
- `discoverability_preferences`: account-scoped, purpose-specific choices.
- `profile_visibility_preferences`: field-level visibility policy.

Canonical account ownership must follow WP-00. These conceptual names do not imply that such tables exist.

## 18. Proposed API domains (not existing endpoint claims)

User-facing candidate routes:
- `GET /v1/privacy/overview`
- `GET /v1/privacy/data-inventory`
- `GET /v1/privacy/preferences`
- `PATCH /v1/privacy/preferences`
- `GET /v1/privacy/consents`
- `POST /v1/privacy/consents`
- `POST /v1/privacy/consents/{purpose}/withdraw`
- `GET /v1/privacy/visibility`
- `PATCH /v1/privacy/visibility`
- `POST /v1/privacy/requests`
- `GET /v1/privacy/requests`
- `GET /v1/privacy/requests/{requestId}`
- `POST /v1/privacy/requests/{requestId}/messages`
- `POST /v1/privacy/requests/{requestId}/appeals`
- `GET /v1/privacy/exports/{exportId}` (authenticated, expiring grant only)

Staff-only candidate routes:
- specialist request queue and assignment;
- identity verification status;
- export job approval and audit;
- deletion/retention/legal-hold review;
- processor task tracking;
- policy/notice publication and versioning;
- restricted audit review.

All routes require object-level authorization, idempotency, rate limits, audit, schema validation, safe errors and retention controls. These are proposals, not evidence that endpoints exist.

## 19. UX and accessibility

- Preserve red/white/gold visual identity and approved navigation.
- Keep Messaging and YOU & ME in their existing positions.
- Persian-first RTL; mixed Latin IDs and legal terms remain readable.
- Use concise summaries with expandable detail, not dense legal walls.
- Every switch explains purpose, effect, scope and whether server enforcement is available.
- Distinguish “saved on this device” from “applied to your account.”
- Show loading, offline, stale, unavailable, error and success states.
- If offline, queue only safe preference changes with version/conflict handling; never claim server-side deletion or consent withdrawal before acknowledgement.
- No pre-ticked optional consent, deceptive colors or obstructive refusal path.
- TalkBack labels, dynamic text, keyboard navigation and reduced motion.
- Provide a downloadable/printable privacy summary only through a protected channel.

## 20. Delivery sequence and dependencies

| Order | Work package | Dependency |
|---|---|---|
| PRIV-0 | Confirm operating jurisdictions, data controller and legal basis | Owner/legal |
| PRIV-1 | Complete authoritative data/processor inventory | WP-00 + all domain contracts |
| PRIV-2 | Approve retention, backup and legal-hold matrix | Security/operations |
| PRIV-3 | Define field-level profile/discovery policy | WP-03/WP-18 |
| PRIV-4 | Define granular consent and policy versioning | WP-16/ads/analytics |
| PRIV-5 | Establish server-enforced preferences and consent ledger | Identity/data ownership |
| PRIV-6 | Build access/export pipeline across authoritative stores | WP-00 + domain owners |
| PRIV-7 | Build correction and deletion orchestration | Retention/legal review |
| PRIV-8 | Integrate processors, storage, search indexes and caches | Infrastructure |
| PRIV-9 | Specialist privacy request operations and appeals | WP-20 |
| PRIV-10 | Privacy Center UX, localization and accessibility | WP-08 |
| PRIV-11 | Security/privacy/legal review and staged rollout | Release governance |

Do not build an export from SharedPreferences and call it a full account export. Do not execute account deletion until all domain owners and retention exceptions are mapped.

## 21. Future verification matrix

No tests are run in this WP. After separate authorization, verify:
- each privacy preference has a clear purpose and authoritative enforcement point;
- optional consent is unbundled and not preselected;
- refusal does not block unrelated core features;
- withdrawal is persisted and propagated;
- OS permissions and app consent are represented separately;
- phone discoverability requires explicit opt-in and does not leak account existence;
- contacts are never uploaded without clear permission and purpose;
- field visibility applies to APIs, search, feed, media and deep links;
- blocked-user rules override normal audience policy;
- exports cover authoritative sources and disclose exclusions;
- export links are private, short-lived and account-bound;
- correction propagates to derived views without rewriting immutable records;
- deletion honors retention/legal holds and propagates to caches/indexes/media/processors;
- local cache clearing is not misrepresented as server deletion;
- support staff cannot access privacy requests outside their scope;
- consent history is append-only and auditable;
- cross-account data isolation holds during account switching;
- Persian RTL, accessibility and reduced-motion criteria pass;
- public privacy statements match actual observed system behavior.

No criterion is marked passed.

## 22. Stop/go gates

- **P0:** operating jurisdictions, controller identity and legal review path confirmed.
- **P1:** authoritative data inventory and processor register complete.
- **P2:** retention, backup expiry and legal-hold matrix approved.
- **P3:** field-level visibility and discoverability rules approved.
- **P4:** granular purpose/consent taxonomy and notice versions approved.
- **P5:** server-side enforcement and canonical ownership confirmed.
- **P6:** export completeness, private delivery and expiry design approved.
- **P7:** correction/deletion orchestration and exception handling approved.
- **P8:** processors, cross-border transfers and data residency reviewed.
- **P9:** specialist privacy support and appeal workflow staffed.
- **P10:** UX, localization and accessibility reviewed.
- **P11:** independent security/privacy/legal review complete.
- **P12:** implementation, test/runtime and deployment separately authorized.

Until relevant gates are approved, the Privacy Center must label unavailable controls honestly and must not claim export/deletion completion.

## 23. Related contracts

- `docs/WP03_PROFILE_PRIVACY_DISCOVERY_AND_YOU_AND_ME_DELIVERY_SEQUENCE.md`
- `docs/WP14_LOCAL_DATA_ACCOUNT_ISOLATION_AND_MIGRATION_PLAN.md`
- `docs/WP18_UNIFIED_SEARCH_DISCOVERY_RECOMMENDATIONS_AND_PERSONALIZATION_CONTRACT.md`
- `docs/WP20_SUPPORT_CENTER_TICKETS_APPEALS_AND_ACCOUNT_RECOVERY_CONTRACT.md`
- `docs/WP21_PERSONAL_SECURITY_CENTER_DEVICE_AND_SESSION_MANAGEMENT_CONTRACT.md`
- `docs/SECURITY_PRIVACY_TRUST_AND_SAFETY_OPERATIONS_CONTRACT.md`

## 24. Explicit non-actions

Documentation-only. No Flutter/PHP source, asset, dependency, Android configuration, database schema/data, Auth, RLS, Storage, profile, visibility, discoverability, contact, consent, privacy preference, export, correction, deletion, support request, processor, provider, workflow or production setting was modified. No user/profile/contact/message/export/consent data was read. No consent was granted/withdrawn, no export generated, no data corrected/deleted, and no external communication initiated. No tests, Flutter analysis, app execution, PHP/Composer command, SQL operation, profiling, workflow dispatch, APK/AAB build, deployment or store submission was performed. The owner's hold remains active; `main` remains untouched.
