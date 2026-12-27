
🎮 GAPINO

Connect • Play • Challenge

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

Gapino includes a collection of standalone games designed to provide an enjoyable and challenging experience.

Current planned and established game categories:

- General Knowledge (Danestaniha)
- Tic-Tac-Toe
- Word Guessing
- Visual Memory
- Rock Paper Scissors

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

flutter analyze

Prepare Android Platform

If Android platform files are missing:

flutter create --platforms=android --org com.gapino --project-name app .

Build Release APK

The production Android application ID is `com.gapino.app`. Keep this identifier unchanged for all future updates.

A publishable release also requires a privately stored Android signing keystore and its credentials. Never commit the keystore or passwords to this repository. The current workflow does not yet configure production signing.

flutter build apk --release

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
- [ ] Expand knowledge database to 500 questions.
- [ ] Improve game complexity and replayability.
- [ ] Complete messaging integration.
- [ ] Verify offline functionality.
- [ ] Complete Android release testing.
- [ ] Publish stable APK.

👨‍💻 Creator

Designed and Developed by

Majid Naraghizadeh

Gapino – A new experience in communication, knowledge and entertainment.

---

Project: Gapino
Repository: gapino_v2
Version: 0.9.0
Platform: Android
Application ID: `com.gapino.app`
