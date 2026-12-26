# Games, Gold, and Progress — Static Review

Date: 2026-12-26  
Repository: `majidnaraghi7-cloud/Gapino-Transfer-2026`  
Branch: `design/no-ci-completion`  
Review type: source inspection only; no execution or runtime validation.

## Scope inspected
- `lib/main.dart`: `GameProgress`, `GameScore`, game scoring entry points, Gold Rewards purchase/history UI, and primary navigation.
- `lib/games/mind_arena.dart`: authored and generated question banks, endless generation, and game modes.

## Findings

### GAME-PROGRESS-01 — Progress is device-local, not account-synced
`GameScore.loadCoins()`, `recordGame()`, and `_saveProgress()` use `SharedPreferences` keys such as `gapino_mind_room_played`, `gapino_brain_arena_best`, and `gapino_coins`. No authenticated API call or server sync appears in these inspected progress paths.
- Consequence: progress does not reliably follow a user across devices or reinstalls, and local values are not trustworthy for competitive rankings or reward eligibility.
- Required: introduce authenticated server-side progress records, account-scoped reads, validated score submissions, idempotent round IDs, and conflict/merge policy. Keep offline progress as pending local events only; server decides accepted score/reward.
- Status: OPEN.

### GOLD-01 — Gold balance and cosmetic ownership are local authority
The initial balance defaults to 120; balance, owned cosmetics, equipped styles, achievement badges, and transaction history are read/written in `SharedPreferences`. `purchaseCosmetic()` validates the local catalog ID and price, checks local balance/ownership, writes balance and ownership, and attempts rollback if a later write fails.
- Positive: the local flow has a pending-purchase guard, catalog/price consistency check, and best-effort rollback/recovery warnings.
- Limitation: no server transaction, authoritative ledger, atomic database transaction, or cross-device ownership check is present in this path. A client-side balance or history can be altered and cannot establish real monetary value.
- Required: server-owned ledger with immutable transaction IDs, atomic debit-and-grant transaction, unique idempotency key, server catalog price, ownership uniqueness, and audit trail. Client should display server-confirmed balance and label offline changes as pending only.
- Status: OPEN. No real payment provider was found in the inspected Gold flow.

### GOLD-02 — Local transaction history is presentation data
`_recordGoldTransaction()` stores timestamp, amount, and description strings in a local list capped at 100 entries. It is useful for local display/recovery diagnostics but is not an auditable financial ledger.
- Required: retain server transaction IDs, event type, signed amount, balance-after, source, status, and server timestamp. Never infer successful payment from a client-side entry.
- Status: OPEN.

### GAME-01 — Endless difficulty reaches a fixed ceiling
`_generateEndlessQuestions()` computes `level = (stage - 10).clamp(1, 25)`. Difficulty parameters that depend on `level` stop scaling once the additional level reaches 25 (around stage 35), although stage numbering can continue.
- Required: replace the hard clamp with a designed progression curve or tier system; ensure arithmetic bounds and answer options remain valid at high stages. Keep authored and generated content distinguishable for analytics.
- Status: OPEN.

### GAME-02 — Several mini-games award Gold through a shared local scoring method
The inspected UI invokes `GameScore.add()` from multiple mini-games (including memory, word, and code activities). The method directly increments local Gold based on the passed points, with a minimum reward floor.
- Risk: client-controlled game completion and score callbacks can generate rewards without server-verifiable proof; repeat/replay protection is not represented by a server idempotency contract.
- Required: define per-game reward rules server-side, submit a unique round/event ID, cap eligible reward frequency, and validate outcomes or use conservative server-awarded fixed rewards. Avoid awarding spendable Gold from unverified client-side score values.
- Status: OPEN.

### GAME-03 — Game catalog and primary navigation do not align with six-section requirement
The current bottom navigation has five destinations: Home, Messaging, Discover, Gold, and Profile. `GamesPage` is accessible from the Discover area; Settings and Themes are reached through nested menu/settings routes rather than separate primary destinations.
- Required: resolve the information architecture against the six requested main sections: Home, Games, Gold & Rewards, Profile, Settings, and Themes. Messaging/Discover can be promoted, grouped, or nested only after product-owner approval; do not silently remove them.
- Status: OPEN — product decision required before navigation implementation.

### GAME-04 — Local practice opponent must not be represented as online competition
The existing Brain Arena opponent is a local simulated practice opponent. No online matchmaking, authoritative match service, or multiplayer session backend was identified in the inspected game paths.
- Required: preserve explicit “local practice” wording until an authenticated matchmaking and server-authoritative result service exists.
- Status: OPEN.

## Recommended implementation order (after approval and hold release)
1. Define account-scoped progress and a versioned score-submission contract.
2. Design server-side Gold ledger and atomic cosmetic purchase transaction, including idempotency and recovery.
3. Move achievements and unlock rules to server-validated events; keep local cache read-only/pending.
4. Rework endless difficulty into bounded tiers and create a content-quality review inventory.
5. Decide the six-section navigation and map existing Messaging/Discover destinations without losing functionality.
6. Implement only after schema/API design review and explicit approval for any production database change.
7. Run tests, abuse/replay checks, and device verification only after the owner explicitly lifts the current hold.

## Non-actions and limitations
- No source code was changed by this review.
- No database, Supabase, API, authentication, or payment configuration was changed.
- No tests, Flutter analysis, app execution, PHP execution, Composer validation, APK build, or GitHub Actions workflow was run.
- Findings are based on static inspection of the named source paths; they are not runtime or security-test results.
- Keep `main` untouched; continue only on `design/no-ci-completion`.
