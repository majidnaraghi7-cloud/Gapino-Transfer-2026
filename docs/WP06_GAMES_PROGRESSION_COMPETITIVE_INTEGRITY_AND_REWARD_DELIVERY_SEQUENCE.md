# Gapino — WP-06 Games, Progression, Competitive Integrity and Reward Delivery Sequence

Date: 2026-12-26
Branch: `design/no-ci-completion`
Status: documentation-only delivery plan. No source, question bank, player record, database or competitive service is changed or activated.

## 1. Purpose and fixed boundaries

This plan turns the existing game reviews into an ordered delivery sequence for Mind Room, Brain Arena, knowledge content, progression, checkpoints, leaderboards and future online competition.

The current owner hold remains active: no tests, Flutter analysis, app execution, PHP/Composer commands, SQL, database migrations, workflow dispatch, APK/AAB build, deployment or store submission.

Preserve the current approved navigation positions, including Messaging and YOU & ME. This plan does not move or rename any destination.

## 2. Current evidence and limitations

Read-only reviews of `lib/main.dart` and `lib/games/mind_arena.dart` record:

- Mind Room and Brain Arena progress, checkpoints, unlock state and question history are device-local SharedPreferences data; no authenticated server synchronization is established in those paths.
- Per-game progress is stored separately, but cross-device continuity and account isolation are not provided by the inspected local model.
- `recordGame` accepts unbounded/inconsistent metrics at its public boundary; it needs domain validation before persistence.
- `GameScore.add` can award at least one Gold for zero or negative points due to its minimum-one calculation. The currently inspected game widgets submit non-negative values, so this is a defensive-boundary defect, not proof of an ordinary-play exploit.
- Global “best score” currently tracks cumulative total rather than best single-session score; global “games played” increments at inconsistent reward-event granularities.
- A legacy stage unlock helper writes local keys but has no established call site; visible stage derivation uses completed-round milestones.
- Checkpoint data is written across several independent preference keys without checking each boolean write result; a partial record can be restored with defaulted fields.
- Authored Mind Room bank structure was reviewed as 80 items per bank, 8 per stage, four distinct options and valid answer indices. This is a structural check, not independent fact-checking of every answer.
- A reviewed sequence-question explanation contradicts its arithmetic; an endless percentage generator can truncate fractional increases; a comeback bonus label appears twice.
- The generator's scaling input is clamped, so some difficulty parameters stop scaling after approximately stage 35.
- The reviewed code includes legacy mini-game classes, but their visible navigation reachability was not established.
- The current Brain Arena opponent is local/simulated; online multiplayer and server-validated competitive rankings are not established.
- Current game rewards and Gold are local and must not be treated as server-confirmed financial value.

These are source observations, not proof of a deployed game backend.

## 3. Product and progression semantics

Define separate records and UI labels for:

1. **Practice session:** offline or local play; may be saved locally and later synchronized as non-competitive history if approved.
2. **Competitive session:** server-created/authorized session with mode, ruleset, version, expiry and participant eligibility.
3. **Raw performance:** bounded round statistics such as correct answers, question count, duration and streak.
4. **Score:** mode-specific deterministic score for a single session.
5. **Cumulative points:** sum of accepted session scores; never label this “best record.”
6. **Best session score:** maximum accepted single-session score.
7. **Completed sessions:** count of unique completed session IDs, not reward events or correct answers.
8. **XP/level:** progression metric, separate from spendable currency.
9. **Gold:** financial/virtual wallet value governed by WP-05; never calculated or minted solely by the client.
10. **Unlocks/checkpoints:** progression entitlements with explicit source and recovery semantics.
11. **Badges/achievements:** criteria refer to one named metric and a versioned rule.

Practice remains available without purchases or network. Competitive access, ranking and valuable rewards require server authority and cannot be simulated as online.

## 4. Entry gates

### G0 — Identity and account isolation
- WP-00/WP-01 session and canonical account identity gates accepted.
- Game records are scoped to a stable server-derived account ID.
- Account switching invalidates stale requests, queued writes and cached competitive state.
- PHP and Supabase credentials remain distinct.

### G1 — Game rules and content quality
- Approved list of active games/modes and legacy routes.
- Versioned score formula, stage milestones, difficulty curve and tie-break rules.
- Question bank ownership, editorial review, language/locale, source and correction workflow.
- Accessible timing, reduced motion and non-punitive offline behavior.

### G2 — Competitive authority
- Server creates sessions and validates mode/ruleset/version/participants.
- Server validates submitted event IDs, bounded statistics, eligibility and replay uniqueness.
- Leaderboard windows, ranking visibility, moderation, appeals and season reset rules approved.
- No client-reported score or local preference can directly change a competitive rank.

### G3 — Rewards and economy
- WP-05 selects a canonical ledger authority before any Gold/reward implementation.
- Score, XP, badges, unlocks and Gold are distinct.
- Reward definitions, caps, eligibility and expiry are versioned.
- Offline practice cannot mint spendable Gold or competitive rewards.

### G4 — Recovery and operations
- Checkpoint schema/version, backup/restore and corruption recovery are defined.
- Staff tools are scoped and audited.
- Fraud review avoids automatic punishment based only on network instability or accessibility patterns.

## 5. File-by-file delivery sequence (future authorized implementation)

Exact file names and current content must be fetched again before any source edit. New modules below are proposed, not existing files.

| Order | File / area | Future responsibility | Stop condition |
|---|---|---|---|
| 1 | `docs/WP00_CANONICAL_DATA_OWNERSHIP_MATRIX.md` and WP-00 identity record | Assign one owner for competitive session/progress data and resolve identity mapping | No server write until owner is approved |
| 2 | `lib/games/mind_arena.dart` | Question model, bank/version, generator correctness, round result contract and local practice | Do not change until source hold is lifted |
| 3 | `lib/main.dart` game/progress services | Separate session completion, score, cumulative points, best session, XP and Gold | No UI label may keep ambiguous semantics |
| 4 | New Flutter game domain models/repositories | Typed practice/competitive session, progress, checkpoint and leaderboard DTOs | No direct screen-to-network coupling |
| 5 | `backend/public/index.php` and shared middleware | Authenticated game route boundary, session/eligibility and rate limits | Depends on WP-01 |
| 6 | PHP game session/progress service (new after tree review) | Create/join/start/complete session, validate event and idempotent result | No client score accepted as authority |
| 7 | `backend/database/schema.sql` plus separate migration proposal | Conceptual schema for definitions, sessions, participants, results, progress and seasons | No SQL or migration without separate authorization |
| 8 | Reward integration service | Emit approved reward event to WP-05 canonical ledger | Block while ledger authority unresolved |
| 9 | Flutter `ApiService` | Typed game endpoints, pagination and stable error mapping | One transport and verified session only |
| 10 | Existing game screens and progression UI | Honest local/online/pending/synced states; accessible results | No claim of online opponent if simulated |
| 11 | Leaderboard/season and moderation operations | Privacy-aware ranks, reports, appeals, anti-abuse review | Staff RBAC and audit required |
| 12 | Release evidence register | Editorial, integrity, recovery, accessibility and performance evidence | No gate passed without recorded evidence |

## 6. Local practice and synchronization model

Local practice is first-class and should work offline. Store:
- local practice session ID (UUID);
- game/mode and content/ruleset version;
- start/end timestamps and bounded local statistics;
- completion status and local checkpoint reference;
- synchronization status: local-only, pending, accepted, rejected or needs-review.

Rules:
- Local practice may update local progress, but its values are clearly identified as device-local until a future server accepts them.
- No offline event awards spendable Gold or affects public competitive ranking.
- Reconnection may submit eligible history for archival/progression review, but must not silently convert old practice into a competitive match.
- Pending records are account-scoped and must not cross account changes.
- Retry uses the same event/idempotency key; a timeout is an unknown outcome, not proof of rejection.
- Server response, not client optimism, determines accepted/synchronized status.
- Conflict resolution is explicit and versioned; do not overwrite a newer server checkpoint with stale local state.

## 7. Competitive session lifecycle

Proposed lifecycle:

`created → eligible → ready → active → submitted → validating → accepted/rejected/needs_review → finalized`

The server:
- creates a unique session ID and participant roster;
- binds mode, ruleset, content version, question-selection policy, score formula and time window;
- validates participant eligibility, account status and restrictions;
- supplies a bounded challenge or signed session context;
- enforces one completion per participant/session;
- validates event shape, score bounds, question IDs, answer counts, time bounds and replay status;
- stores accepted results immutably with a versioned calculation;
- updates ranking projections asynchronously/idempotently;
- sends a result receipt that the client can reconcile after reconnect.

Do not rely on client clocks, hidden client answer keys, local random seeds or client-only timers as proof of fairness. The exact anti-cheat method must be proportionate to the game and privacy-minimizing; do not collect unrelated device data or claim that a client signature makes an untrusted client authoritative.

## 8. Score and achievement rules

- Define a distinct score function per game/mode/version.
- Validate `0 <= correctAnswers <= totalQuestions`, non-negative streaks, allowed duration and mode-specific bounds.
- Reject impossible combinations and unknown question/session IDs.
- Distinguish total points, best single-session score, completed sessions and reward events in both storage and UI.
- Count a completed session exactly once using a stable completion ID.
- Achievement criteria explicitly identify the metric and version; migrations must not silently reinterpret old counters.
- Define tie-break rules before public rankings (for example score, then approved secondary metric, then deterministic timestamp policy).
- Never let client-submitted Gold amount or reward multiplier enter score validation.
- If a session is invalid, preserve an explainable rejection reason and appeal/review path without exposing sensitive fraud signals.

## 9. Question bank and endless generator quality

### Editorial pipeline
Each authored question has:
- stable question ID and bank/version;
- language and topic/difficulty labels;
- prompt, options and correct answer;
- explanation with independently checked working;
- provenance/source and review status;
- last-reviewed version and correction history.

Review all authored questions for correctness, ambiguity, locale and duplicate meaning. Structural validity (option count/index) is necessary but not sufficient. Flag disputed or time-sensitive facts for re-review. Keep a versioned correction log.

### Generator invariants
- Generate only mathematically exact questions or use explicit decimal/rational formatting.
- Ensure generated answer and explanation use the same arithmetic and rounding rule.
- Enforce unique options and exactly one correct option.
- Bound numeric magnitudes and prevent overflow.
- Keep difficulty parameters progressing beyond the current clamp rather than silently flattening at later stages.
- Store stable question IDs/seed metadata for reproducible review without exposing answer keys to competitive clients.
- Provide deterministic fixtures for future tests once testing is authorized.

### Known static corrections to queue
1. Correct the sequence explanation to say “double, then add 2” consistently with its worked solution.
2. Prevent percentage generator truncation or use exact decimal-safe arithmetic.
3. Remove the duplicated comeback bonus label.
4. Review the post-stage-35 difficulty scaling design.
5. Independently fact-check all remaining authored answer keys and explanations.
6. Replace prompt-text repetition history with stable, versioned question IDs.

No content has been edited under this plan.

## 10. Checkpoints, unlocks and recovery

- Use one versioned checkpoint document per game/profile rather than unrelated partial keys.
- Include schema version, account scope, game/mode, completed-session count, stage, checkpoint payload, update version and integrity metadata.
- Validate required fields and numeric invariants before accepting a restored checkpoint.
- Write atomically where supported; publish in-memory state only after persistence reports success.
- A partial/corrupt record must be quarantined or recovered from the last valid snapshot, not completed with silent zero defaults.
- Unlock rules are explicit, free unless separately approved, and derived from one progression model.
- Retire the unused local `unlockStage` helper or integrate it only after confirming the product's intended unlock model; do not create a second conflicting source of truth.
- On cross-device conflict, compare server version/revision and present a safe merge/restore path; never let stale data erase accepted progress.
- Checkpoint corruption should not destroy the whole account or unrelated game progress.

## 11. Leaderboards, seasons and privacy

- Leaderboards are server-derived from accepted competitive results only.
- Provide clear scope: friends, group, regional/global or season; default to the least public scope approved by the owner.
- Respect profile discoverability, block, account restrictions and moderation outcomes.
- Avoid exposing phone numbers, private profile fields, precise location or private match metadata.
- Support display-name changes without changing immutable account identity.
- Define season start/end, reset, archival, ties, late submissions and appeals.
- Do not rank local practice as competitive.
- Provide opt-out or private participation where product policy permits.
- Do not expose hidden anti-abuse signals or private review notes.

## 12. Rewards and WP-05 boundary

Game score is not currency. XP is not currency. A badge is not currency.

- Practice rewards may be non-financial local recognition only, if approved.
- Any spendable Gold or purchased entitlement is issued only by WP-05's selected canonical ledger owner.
- A competitive reward requires an accepted server session, eligibility, cap check and unique reward event.
- Reward grant and claim are idempotent; client callback never mints Gold.
- If the wallet authority is unresolved, competitive Gold rewards remain disabled.
- Ads, purchases and subscriptions must not buy score, rank or unfair competitive advantage.

## 13. Proposed API surface (not implemented)

Illustrative routes, to be reconciled with the WP-00 endpoint registry:

- `GET /v1/games` — active game/mode definitions and versions.
- `GET /v1/games/{gameId}/content` — approved public bank metadata or practice content where appropriate.
- `POST /v1/game-sessions` — create an eligible competitive session.
- `POST /v1/game-sessions/{id}/join` — join if eligible and capacity allows.
- `GET /v1/game-sessions/{id}` — participant-scoped state.
- `POST /v1/game-sessions/{id}/complete` — submit one idempotent result event.
- `GET /v1/game-sessions/{id}/result` — reconcile final accepted/rejected state.
- `GET /v1/game-progress` — account-scoped server progression.
- `GET /v1/game-progress/{gameId}/checkpoint` — current versioned checkpoint.
- `POST /v1/game-progress/{gameId}/checkpoint` — submit allowed checkpoint update.
- `GET /v1/leaderboards/{scope}` — privacy-filtered, cursor-paginated ranking.
- `GET /v1/seasons/current` — current season rules and dates.
- `POST /v1/game-rewards/claims` — request claim from a server-accepted event.

These routes are proposals, not existing or deployed endpoints. Each mutation derives actor from the verified session, checks ownership/eligibility, validates bounded payloads, uses idempotency, rate-limits abuse and returns stable error envelopes. Public content and private answer keys must be separated; competitive clients must not receive secret answer material before the relevant challenge closes.

## 14. Conceptual data model (not executable SQL)

Potential logical entities:
- `game_definitions`, `game_modes`, `game_ruleset_versions`;
- `question_banks`, `questions`, `question_revisions`, `question_reviews`;
- `game_sessions`, `game_session_participants`, `game_session_events`, `game_results`;
- `game_progress`, `game_checkpoints`, `game_unlocks`;
- `leaderboard_seasons`, `leaderboard_entries`;
- `game_reward_definitions`, `game_reward_events`, `game_reward_claims`;
- `game_audit_events`.

Before DDL, inspect existing schema and any Supabase objects, keys, grants/RLS and identity mapping. Do not duplicate names or assume the PHP user ID maps to Supabase Auth. This is a logical model only.

## 15. Required later acceptance evidence (not performed)

After separate explicit authorization:
- offline practice works without network and clearly labels local-only state;
- local practice cannot mint spendable Gold or alter public ranking;
- account switch cannot leak progress, checkpoints or pending events;
- session completion is counted exactly once;
- invalid bounds, inconsistent statistics, duplicate IDs and replayed submissions are rejected;
- server result is deterministic for the versioned ruleset;
- best-session score and cumulative points are distinct and correctly labelled;
- generated questions have exact arithmetic, unique options and matching explanations;
- authored question answer keys and explanations pass independent editorial review;
- checkpoints reject partial/corrupt records and recover from a valid version;
- stale local checkpoints cannot overwrite newer accepted server progress;
- competitive ranking includes only accepted eligible sessions;
- block, privacy, suspension and moderation rules apply to leaderboards;
- reward claims are idempotent and only WP-05 authority can issue Gold;
- accessibility and reduced-motion behavior remain available;
- existing Messaging and YOU & ME navigation placements remain unchanged.

These are acceptance criteria only. None is marked passed and no tests have been run.

## 16. Stop/go checklist

- [ ] WP-00/WP-01 identity and account-isolation gates accepted.
- [ ] WP-05 ledger owner selected before valuable rewards.
- [ ] Active games, legacy routes and mode scope approved.
- [ ] Score semantics, formulas, caps and session counting approved.
- [ ] Question editorial review and versioning process approved.
- [ ] Local checkpoint format and recovery policy approved.
- [ ] Competitive session, leaderboard, privacy and appeal rules approved.
- [ ] Staff moderation and audit capabilities approved.
- [ ] Source changes separately authorized.
- [ ] Tests, analysis, execution and build each separately authorized later.

If any item is unresolved, keep competitive ranking and valuable rewards disabled; continue documentation/review only.

## 17. Source documents reconciled

- `docs/GAME_UNLOCK_AND_CHECKPOINT_RECOVERY_REVIEW.md`
- `docs/GAME_PROGRESS_AND_REWARD_STATIC_REVIEW.md`
- `docs/GAME_SCORE_SEMANTICS_AND_LEGACY_ROUTES_REVIEW.md`
- `docs/GAME_QUESTION_CONTENT_AND_GENERATOR_REVIEW.md`
- `docs/WP00_CANONICAL_DATA_OWNERSHIP_MATRIX.md`
- `docs/WP00_API_ENDPOINT_REGISTRY_AND_COMPATIBILITY_MAP.md`
- `docs/WP05_GOLD_WALLET_STORE_PURCHASES_REWARDS_AND_ADVERTISING_DELIVERY_SEQUENCE.md`
- `docs/RELEASE_CANDIDATE_EVIDENCE_REGISTER_AND_GO_NO_GO_GOVERNANCE.md`

## 18. Explicit non-actions

Documentation-only. No Flutter/PHP source, game screen, question bank, asset, dependency, Android configuration, database schema/data, migration, Auth, RLS, Storage, Realtime, game session, player record, score, checkpoint, unlock, reward, leaderboard, provider, secret, workflow or production setting was changed. No tests, Flutter analysis, app execution, PHP/Composer command, SQL operation, workflow dispatch, APK/AAB build, deployment or store submission was performed. The user's hold remains active; `main` remains untouched.
