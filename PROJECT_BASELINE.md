# Gapino — Current Project Baseline

**Status:** Active baseline for all work from 2026-12-23 onward  
**Repository:** MNaragh/gapino_v2  
**Authority:** This document records the user's latest explicit correction and supersedes conflicting or older working assumptions until the user provides the original roadmap and explicitly approves a consolidated revision.

## 1. Product direction

Gapino remains a feature-rich super-app. This baseline does not reduce the project to a messenger, a demo, or a basic collection of mini-games. The wider super-app scope already established in the project remains in force; this document clarifies the game commitments.

## 2. Exactly two games

The agreed scope is **exactly two games**. The recent repository roadmap identifies them as **Speed Race (مسابقه سرعت)** and **Mystery Case (پرونده مرموز)**. Do not expand this to five or any other number without the user's explicit approval. Older game prototypes and unused game entries must not be reintroduced into the active product catalog.

## 3. Quality and 3D requirements

- The game experience must meet a high quality standard; simple repetitive mini-games are not an acceptable substitute.
- The 3D game experience must be genuinely three-dimensional, with real 3D environments, characters/objects, cameras, lighting, interaction and gameplay—not a 2D presentation dressed up with shadows or visual effects.
- The game interface must also be genuinely and impressively 3D, including its menus, transitions, animations, and interactions. Flat screens with simulated depth do not satisfy this requirement.
- A visual or technical prototype is not automatically an accepted final game. Runtime, gameplay, device and quality validation are required.

## 4. Game features

The game experience must include the complete supporting features appropriate to the final design, including player identity/profile, scores and history, progression and achievements, competition/rankings, settings and controls, save/resume, and integration with the Gapino account.

## 5. Wider super-app scope

The other established Gapino areas remain part of the project roadmap, including social profiles and networking, private/group/public messaging, media sharing, presence and notifications, safety/reporting controls, marketplace and ad management, useful services/content, support/administration, and the planned account, wallet, and Golden subscription capabilities. Their exact implementation and production readiness must be verified; listing them here is not a claim that they are already complete.

## 6. Repository work observed in the latest 12-hour window

The following activity was visible in the repository and its pull-request records on 2026-12-23. GitHub timestamps below are UTC. Pull requests are isolated proposals; their presence does not mean their changes have been merged into `main`.

### 6.1 Two-game product scope and super-app redesign — PR #8

- Draft PR: [Gapino quality-first super-app redesign](https://github.com/MNaragh/gapino_v2/pull/8), branch `work/gapino-superapp-redesign`.
- Its product scope explicitly restricts the active game catalog to two approved titles: Speed Race and Mystery Case; board games and other legacy games are not to return to the active experience.
- It records development work across the main navigation/discovery experience, offline content, ads, chat, administration and Gapino Gold.
- It documents preliminary infrastructure for public/private chat, OTP and conversation requests, private groups and member management, message read/edit/delete, report/block flows, administration, Gold wallet/transactions, content catalog and ad/service submission.
- These items are described by the PR as code/infrastructure foundations, not production-ready features. Real services and end-to-end testing remain necessary.
- The PR explicitly keeps the default `main` branch untouched and remains Draft; it must not be merged without review and user approval.

### 6.2 Godot/Flutter integration experiment and game improvements — PR #9

- Draft PR: [Prototype Godot 4.8 Android export for Gapino](https://github.com/MNaragh/gapino_v2/pull/9).
- The proposal explores embedding a Godot 4.8 Android export inside the Flutter host as a Fragment, rather than launching a separate Godot Activity. It includes a proposed score callback bridge from Godot to Flutter.
- Mystery Case's Room 13 work includes an investigation room, evidence and suspect interactions, interviews, a case board, contradiction/ambiguity tracking, save/load and duplicate-verdict protection.
- Source-level improvements recorded in the PR include distinct 3D evidence silhouettes, articulated suspect models, evidence placement corrections, landscape layout, structured error reporting, and corrections to Speed Race swipe lane controls and gesture direction.
- The PR records that the score callback is not yet end-to-end verified and that physical-device behavior, lifecycle, navigation, touch and performance remain unverified.
- The PR also sets an architecture decision gate: treat Flutter/Godot embedding as an experiment, not a mandatory decision. If it cannot pass a bounded integration validation, stop the two-runtime embedding attempt and consolidate the two approved games on the existing Flutter 3D runtime, without reducing the agreed gameplay or visual-quality target.
- Keep this PR Draft. Its code changes are not to be treated as a completed build or release.

### 6.3 Android build and diagnostics work on main

- Commit `beba42cfe16f9195bdc16cbc6e4a695dd10e2932` (2026-12-23 10:56 UTC) added `.github/workflows/gapino-diagnostics-report.yml`, intended to collect workflow job/runner/step metadata and artifact inventory into a downloadable Markdown diagnostics report.
- Commit `dbb3405fc9a6bfe7f3029d383fc50a1a28c515e7` (2026-12-23 17:17 UTC) added a small workflow-file change to trigger another Android APK build attempt on `main`.
- The later baseline document commit is separate from application implementation.
- Earlier workflow evidence recorded in PR #9 shows repeated failures before runner startup: jobs with runner ID 0, no runner name, and no executed steps/log artifacts. This prevents a reliable conclusion about source compilation. No successful current APK build is established by these attempts.
- The diagnostics workflow was added to `main`, but a generated downloadable report is not claimed unless a successful run and artifact are observed.

## 7. Validation status and delivery gates

- Current PRs #8 and #9 remain Draft proposals and are not merged into `main`.
- Source changes described in PRs are not equivalent to successful compilation or working gameplay.
- Before release, run Flutter analysis and tests, validate the selected 3D runtime and both games, complete an Android release build, inspect installation and behavior on a physical Android device, and verify performance, memory, heat, controls, lifecycle, navigation and save/resume.
- Real backend dependencies—including production database/server, SMS/OTP, payment gateway and signed callbacks, push notifications, file/image storage, migrations and security review—must be configured and tested before the related features are called production-ready.
- The runner startup issue must be diagnosed separately from source-code defects. Do not repeatedly rerun workflows that fail before any steps execute.

## 8. Implementation and reporting rules

- Treat this baseline as the current source of truth for planning and implementation.
- Do not silently change the agreed count of two games or weaken the genuine-3D requirements.
- Do not claim a feature, build, test, backend integration, or release is complete unless it has actually been implemented and verified.
- Keep the repository public as explicitly reconfirmed by the user on 2026-12-30; do not change visibility, merge pull requests, or make other consequential repository changes without the user's approval.
- The user will later provide the original roadmap prepared using another email/account. At that point, compare it with this baseline and prepare a consolidated roadmap. Do not assume missing details before receiving it.

---
Updated on 2026-12-23 to include repository activity observed during the latest 12-hour review.


## 9. Latest user correction — 2026-12-29

This section supersedes conflicting game-selection and release instructions earlier in this document:
- The two currently approved games are **Mind Room (اتاق ذهن)** and **Brain Arena (نبرد نخبگان)**. Keep these two; do not replace them with Speed Race or Mystery Case.
- Version-one scope remains Gold/payment, chat, stories, advertisements, and these two games. Live streaming and heavy capabilities remain deferred.
- The user has not requested an APK or public release at this stage. Do not generate or distribute an APK until explicitly requested.
- Execute the work in six parallel streams as defined in `docs/six_axis_execution_plan.md`.
- This correction changes product scope only; it does not authorize production payment changes, security-policy changes, owner binding, admin enrollment, or edits to live user data.


## 10. User authorization update — 2026-12-30

- The user explicitly instructed that the repository must remain **public**. This supersedes the earlier private-repository instruction in this document.
- The user authorized the other independent changes to proceed. As a low-risk database hardening change, RLS was enabled on `private.advertisement_moderation_audit` and `private.advertisement_campaign_event_dedup`; both settings were verified as enabled. Existing grants and function permissions were not broadened.
- This authorization does not approve merging to `main`, publishing an APK, changing payment provider credentials/mode, changing live prices or coin package values, or binding/enrolling owner/admin accounts.


## 11. Payment gateway authorization — 2026-12-31

- The user selected **Zibal (زیبال)** as Gapino's payment gateway and explicitly authorized implementation changes for the current payment flow.
- The active Supabase project is `Gapino` (`jibcjtvvzkixdcxzpzkm`). New Edge Functions `zibal-checkout` (JWT required) and `zibal-callback` (public callback; server-side verification required) have been deployed. Existing Zarinpal functions remain in place and have not been deleted.
- The active development branch is `work/gapino-six-axis-2026-12-29` in `majidnaraghi7-cloud/Gapino-Transfer-2026`. The app's Gold checkout service and Gold purchase buttons now target Zibal on this branch; `url_launcher` was added to open the hosted payment page externally.
- The checkout function creates an order using server-calculated prices, requests a Zibal `trackId`, saves the provider reference, and returns the Zibal payment URL. The callback calls Zibal's verify endpoint and checks the verified amount against the order before calling the existing idempotent `record_verified_payment` database function. A browser return alone never grants Gold or coins.
- The merchant credential is not stored in Git or the mobile app. The Supabase Edge Function secret `ZIBAL_MERCHANT` must be set after Zibal issues/activates the merchant code. Until that is done, checkout intentionally fails closed with a configuration error. The callback URL defaults to `https://jibcjtvvzkixdcxzpzkm.supabase.co/functions/v1/zibal-callback`; `ZIBAL_CALLBACK_URL` is optional.
- This implementation is not yet a live-payment verification. The merchant secret has not been supplied/configured in this change, no real or test payment has been run, and Flutter dependency resolution/build/device testing has not been completed. Do not claim production readiness until these gates pass.
- This authorization permits implementing the Zibal integration on the current development branch and deploying its Edge Functions. It does not authorize merging to `main`, publishing an APK, changing live Gold/coin/ad prices, or exposing any merchant or Supabase secret.

## 12. Canonical version control rule — updated 2027-01-01

- The latest verified product source has been transferred to `main` at commit `67adc70283dae7f67b742d82be68b5ecdddfb3db`.
- `main` is byte-for-byte/commit-identical to `work/gapino-latest-baseline-sms-prep-2026-12-31` at the time of transfer (GitHub compare status: identical).
- This transfer is source-only. It does not deploy or enable the ASA Auth Send SMS Hook, set credentials, send OTP messages, change live Supabase configuration, or claim SMS delivery is verified.
- A pre-transfer recovery branch, `backup/gapino-main-before-latest-transfer-2027-01-01`, preserves the previous `main` head. The separate active-baseline recovery branch `backup/gapino-active-2027-01-01-800cf10` is also preserved.
- The previous active baseline branch `work/gapino-six-axis-2026-12-29` remains intact. The divergent visual-polish branch `work/gapino-visual-polish-2026-12-31` has not been force-merged or overwritten; its UI changes require a controlled follow-up integration so the transferred ASA code is not lost.
- Future implementation should start from the latest verified `main` head, unless a newer branch is explicitly verified and transferred. Keep backups and use fast-forward-only promotion where possible.
- Do not claim a feature, build, test, backend integration, or release is complete unless it has actually been implemented and verified.
- Keep the repository public. Do not change visibility, delete recovery branches, alter live payment/SMS configuration, or publish an APK without the relevant explicit authorization and validation.
