# Gapino parallel completion plan

## Working branch and release discipline
- Active development branch: `design/no-ci-completion`.
- Keep `main` unchanged until the user explicitly approves integration.
- Do not run the app, tests, analyzers, builds, or APK generation during this design/completion phase. Final verification is intentionally deferred until all agreed design and game work is complete.
- Review source and GitHub metadata only; never describe source inspection as a successful runtime test.

## Six parallel workstreams

### 1. Games and progression
- Keep Mind Room and Brain Arena mechanically distinct.
- Expand and quality-review each question bank; each currently has 30 questions arranged as five stages of six.
- Review explanations, ambiguity, duplicate prompts, timers, score persistence, stage unlocks, and achievements.
- Keep opponent play explicitly labeled as local simulation until a real online service exists.

### 2. Visual identity and shared surfaces
- Preserve the approved red gemstone G, gold crown, GAPINO wordmark, and maker credit.
- Keep the launcher and in-app brand assets aligned.
- Maintain the shared background behind all six primary destinations with page/theme-specific contrast overlays.
- Complete final visual review across four themes and multiple screen sizes only during the deferred verification stage.

### 3. Store, Gold, rewards, and profile
- Continue expanding direct-purchase cosmetics without random boxes or pay-to-win benefits.
- Keep profile title, frame, badge, and achievement unlocks independent.
- Clearly disclose that current balance and ownership persistence are local, not server-authoritative.
- Later connect account sync and a secure reward ledger before any commercial wallet claims.

### 4. Ads and sponsorship
- Keep the Ad Center explicitly labeled as a local preview until backend submission exists.
- Do not present illustrative multipliers as approved prices.
- Select an eligible provider only after target audience, store policy, publisher account, consent, and privacy requirements are confirmed.
- Require review, disclosure, frequency caps, and verified reward callbacks before live campaigns.

### 5. Main pages and settings
- Review all six destinations: Home, Games, Gold & Rewards, Profile, Settings, and Themes.
- Keep local-only features clearly identified.
- Preserve accessible navigation, legible controls, theme consistency, and the shared background.
- Check every route and empty/error state during final device verification.

### 6. Release readiness and operations
- Review backend readiness, secrets handling, OTP provider, file storage, push notifications, payment verification, abuse reporting, moderation, backups, and privacy disclosures.
- Do not claim production readiness while these integrations remain absent.
- At the end, perform one focused test/build/device-verification cycle and resolve all discovered issues before release.

## Current source-inspection findings
- Mind Room and Brain Arena each contain 30 stage-tagged questions (six per stage).
- Both game cards previously described four challenges per stage; this wording is corrected to six questions per stage.
- The shared background asset is registered in `pubspec.yaml` and is rendered by the reusable background widget.
- The launcher icon generator points to the approved root-level `gapino_logo_official.jpg`; final generated mipmap verification remains deferred.
- Ad Center currently previews a request locally; it does not submit a live campaign.
- Gold and cosmetic progress currently use local preferences; a server-authoritative wallet is not implemented.
- Backend documentation still lists production requirements including SMS provider, file storage, push, payment verification, rate limiting, audit logs, abuse reporting, backups, HTTPS, and security/load review.

## Acceptance rule
A workstream is not marked complete merely because its UI exists. Source changes, external integrations, and device/runtime verification must be reported separately and truthfully.
