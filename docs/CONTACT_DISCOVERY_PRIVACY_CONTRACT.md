# Gapino contact discovery: privacy and API contract

Status: design-only specification. No database migration, endpoint, permission, address-book access, or production setting is created by this document.

## Product goal

Let a signed-in Gapino member find people they already know who have independently chosen to be discoverable on Gapino. The feature must not turn the service into a phone-number enumeration API, silently upload an address book, or expose a member's registration status to arbitrary callers.

The first release should support explicit, user-initiated discovery and a clear path to withdraw consent. Manual one-number lookup is a separate, limited feature and must not be presented as automatic contact synchronization.

## Non-negotiable privacy rules

1. Address-book access is optional. Explain purpose, data flow, retention, and the fact that non-members' numbers may be processed before requesting the OS permission.
2. Never request contacts permission at app launch or as a condition of account creation, messaging, or profile access.
3. Never upload the address book in the background or continuously synchronize it.
4. Never store raw address-book numbers, unsalted hashes, or a reusable contact list on the server.
5. Unsalted hashes of phone numbers are not anonymization: the phone-number space is enumerable. Do not use them as lookup tokens.
6. Only return profiles whose owners explicitly enabled contact discovery. The default is disabled until the user opts in.
7. Do not reveal whether a particular phone number is registered through unauthenticated, single-number, bulk, or timing-differentiated responses.
8. Do not expose a contact match to a requester who is blocked by the matched account, or where either account's privacy settings disallow discovery.
9. Keep global account suspension separate from personal blocking.
10. Provide a clear opt-out, deletion/expiry policy, abuse monitoring, and accessible explanation in Persian.

## Recommended matching design

### Preferred production design: private set intersection

Use a reviewed Private Set Intersection (PSI) or OPRF-based protocol so the client can discover overlap without sending a plaintext address book and without receiving a directory of all registered numbers.

- The app normalizes phone numbers locally to E.164 using a maintained phone-number library.
- The app creates a short-lived, authenticated discovery session after explicit consent.
- A vetted PSI/OPRF implementation computes matches between the user's selected contacts and the eligible, opted-in account set.
- The server returns only minimal profile cards for matched, discoverable accounts.
- Session material expires quickly and is not reused across sessions.
- Cryptographic protocol selection, implementation, and threat-model review are release blockers; do not invent a custom PSI/OPRF construction.

### Controlled fallback if PSI is not ready

Do not silently substitute a plain SHA hash or a bulk phone-lookup endpoint. If a temporary server-assisted matching mode is approved, it must:
- require a second, explicit confirmation immediately before processing;
- use HTTPS and authenticated, short-lived sessions;
- process normalized numbers transiently and never persist or log them;
- enforce strict batch size, per-account, per-IP, and daily limits;
- return only opted-in matches and identical non-match behavior;
- document the residual exposure plainly and obtain privacy/security review before release.

If these conditions cannot be met, ship manual invite/share links instead of contact matching.

## Proposed API lifecycle (not implemented)

### 1. Start a discovery session

POST /v1/contact-discovery/sessions

Authenticated request fields:
- protocol_version
- client_nonce
- consent_version
- selected_contact_count (count only; no names)

Response:
- opaque session_id
- server nonce / protocol parameters
- expires_at
- protocol version accepted

Reject missing consent, unsupported protocol versions, stale sessions, and excessive request rates. Never include a phone-number registration result in this response.

### 2. Submit PSI protocol messages

POST /v1/contact-discovery/sessions/{session_id}/exchange

- Accept only messages defined by the selected, reviewed PSI/OPRF protocol.
- Enforce strict byte and item limits before expensive cryptographic processing.
- Bind each session to the authenticated account, nonce, protocol version, and expiry.
- Prevent replay and cross-account session reuse.
- Do not log request bodies or protocol payloads.

### 3. Retrieve matched profiles

GET /v1/contact-discovery/sessions/{session_id}/matches

Return only the minimum fields required for a useful contact card:
- opaque user ID
- display name
- avatar URL if the user has permitted it
- optional public profile summary
- relationship/action capability flags computed by the server

Do not return phone numbers, email addresses, private profile fields, hidden account status, or a count that could be used to infer non-matches beyond the user's own matched results.

### 4. Revoke consent

DELETE /v1/me/contact-discovery

- Disable discoverability immediately.
- Invalidate pending discovery sessions and cached eligibility data.
- Remove any retained protocol/session artifacts according to the documented retention policy.
- Confirm the new privacy state without disclosing other users' information.

A separate account-level setting should allow the user to review and change discoverability at any time.

## Profile and blocking authorization

A contact match is not permission to message. Before returning a match or enabling a conversation action, the server must evaluate:
- target account discoverability;
- requester and target block relationships in both directions;
- account suspension state;
- profile audience and age/safety rules;
- rate limits and abuse signals.

The client must not decide these rules from cached profile data. Conversation creation and message delivery must independently enforce block and privacy rules on the server.

## Abuse prevention and operational controls

- Per-account, per-IP, per-session, and global rate limits.
- Maximum contacts per request/session, maximum payload size, and bounded cryptographic work.
- Replay protection, nonce validation, short session expiry, and idempotent session handling.
- Generic errors that do not distinguish registered from unregistered phone numbers.
- Monitoring for repeated discovery attempts, account farms, and unusual match patterns.
- No raw phone numbers, contact names, PSI payloads, or tokens in application logs, analytics, crash reports, or support exports.
- Security review, privacy review, and independent protocol review before production enablement.

## UX flow

1. User opens «یافتن دوستان در گپینو» from the people/contact area.
2. Explain what is processed, why, what is not stored, and how to turn it off.
3. User explicitly chooses «ادامه و انتخاب مخاطبین».
4. Request Android contacts permission only at this point; handle denial without blocking the rest of Gapino.
5. Let the user select contacts where supported; show a progress state and a cancel action.
6. Display only eligible matched profiles, with clear «مشاهده پروفایل» and «شروع گفتگو» actions.
7. Offer «مدیریت حریم خصوصی مخاطبین» and «غیرفعال‌کردن یافتن من» in settings.
8. If no match is found, show a neutral empty state and optional invite/share action; do not imply that any specific person is not registered.

## Acceptance criteria before implementation

- [ ] Threat model documents what the server, client, network observer, and malicious user can learn.
- [ ] PSI/OPRF protocol and library are selected and independently reviewed.
- [ ] Discoverability defaults to off and is enforced server-side.
- [ ] Consent is versioned, explicit, revocable, and recorded without retaining the address book.
- [ ] No plaintext contact list or unsalted phone hash is persisted or logged.
- [ ] Match results disclose only opted-in profiles and minimum public fields.
- [ ] Blocking and privacy checks are enforced on every relevant server endpoint.
- [ ] Rate limits, replay protection, expiry, monitoring, and abuse response are specified.
- [ ] Android permission denial, cancellation, no-match, offline, and revoked-consent states are designed.
- [ ] Privacy notice and store disclosures are reviewed before release.

## Current Gapino status

- The existing app has a consent-gated, manual one-number lookup.
- That lookup is not address-book contact discovery and must remain described accurately.
- The current user schema has no discoverability preference and the database is locked against changes.
- Stories and follows are still local-only.
- Personal blocking is not implemented; a global account suspension flag must not be reused for it.
- This document does not implement or enable any of the above features.
