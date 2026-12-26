# WP-39 — Contact Discovery and Local-to-Production Execution Plan

## Status and guardrails

- Branch: `design/no-ci-completion`; `main` remains untouched.
- This is an implementation contract and dependency map, not evidence that the features below are already live.
- Existing owner hold remains in force: no app execution, tests, Flutter analysis, PHP/Composer execution, database mutation, workflow dispatch, or APK/AAB build until explicit authorization.
- No phonebook upload or contact matching may occur without a clear in-app explanation and affirmative permission/consent.
- Do not expose whether arbitrary phone numbers are registered through an unauthenticated endpoint.

## A. Discover people who already use Gapino

### User-facing behavior
1. Add a dedicated "مخاطبین گپینو" destination in the existing discovery/people area without moving the approved primary navigation.
2. Explain why contact access is requested and that only normalized phone numbers needed for matching are sent over HTTPS.
3. Request Android contacts permission only after the user chooses "یافتن مخاطبین".
4. Offer a no-permission alternative: search by phone number or invite using the platform share sheet.
5. Show only accounts matched to contacts, with display name/avatar where available, a clear "عضو گپینو" indicator, profile access, and start-chat action.
6. Include refresh, loading, empty, permission-denied, offline, and retry states.
7. Never upload contact names, email addresses, notes, postal addresses, or the complete address book. Do not retain raw phone lists on the server or log them.
8. Provide a clear stop/revoke path and do not silently rescan in the background.

### Client implementation sequence
- Add a maintained Android-compatible contacts permission/read package after checking its supported Flutter/Dart/Android constraints.
- Add a small repository/service layer that reads only phone fields after explicit permission.
- Normalize Iranian local numbers and international E.164 values consistently; avoid guessing country codes for ambiguous numbers.
- Deduplicate locally, cap each request batch, send over the existing HTTPS authenticated API, and clear transient phone-number buffers after matching.
- Render matched results from server-returned user IDs and safe profile fields only.
- Reuse the existing authenticated conversation creation and real conversation page; do not route sample cards into real chat/report actions.
- Handle permission denial without blocking manual search or the rest of the app.

### Server implementation sequence
- Add an authenticated batch contact-match route using the existing `users.phone` index/unique field, if confirmed in the deployed schema.
- Enforce a conservative per-account and per-IP rate limit, strict batch-size limit, phone-format validation, and self-account exclusion.
- Return only the minimum fields required by the UI: user ID, display name, and optional avatar URL.
- Do not return phone numbers, account existence details for arbitrary single lookups, or internal account flags.
- Ensure block/privacy rules are applied before returning a match; once per-user blocking exists, blocked relationships must be excluded in both directions according to the approved policy.
- Do not add a new table or apply SQL as part of this source-only phase. If deployed schema differs from repository assumptions, stop and request authorized schema work.

### Acceptance evidence (later, only after QA is authorized)
- Permission is requested only after a user action and denial leaves manual search usable.
- Only phone fields are processed; names and unrelated contact data never leave device.
- Batch size, rate limit, account isolation, self-exclusion, and privacy/block filtering are verified.
- Matching results open the correct account and create a server-backed conversation.
- Revoke/stop behavior prevents future reads and uploads.

## B. Move local/sample social features to real services

The phrase "real launch" means deployed, monitored, secured services with verified provider integrations, not merely an API class or a successful source commit.

### Messaging
- Retain the existing authenticated conversation and text-message API foundation.
- Complete delivery acknowledgements, cursor pagination, idempotent retry, per-account outbox fencing, unread state, and cross-device synchronization.
- Add authenticated media upload/download with private object storage, short-lived access, content limits, type validation, malware scanning where supported, and lifecycle cleanup.
- Add push notifications only after device registration, permission/consent, provider credentials, signed delivery, token rotation, and user notification preferences are ready.
- Add realtime delivery/presence only with an actual deployed realtime transport; polling/cache is not to be described as realtime.

### Stories
- Replace local-only story lists with server-owned story records and private media objects.
- Implement publish, list, view, expiry, delete, audience selection, viewer authorization, and report/moderation lifecycle.
- Enforce audience privacy on the server for every read; client-side hiding is insufficient.
- Store view receipts only under a documented retention policy. Do not imply a story is published when it is only a local draft.

### Follow/friend/feed/discovery
- Persist follow relationships and profile visibility on the server.
- Implement server-side search and feed filtering, with privacy and block rules applied before results are returned.
- Distinguish sample/demo content from real accounts in both data models and UI.

### Groups, live, calls, and notifications
- Implement group/channel lifecycle, membership/roles, moderation, and message authorization before presenting sample group cards as live communities.
- Live broadcast and voice/video calls require a real signaling/media provider, TURN where required, device permissions, abuse reporting, and explicit recording consent. They remain disabled until these dependencies are deployed.
- Device tokens and notification preferences must be account-bound, revocable, and protected against cross-account leakage.

## C. Production launch prerequisites

1. Choose and provision a production API host, domain, TLS, database, backups, restore drills, monitoring, alerting, and operational ownership.
2. Configure production secrets outside GitHub/source, rotate development credentials, and document incident response.
3. Select and contract real SMS, push, private media storage, realtime, and (if enabled) live/call providers.
4. Complete authentication/session revocation, rate limits, privacy policy, retention/deletion workflows, abuse handling, and moderator audit controls.
5. Confirm lawful account ownership and provider eligibility; do not bypass age, KYC, or contractual requirements.
6. Complete source implementation and integration first. Only after the owner explicitly lifts the hold: run one consolidated QA campaign, consolidate/fix defects, perform regression, then build one APK from the frozen approved commit.
7. Store release signing material securely and prepare store privacy disclosures, data-safety declarations, support contact, and incident process.

## D. Current evidence boundary (2026-12-26)

- A single-number authenticated lookup route exists in source; it is not a contact-book matching feature.
- Existing private text conversations and message reporting have source-level implementation, but no production deployment or runtime/device evidence is established.
- YOU & ME follows and stories remain local in the inspected page state; they are not live social graph/story services.
- Text attachments are explicitly rejected by the current backend route.
- Push provider, production realtime transport, private media storage, and production deployment are not established.
- Per-user block relationship is absent from the inspected schema; do not misuse the account-wide `is_blocked` flag.
- Contact permission, contact batch matching, server-backed stories/follow graph, media, push, and production provider integrations remain implementation work.
- No tests, execution, Flutter analysis, PHP/Composer checks, database changes, workflow runs, or APK builds are performed under the current hold.

## E. Work order

1. Implement the privacy-first contact matching API and client repository/UI.
2. Complete per-user block model and enforcement only after explicit database-migration authorization.
3. Convert follow/profile discovery and stories from local state to authenticated server-owned records.
4. Complete messaging delivery, pagination, attachments, notification and realtime lifecycle.
5. Complete groups/community moderation and remaining social features.
6. Provision production infrastructure/providers and perform deployment hardening.
7. At the owner's explicit release authorization, run the single consolidated QA/defect-fix/regression/build phase.

