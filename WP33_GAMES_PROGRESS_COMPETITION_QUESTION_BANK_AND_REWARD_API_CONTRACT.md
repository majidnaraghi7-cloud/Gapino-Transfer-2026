# Gapino — WP-33 Games, Progression, Competition, Question Bank and Reward API Contract

## 1. Boundary

Reconciles WP-06 and WP-19 with WP-05/WP-32 and WP-27. Existing games and local progress do not prove authenticated synchronization, authoritative competitive play or reward issuance. Design-only.

## 2. Separate game metrics

Never conflate:
- Per-session score.
- Best session score.
- Cumulative practice points.
- Completed sessions.
- XP/level.
- Gold balance/ledger.
- Unlocks, achievements and mission completion.
- Competitive rating/season result.

Each field has a unit, scope, reset rule and authority. Practice may remain offline; online competition and monetized rewards require server authority.

## 3. Proposed API domains

Not existing endpoint claims:
- `GET /v1/games/catalog`
- `GET /v1/me/games/progress`
- `PUT /v1/me/games/{game_id}/practice-checkpoint` (versioned, conflict-aware)
- `POST /v1/competitive/sessions`
- `POST /v1/competitive/sessions/{id}/events`
- `POST /v1/competitive/sessions/{id}/finish`
- `GET /v1/competitive/leaderboards/{season}`
- `GET /v1/me/achievements`
- Mission/XP/Gold reward endpoints only under server-side eligibility and WP-32 ledger control.

## 4. Practice and checkpoint model

Local practice must be usable offline. Checkpoints include schema version, game/rules version, content version, progress state and update version. Merge policy must be explicit; do not blindly take the numerically larger value when it can skip content or duplicate rewards. Server sync is owner-scoped and idempotent. Local corruption must not overwrite newer server state.

## 5. Competitive session authority

Server issues session ID, rules/content version, permitted mode and expiry. Server validates event sequence, allowed transitions, duration bounds, score plausibility and completion. Client-reported final score alone is not authoritative. Disconnect policy and reconnect window must be explicit. Leaderboards exclude invalid, duplicate, suspicious or appealed results according to published rules.

## 6. Question bank quality

Every question has stable ID, language, category, difficulty, version, prompt, answer options, correct answer, explanation, editorial source/reviewer status and retirement state. Validate uniqueness, correct-answer index, localization completeness and factual review. Generator math and scaling invariants must be deterministic and versioned. Structural checks are not a substitute for human fact-checking.

## 7. Progression and rewards

XP and Gold are distinct. XP rules should support healthy engagement, not compulsive pressure. Avoid punitive streak loss, pay-to-win competition and paid random rewards. Competitive reward issuance is server-calculated and WP-32-ledger-backed. Achievement claims are idempotent and versioned.

## 8. File-level delivery order

1. Re-fetch game source and question data.
2. Document semantics and repair content issues only after editorial approval.
3. Separate local practice repository from competitive repository.
4. Version checkpoint schema and safe migration.
5. Implement competitive session API and validation.
6. Implement leaderboard privacy and dispute workflow.
7. Integrate achievement/XP and Gold through canonical owners.
8. Preserve existing Games navigation and offline practice.

## 9. Acceptance evidence — future only

Verify score semantics, checkpoint interruption/recovery, duplicate finish, event sequence tampering, invalid content version, offline practice, account isolation, leaderboard privacy, question editorial approval and reward ledger consistency. No tests run.

## 10. Stop/go and non-actions

Stop if game rules, competitive integrity model, question editorial owner or reward ledger owner is unresolved. No source/question bank/player data/score/Gold/schema/provider/test/build/runtime/deployment changed.