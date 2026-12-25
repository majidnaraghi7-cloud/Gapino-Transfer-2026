
🎮 GAPINO

گپینو؛ یک هویت تازه

GAPINO — A New Identity

Gapino – Premium Social & Gaming Experience

"Version" (https://img.shields.io/badge/Version-0.9.0-blue)
"Platform" (https://img.shields.io/badge/Platform-Android-green)
"Framework" (https://img.shields.io/badge/Framework-Flutter-02569B)
"Status" (https://img.shields.io/badge/Development-Active-orange)

---

🌟 About Gapino

Gapino is a modern social and entertainment application designed to combine communication, interactive games, knowledge challenges, and an engaging user experience in one platform.

The application focuses on a premium visual identity, intuitive navigation, and a growing collection of entertaining and intellectual activities.

✨ Main Features

🎨 Premium User Interface

- Modern and premium visual design.
- Clean and intuitive navigation.
- Consistent visual identity.
- Responsive layouts for Android devices.
- Custom Gapino branding and application icon.

🎯 Games & Entertainment

The active game scope is limited to two offline-first intellectual games:

- **Mind Room (اتاق ذهن):** logic, patterns, deduction, probability and sequence-memory practice, including an untimed memory option.
- **Brain Arena (نبرد نخبگان):** multi-skill question rounds, a timed duel and a locally simulated practice opponent.

Each game has 10 authored stages with 8 questions per stage (80 questions per game). A parameterized endless path follows stage 10. Progress and records are stored locally and separately for each game. Brain Arena's opponent is simulated on-device; there is no real online multiplayer or online ranking service.

Stage entry and replays are free. Coins are not required to unlock game stages, and paid advantages or paid random loot boxes are not part of this design.

🧠 Knowledge Challenge

The knowledge section is designed to include an expanded question bank of 500 questions, with challenging and varied topics.

The goal is to provide:

- More diverse questions.
- Different difficulty levels.
- Intellectual challenges.
- Improved replayability.

💬 Communication

Gapino's communication features are designed to support social interaction.

The project includes development work around:

- Messaging interface.
- Online communication architecture.
- Offline functionality where supported by the implemented components.

Online messaging requires a functioning backend and network connection.

🛠 Technology Stack

- Flutter
- Dart
- Android
- GitHub
- GitHub Actions
- Backend integration

📁 Project Structure

gapino_v2/
│
├── assets/
│   └── Images and application resources
│
├── backend/
│   └── Backend components
│
├── lib/
│   └── Application source code
│
├── .github/
│   └── workflows/
│       └── Android build automation
│
├── pubspec.yaml
└── README.md

🚀 Build Instructions

Requirements

- Flutter SDK (Stable)
- Dart SDK
- Java JDK 17
- Android SDK

Install Dependencies

flutter pub get

Analyze Project

Do not run project analysis, tests, app execution, or Android builds until the project owner explicitly authorizes the final verification phase.

Prepare Android Platform

If Android platform files are missing:

flutter create --platforms=android --project-name gapino .

Build Release APK

This step is deferred. Do not execute it until the project owner explicitly lifts the current hold on builds.

The generated APK is normally located at:

build/app/outputs/flutter-apk/app-release.apk

🔄 Automated Build

The project uses GitHub Actions to support automated Android builds.

The intended workflow:

1. Extract Gapino Project.
2. Prepare Flutter environment.
3. Install dependencies.
4. Analyze the source code.
5. Build Android APK.
6. Publish APK as a workflow artifact.

📌 Development Roadmap

- [x] Establish Flutter project structure.
- [x] Create core application resources.
- [x] Develop initial game modules.
- [x] Build the knowledge challenge bank with 526 entries: 46 fixed topic questions and 480 generated mental-arithmetic questions.
- [ ] Expand the curated topic-question collection; the current 526-entry total should not be mistaken for 500 diverse general-knowledge questions.
- [x] Add 160 logic-and-reasoning questions across 10 stages (16 per stage), shared by the Mind Room and Elite Battle round modes; each round selects 8 questions.
- [x] Add an endless generated-question path after stage 10.
- [ ] Complete anti-repeat history, stage-specific checkpoint summaries and remaining advanced-round mechanics.
- [ ] Complete messaging integration.
- [ ] Verify offline functionality.
- [ ] Complete Android release testing after the user authorizes the final QA phase.
- [ ] Publish stable APK.

👨‍💻 Creator

Designed and Developed by

Majid Naraghizadeh

گپینو؛ یک هویت تازه

---

Project: Gapino
Repository: gapino_v2
Version: 0.9.0
Platform: Android
