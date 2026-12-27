# 🎮 GAPINO

Connect • Play • Challenge

Gapino – Premium Social & Gaming Experience

![Version](https://img.shields.io/badge/Version-0.9.0-blue)
![Platform](https://img.shields.io/badge/Platform-Android-green)
![Framework](https://img.shields.io/badge/Framework-Flutter-02569B)
![Status](https://img.shields.io/badge/Development-Active-orange)

---

## Current release status

**Gapino is under active development and is not yet a production/store-ready release.** Source code and UI for several Supabase-backed features exist, but production authorization, provider configuration, durable offline delivery, payments, Android release signing, and runtime verification remain open gates. Do not interpret a visible screen or client method as proof that its end-to-end service is operational.

The current GitHub Actions APK workflow is manual-only and intended for an **internal debug-signed APK**. It is not a Bazaar/Myket release workflow and has not been dispatched as part of this status update. No build, test, Flutter analysis, live backend change, deployment, merge or store publication is claimed.

See [Release Readiness](docs/RELEASE_READINESS.md), [Store Release Matrix](docs/STORE_RELEASE_MATRIX.md), and the [Parallel Execution Ledger](docs/GAPINO_PARALLEL_EXECUTION_LEDGER.md) for current blockers and evidence requirements.

---

## About Gapino

Gapino is a social and entertainment application designed to bring communication, interactive games, knowledge challenges, and an engaging user experience together in one platform.

The application is being developed with a premium visual identity, intuitive navigation, and a growing collection of entertainment and intellectual activities.

## Main areas under development

### Premium user interface

- Modern visual design and navigation.
- Consistent Gapino branding.
- Responsive layouts for Android devices.
- Custom application artwork and launcher identity.

### Games and entertainment

The repository contains standalone game modules and UI for several categories, including:

- General knowledge.
- Tic-Tac-Toe.
- Word guessing.
- Visual memory.
- Rock Paper Scissors.

Game coverage, content quality, and the planned 500-question knowledge bank still require product review and release verification.

### Knowledge challenge

The knowledge section is planned to include a larger question bank with varied topics and difficulty levels. The target of 500 questions is a roadmap item, not a claim that the full bank is already complete.

### Communication

Supabase-backed authentication, profile, messaging, notification, report, and media source components are present in the current branch. They remain subject to live schema/RLS reconciliation and authorized runtime verification.

**Reliable offline message delivery, push notifications, complete block/report enforcement, and production-ready private messaging are not currently certified.** Do not rely on these as available production guarantees.

## Technology

- Flutter and Dart.
- Android.
- Supabase client integration.
- GitHub and GitHub Actions.

The repository also contains a legacy PHP backend. Its schema is a separate legacy contract and must not be assumed to match the active Flutter/Supabase data model.

## Project structure

```text
assets/                  Application images and resources
backend/                 Legacy backend components
docs/                    Release, security and implementation contracts
lib/                     Flutter application source
scripts/                 Read-only audit tooling
supabase/                Edge Function source and SQL proposals
.github/workflows/       Manual/internal automation workflows
pubspec.yaml             Flutter package manifest
```

## Android build and release status

- Application ID: `com.gapino.app` (fixed).
- The checked-in workflow is a manual internal debug-signed APK workflow only.
- Android platform/Gradle files and a dependency lockfile are not currently present in the checked branch snapshot; the workflow's generated Android template is not yet a reproducible owner-controlled release configuration.
- No persistent production signing key is configured by the current workflow.
- No signed production APK/AAB or store submission artifact is currently certified.

A store release requires restoration and review of the Android platform project, pinned Flutter/Android toolchain and dependency lock, persistent owner-controlled signing, release CI, tests and device verification, privacy/support disclosures, and separate Bazaar/Myket packaging checks. Never commit keystores, passwords, tokens, or service credentials.

Do not use the internal workflow artifact as a store submission.

## Development roadmap

- [x] Establish Flutter project structure and core application resources.
- [x] Add Supabase Auth and service-layer foundations.
- [x] Add source components for profiles, messaging, wallet, notifications, reports and media.
- [ ] Reconcile the complete live Supabase schema, RLS, grants, RPCs and Storage policies.
- [ ] Complete secure session migration and account lifecycle/recovery.
- [ ] Implement durable offline message outbox and verified server idempotency.
- [ ] Complete block/report/moderation enforcement and staff workflows.
- [ ] Complete wallet/store entitlement and payment verification, or keep purchase features disabled.
- [ ] Complete push delivery and privacy-safe notification token lifecycle, or exclude push claims from launch.
- [ ] Restore reproducible Android release inputs and owner-controlled signing.
- [ ] Run authorized functional, security, performance and device verification.
- [ ] Complete closed testing and store submission preparation.

## Creator

**Designed and Developed by**

**Majid Naraghizadeh**

---

Project: Gapino  
Version: 0.9.0  
Platform: Android  
Application ID: `com.gapino.app`
