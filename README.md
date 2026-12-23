# GAPINO — Beyond a Super App

**Android application · Flutter/Dart · Active development**

Gapino is a modular social super-app combining conversations, discovery, games, knowledge challenges, advertisements and services, with a unified account and Gold area.

> **Development status:** This repository is under active development. A successful source analysis or CI step does not mean the product is production-ready. Backend deployment, payment integration, complete messaging, both 3D games and real-device validation remain release gates.

## Product navigation

The approved primary navigation has five destinations:

1. **Home** — personal dashboard and useful shortcuts.
2. **Conversations** — private and group communication.
3. **Discover** — Daily Challenge, the two selected games, and Knowledge.
4. **Ads** — sponsored advertisements and service listings.
5. **Account** — profile, privacy, settings, support and the unified Gapino Gold hub.

Hafez fortune content and Books/Films catalogues are not part of the launch navigation. Their source files are retained for controlled rollback and must not be presented as active launch features.

## Approved games

Only two games are in the active scope:

- **Speed Race** — intended as a full 3D racing game.
- **Mystery Case** — intended as a 3D investigation and deduction game.

The current Flutter Scene code is an experiment, not a finished 3D game. Godot work in `work/gapino-godot-android-spike` is also proof-of-concept until Android export, app hand-off, full gameplay and real-device performance are verified.

## Daily Challenge

- Five daily questions selected from the existing question bank.
- 20 points per correct answer; maximum 100.
- Local completion and streak persistence.
- Current score/streak are device-local and are **not** a trusted global leaderboard.
- Server-side ranking, anti-cheat and cross-device progress are deferred until an authenticated challenge service exists.

## Conversations and backend

The repository contains Flutter client code and PHP backend components. Some chat, group, offline outbox, advertisement and account flows have foundations in place, but the following are still required before public production use:

- Production backend deployment, migrations, monitoring and security review.
- Real SMS/OTP provider configuration and secure authentication.
- Reliable real-time messaging, push notifications, presence, read receipts and media upload.
- Abuse reporting, blocking, moderation and rate limits.
- Two-account integration and Android device testing.

Never enable development OTP codes in production.

## Gold, wallet and payments

Subscription and wallet features are grouped under **Gapino Gold**. Plans and balances must come from the authenticated server. Checkout remains disabled until a real verified payment provider is integrated. Do not use local demo values as proof of purchase or entitlement.

## Ads and services

Advertisements and service listings are grouped under the Ads destination. Public marketplace operation requires moderation, server-side authorization, safe contact flows and clear payment/dispute rules. No real payment should be claimed until a verified gateway is integrated.

## Technology

- Flutter / Dart — Android app shell and interface.
- PHP — backend API components.
- PostgreSQL — planned/used backend data layer; production deployment and migration status must be verified.
- GitHub Actions — analysis, tests and Android build workflow.
- Godot — selected direction for the two full 3D games, pending Android integration gates.

## Build and validation

With Flutter stable, Java 17 and Android SDK installed:

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

The GitHub Actions workflow is the authoritative automated build record. A release APK is not approved merely because analysis passes. Confirm the production API URL, successful tests, release build, uploaded artifact and real Android device behavior.

## Recovery checkpoint

The current working baseline and recovery instructions are maintained here:

- [Working baseline and recovery checkpoint](docs/GAPINO_WORKING_BASELINE_2026-12-24.md)
- [Product audit and acceptance criteria](docs/GAPINO_SUPERAPP_PRODUCT_AUDIT.md)
- [Draft implementation PR #1](https://github.com/majidnaraghi7-cloud/Gapino-Transfer-2026/pull/1)

Working branch: `work/gapino-superapp-redesign`

Do not force-push, rewrite the recovery commit or merge the draft PR before the required quality and release gates pass.

## Creator

**Majid Naraghizadeh**

---

Gapino — Connect, Discover, Play.
