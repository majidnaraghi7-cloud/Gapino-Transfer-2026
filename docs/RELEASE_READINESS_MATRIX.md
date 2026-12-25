# Gapino release-readiness matrix

This is a source and product readiness checklist, not a declaration that the app is production-ready. Items are marked as implemented in the current client, documented/planned, or still requiring external integration and verification.

## 1. Games and progression
- [x] Two separate question banks exist: Mind Room and Brain Arena.
- [x] Source-level content audit: 40 questions per bank, eight questions in each of five stages, four options per question, answer index within option bounds, no duplicate prompt within either bank.
- [x] Mind Room has a visual sequence-memory mode; Brain Arena has a local practice opponent and a timed speed duel.
- [ ] Expand both banks substantially while maintaining quality, age-appropriate language, clear explanations, and answer review.
- [ ] Review all timer, restart, scoring, progress, and achievement behavior on supported devices.
- [ ] Decide whether future online competition is in scope; do not describe the local opponent as online or as a live AI.

## 2. Visual identity and navigation
- [x] Six primary destinations are present: Home, Games, Gold & Rewards, Profile, Settings, and Themes.
- [x] The reusable background is used behind the six primary destinations and nested discovery/game routes.
- [x] Four selectable theme accents are defined, with a live preview card on the Themes page.
- [ ] Confirm final approved logo artwork and compare the in-app logo with Android launcher assets.
- [ ] Inspect image crop, opacity, contrast, text scaling, and narrow-screen layout on real devices.
- [ ] Confirm all packaged image assets exist and are the intended final versions.

## 3. Store, Gold, rewards, and profile
- [x] Direct-price cosmetic ownership and equipped state are stored locally.
- [x] Profile title collection contains 20 direct-purchase cosmetics; frames and badges remain separate collections.
- [x] Performance achievements are separate from purchasable cosmetics.
- [x] UI disclosure states that Gold and purchases are local to the device.
- [ ] Add account-backed sync and a server-authoritative wallet before presenting balances as transferable or commercially backed.
- [ ] Add idempotent reward processing and server verification before granting any online or ad-based reward.
- [ ] Review restore, reinstall, multi-device, and interrupted-purchase behavior.

## 4. Ads and sponsorship
- [x] Ad Center provides a local preview and sample scheduling calculation.
- [x] UI and documentation disclose that submissions do not reach a server and sample multipliers are not approved tariffs.
- [ ] Confirm eligible ad provider, publisher account, target audience, store policy, privacy consent, and age-suitability requirements.
- [ ] Add server-side campaign submission, moderation/approval, billing, inventory, and reporting.
- [ ] Add frequency caps and verified reward callbacks; never grant rewards from an unverified client-only event.
- [ ] Add sponsor disclosure and campaign pause/rejection controls.

## 5. Main pages, settings, and user experience
- [x] Local theme and basic sound/notification preferences are persisted on-device.
- [x] Local-only messaging and advertising functions are identified as such in the current UI.
- [ ] Review empty, loading, offline, failure, and permission-denied states on every route.
- [ ] Add accessible labels, text scaling review, and RTL layout review.
- [ ] Confirm settings persist consistently after rapid changes and app restart.
- [ ] Review support, report, block, and moderation flows before opening user-to-user communication.

## 6. Backend, security, and release operations
- [x] Backend API foundation and endpoint inventory are documented.
- [ ] Connect the Flutter client to deployed authenticated API endpoints.
- [ ] Configure production SMS/OTP delivery, rate limits, expiry, attempt limits, and abuse controls.
- [ ] Configure secure message/file storage, pagination, push notifications, and delivery status.
- [ ] Configure payment gateway callbacks with signature verification and idempotency.
- [ ] Implement reporting, blocking, moderation queues, audit logs, retention/deletion policy, backups, and restore drills.
- [ ] Configure HTTPS, secrets management, monitoring, alerting, logging hygiene, and incident response.
- [ ] Complete privacy/legal review for launch markets and app-store requirements.
- [ ] Run focused tests, static analysis, release build, and device checks only after the user authorizes the final verification phase.

## Verification boundary
The question-bank audit above was a source-text inspection only. No app execution, automated test, analyzer, build, APK generation, or device test was run as part of this work. Those activities remain deferred until all agreed design and game work is complete.
