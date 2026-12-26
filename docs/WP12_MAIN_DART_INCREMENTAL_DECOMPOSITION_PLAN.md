# Gapino — WP-12 Incremental Decomposition Plan for lib/main.dart

Date: 2026-12-26
Branch: `design/no-ci-completion`
Status: documentation-only static structure and migration plan. No source changes authorized or performed.

## 1. Objective and constraints

The current `lib/main.dart` is a 3,736-line application library containing app bootstrap, theme and transition behavior, game progress/score state, home/navigation, dashboard/discovery, achievements, multiple game screens, knowledge questions, advertising, messaging, Gold/rewards, settings, themes and profile UI.

WP-12 defines a low-risk path to reduce file size without changing user-visible behavior, route placement, persistence keys, business rules or backend ownership. It is a sequencing blueprint, not a refactor implementation.

Non-negotiable constraints:
- Keep `main` untouched and work only on `design/no-ci-completion`.
- Preserve all approved navigation roles, including the existing Messaging and YOU & ME locations.
- Do not silently change the current visual identity, theme defaults, animation behavior or creator attribution.
- Preserve SharedPreferences keys and serialized formats until a separately approved migration.
- Do not claim a new module is integrated until source changes and later authorized verification prove it.
- No tests, Flutter analysis, app execution, PHP/Composer, SQL, database mutation, workflow dispatch, APK/AAB build, deployment or store submission under the active hold.

## 2. Fresh static baseline

The current branch snapshot was freshly retrieved for this plan.

| Item | Evidence |
|---|---|
| `lib/main.dart` | 3,736 lines; SHA `b6c1fdc7c77aa4d29f4c82dfc4b240d786eed109` |
| Imports | 9 import declarations, including Flutter, SharedPreferences, `games/mind_arena.dart`, `features/you_and_me_page.dart`, and `widgets/gapino_visual_background.dart` |
| Top-level entry | `main()` at line 12 |
| Shared backdrop helper | `_gapinoBackdrop` at line 28 |
| App/theme | `GapinoTheme` line 34; `GapinoPageTransitionsBuilder` line 44; `GapinoApp` line 74 |
| Progress/score | `GameCheckpoint` line 159; `GameProgress` line 179; `GameScore` line 202 |
| Home/navigation | `HomePage` line 638; `_HomePageState` line 644 |
| Common UI | `PageTitle` line 831; `PremiumCard` line 888; `GapinoBrandMark` line 933 |
| Home/social discovery | `Dashboard` line 997; `DiscoveryPage` line 1115 |
| Achievements/games | `AchievementsPage` line 1238; `GamesPage` line 1329; `GamePage` line 1406 |
| Knowledge game | `QuizQuestion` line 1696; `QuestionBank` line 1705; `KnowledgePage` line 1847 |
| Advertising | `AdCenterPage` line 2021 |
| Messaging | `MessagesPage` line 2243 |
| Gold/rewards | `GoldRewardsPage` line 2627 |
| Settings/themes/profile | `SettingsPage` line 3075; `ThemesPage` line 3219; `ProfilePage` line 3362 |

Line numbers are only valid for the recorded SHA and will change after edits. Private state classes and helper methods are part of the same Dart library today.

## 3. Critical Dart language constraint: library privacy

Most widget state classes and helper symbols use a leading underscore (for example `_HomePageState`, `_MessagesPageState`, `_ProfilePageState`). In Dart, underscore-prefixed declarations are library-private, not merely file-private.

A naïve move into independently imported Dart files will break references to those private declarations. A safe staged plan therefore has two distinct strategies:

**Strategy A — first extraction: same-library `part` files.**
- Keep `main.dart` as the library root with its imports.
- Add explicit `part '...';` directives for extracted files.
- Each extracted file declares `part of` the root library.
- Private symbols remain visible across the part files.
- Part files must not add their own imports; all required imports remain in the root library.
- This is a mechanical file-boundary change, not the desired final architecture.

**Strategy B — later modularization: independent feature libraries.**
- Only after a part-based extraction is stable and approved, move a feature into a normal Dart library.
- Define explicit public widgets, models, repositories and interfaces.
- Replace cross-file private access with deliberate public APIs or colocated private helpers.
- Give each library its own minimal imports.
- Avoid exposing internal state classes or storage details as public API.

Do not mix both strategies in one change batch. Do not convert private names to public merely to make a mechanical extraction compile.

## 4. Proposed target structure

These are proposed paths only; their existence is not asserted.

### Stage A — part-based extraction candidates

```text
lib/
  main.dart                         # bootstrap, imports, part declarations, app composition
  app/
    gapino_theme.part.dart          # theme constants, transition builder, app root
    game_progress.part.dart         # checkpoint, progress and score types
    home_navigation.part.dart       # HomePage and its private state
    shared_components.part.dart    # page title, premium card, brand mark
    dashboard_discovery.part.dart  # dashboard and discovery
    achievements.part.dart         # achievement model and page
    games_catalog.part.dart        # GamesPage and GamePage
    knowledge_game.part.dart       # question model/bank and knowledge page
    advertising.part.dart          # AdCenterPage
    messaging.part.dart            # MessagesPage and its private state
    gold_rewards.part.dart         # cosmetics, benefits, Gold/reward page
    settings.part.dart             # settings page and private state
    themes.part.dart               # themes page and private state
    profile.part.dart              # profile page and private state
```

All files above are candidates, not committed files. Names can be adjusted after a symbol-ownership review.

### Stage B — eventual independent libraries

```text
lib/
  app/
    gapino_app.dart
    app_theme.dart
    app_routes.dart
  core/
    design_system/
    persistence/
    session/
  features/
    home/
    discovery/
    achievements/
    games/
      catalog/
      knowledge/
      progress/
    messaging/
    gold/
    advertising/
    settings/
    themes/
    profile/
  shared/
    widgets/
```

Stage B must follow explicit API/data ownership gates in WP00–WP10. It must not be used to relocate or redesign Messaging or YOU & ME navigation.

## 5. Extraction order and package boundaries

| Order | Candidate unit | Depends on / must coordinate with | Boundary and safety rule |
|---:|---|---|---|
| 0 | Bootstrap and imports | Entire current library | Keep `main()`, theme initialization, motion preference initialization and `runApp` behavior unchanged. |
| 1 | Theme and app root | Shared color constants, motion builder, backdrop | Preserve default accent, theme keys, transition behavior and background layering. |
| 2 | Progress/score models | Games and reward semantics | Move types only; preserve field names, defaults, storage formats and score meanings. |
| 3 | Shared UI components | Theme and design tokens | Move common widgets without changing styling or accessibility behavior. |
| 4 | Home/navigation | App root and existing pages | Keep route destinations and navigation labels/locations unchanged. |
| 5 | Dashboard/discovery | Home composition and social privacy contracts | Do not convert sample/local data into claims of server-backed discovery. |
| 6 | Achievements and game catalogue | Progress models | Preserve unlock rules and current route behavior. |
| 7 | Knowledge game | Question bank, game state | Preserve content and answer semantics; editorial review is a separate task. |
| 8 | Advertising | Consent and monetization contracts | Do not activate ads, tracking, campaigns or purchases. |
| 9 | Messaging | Session/API and WP02 gates | Keep MessagesPage in its approved location; no backend wiring implied by file movement. |
| 10 | Gold/rewards | WP05 canonical ledger and purchase gates | Preserve local UI/state as-is; do not imply wallet integration. |
| 11 | Settings/themes | Theme and accessibility contracts | Preserve settings keys and reduced-motion behavior. |
| 12 | Profile | WP03 profile/privacy contract | Preserve existing profile route and distinguish local state from server authority. |

The order is a proposed sequence, not a statement that all prerequisites have been met. Any feature with an unresolved ownership or security gate stays local/inactive until approval.

## 6. Per-extraction change protocol

For each unit, use a separate small commit:
1. Re-fetch `main.dart` and every directly affected file; record SHAs.
2. Enumerate declarations, private helpers, constants, storage keys, route names and cross-unit references.
3. Choose exactly one extraction strategy (part-based or independent library).
4. Move one cohesive unit only; do not simultaneously redesign UI or behavior.
5. Update only the required part declarations/imports or explicit public interfaces.
6. Re-fetch every changed file and inspect the complete diff.
7. Record moved symbols, unchanged contracts, expected consumers, rollback commit and any unresolved dependency.
8. Do not merge unrelated formatting, naming, state-management or dependency changes into the extraction.
9. Only after the owner separately lifts the execution hold may the authorized verification plan be scheduled.

## 7. Collision and rollback rules

- One writer for `main.dart` at a time.
- Do not run parallel workstreams that move symbols from the same source file.
- Do not edit `pubspec.yaml` for a pure file extraction.
- Do not change SharedPreferences keys, serialization, default values or account scoping during extraction.
- Do not alter navigation or screen order while moving widget declarations.
- Do not combine extraction with API, database, session, reward, media or provider integration.
- If a part extraction creates broad imports or excessive coupling, stop at the part boundary and design a separate public interface before Stage B.
- Roll back the isolated extraction commit rather than applying a broad revert that could erase later independent work.
- Reconcile branch state before every subsequent commit; do not overwrite another writer's changes.

## 8. Acceptance criteria for a future authorized implementation

A future implementation can be considered structurally complete only when:
- Each extracted declaration has one authoritative owner.
- No duplicate classes, helpers, constants or persistence keys remain.
- The import/part graph has no accidental cycle or duplicate ownership.
- Private symbols remain private unless a reviewed public contract requires otherwise.
- Navigation destinations and existing Messaging/YOU & ME placement are unchanged.
- Theme defaults, visual background, motion preference and reduced-motion semantics are preserved.
- Game score/progress and Gold state semantics are unchanged by pure extraction.
- API/session/data ownership boundaries remain unchanged.
- The full diff is reviewed and rollback is documented.
- Separate owner-approved verification provides evidence; static extraction alone does not pass runtime gates.

## 9. Decisions deliberately left open

- Whether Stage A should extract every candidate or stop after app root, progress models and shared components.
- Whether the final independent-library structure should use feature-first folders or retain current feature paths.
- Whether a later state-management migration is needed; it is explicitly out of scope for this decomposition plan.
- Whether any screen should be redesigned; this plan makes no visual redesign decisions.
- Which exact verification commands/device matrix will be authorized after the hold is lifted.

Recommended default: Stage A in small commits, beginning with theme/app root and pure progress models, followed by shared components. Reassess coupling before extracting navigation and feature screens.

## 10. Explicit non-actions

This document is documentation only. No Flutter/PHP source, asset, dependency, Android configuration, database schema/data, migration, Auth, RLS, Storage, Realtime, provider, secret, account, message, wallet, score, notification, media object, workflow or production setting was changed. No tests, Flutter analysis, app execution, PHP/Composer command, SQL operation, profiling, workflow dispatch, APK/AAB build, deployment or store submission was performed. No release gate is marked passed. The owner's hold remains active; `main` remains untouched.
