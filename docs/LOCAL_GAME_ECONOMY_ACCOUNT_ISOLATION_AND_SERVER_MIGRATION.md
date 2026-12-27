# Gapino — Local Game Economy, Account Isolation, and Server Migration Design

Date: 2026-12-27
Source inspected: `lib/main.dart` on the active review branch.
Method: static source inspection only.

## 1. Confirmed current behavior

The `GameScore` class stores the following in device-wide `SharedPreferences` keys:
- `gapino_coins` (default 120)
- `gapino_gold_history`
- `gapino_owned_cosmetics`
- equipped cosmetic, frame, and badge keys
- total/best/played scores, achievements, unlocked stages, per-game progress, and checkpoints.

These keys do not include a Supabase user ID. `GameScore` is static process-wide state and the inspected implementation does not subscribe to Supabase auth changes to clear/reload this game state. Thus, switching accounts on the same installation can expose the same local balance, cosmetic ownership, history, and progress to the next signed-in account. This is a cross-account isolation defect even if no server wallet is connected.

The same source confirms:
- `GameScore.add(points)` calculates a reward on the client (`max(1, points ~/ 10)`), updates the local balance, and records a local history string.
- `purchaseCosmetic(id, price)` validates against a local catalog, then separately writes local balance and local ownership; no Supabase purchase RPC is called.
- `_saveProgress()` persists the local balance and owned cosmetics again.
- `loadCoins()` loads a device-wide default of 120 coins and local ownership; it does not obtain a wallet balance from the signed-in user's server account.
- `equipCosmetic` and `equipProfileStyle` only check local ownership.

## 2. Security and product implications

1. Local balances and ownership are modifiable by a device owner and must not be treated as server-authoritative.
2. Local state can bleed between accounts on one device because it is not user-scoped.
3. A local history list is not an auditable financial ledger.
4. Client-calculated game rewards can be forged; a future server integration must validate reward eligibility, session uniqueness, rate limits, and idempotency on the server.
5. Existing local balances and ownership cannot be safely auto-credited to server Gold: the current local data does not prove which authenticated account earned it or whether it was modified.

## 3. Safe migration policy proposal (not applied)

### Recommended default
- Preserve existing local game progress as **legacy, non-transferable gameplay progress** on the current installation; do not convert it into spendable server Gold.
- Preserve local cosmetic selections only as local legacy entitlements until the user account is mapped; do not treat them as paid/server-owned goods.
- Start server Gold at the balance recorded by the server for the authenticated user (or the server's explicit initial-grant policy), never from a client-supplied local number.
- If a one-time goodwill conversion is ever desired, define a fixed capped grant that is identical for all eligible accounts, not a conversion of untrusted local balances. Record it server-side with a unique campaign grant and strict eligibility.

### Account isolation before server cutover
- Introduce a single account-scoped preference-key helper for all account-owned game data, using the immutable Supabase Auth user UUID as namespace.
- On every auth-state transition: stop pending writes for the previous account, invalidate in-memory state, load the new account namespace, and prevent stale asynchronous completions from writing into the new account's state.
- Do not copy legacy global keys automatically into whichever account happens to sign in first. Keep them as legacy local data pending an explicit user-facing migration flow.
- Keep device-only settings (e.g. sound/accessibility) separate from account-owned progress.
- Include account switch, logout/login, first sign-in, concurrent save, and app restart in the eventual test matrix.

## 4. Server-authoritative target architecture

1. Supabase wallet balance is read from the authenticated user's server-owned wallet row.
2. Game completion submits a stable client event/session ID plus game ID and bounded result metadata. Server validates eligible game, event uniqueness, scoring limits, and reward rules.
3. Server grants Gold using an idempotency key bound to the canonical reward payload and returns a stable result.
4. Cosmetic purchase calls a server-authorized purchase RPC; the server loads catalog price, locks wallet, checks idempotency and ownership, deducts Gold, writes ledger and ownership atomically.
5. Client catalog prices are display-only; client-supplied prices never determine the debit.
6. Offline gameplay may queue result submissions, but no spendable Gold is shown as final until server acceptance. Cosmetic purchases require server confirmation.
7. Server wallet/ledger and user ownership are the sole authority. Local storage is only a cache, scoped to the authenticated user and reconciled with server state.

## 5. Required rollout phases

- Phase A: decide treatment of legacy coins/cosmetics; no automatic conversion.
- Phase B: implement user-scoped local storage and auth-switch invalidation as an interim containment measure.
- Phase C: fix server Gold idempotency and reward-claim atomicity before connecting the client.
- Phase D: add server reward and purchase APIs with stable idempotency, audit, and rate limiting.
- Phase E: migrate UI to server balance and server ownership; remove local write authority.
- Phase F: test cross-account isolation, duplicate requests, offline retries, replayed reward events, concurrent purchases, and rollback behavior before release.

## 6. Non-actions

No Dart source was changed in this pass. No test, Flutter analysis, app execution, CI, build, SQL write, RPC invocation, live migration, Auth change, or deployment was performed. This is a static finding and migration design, not runtime proof.

## Full preference inventory and refactor boundary — 2026-12-27

Static inspection of the current `GameScore` implementation confirms that the installation-wide preference family includes:

- wallet-like local balance and summary values: `gapino_coins`, `gapino_total_score`, `gapino_best_score`, `gapino_games_played`;
- local transaction history: `gapino_gold_history`;
- ownership/equipment: `gapino_owned_cosmetics`, `gapino_equipped_cosmetic`, `gapino_equipped_frame`, `gapino_equipped_badge`;
- achievements and stage unlocks: `gapino_achievement_badges`, `gapino_unlocked_stages`;
- per-game progress for `mind_room` and `brain_arena`, including played/best/total/perfect/streak/correct/questions fields;
- dynamic stage checkpoints: `gapino_${gameId}_checkpoint_${stage}_*`.

A safe refactor cannot consist of changing only the key strings. `GameScore` keeps static in-memory values and ValueNotifiers, and uses asynchronous save queues for progress and history. Every load, write, rollback, checkpoint read/write, purchase/equip path, reward path, and notifier reset must be bound to one captured authenticated UUID. If the auth identity changes while an operation is awaiting storage, the old operation must not update the newly active account's in-memory state. Account A's queued writes must remain under A's namespace and must never be redirected to B.

**Current decision:** no GameScore key migration was applied in this pass. Legacy keys remain untouched. Local coins/Gold remain untrusted client-side game data and must never be imported as authoritative server wallet balance or used to mint server Gold. A future implementation should preserve legacy data as a clearly identified local-only archive or provide an explicit, user-reviewed export path; do not silently assign it to whichever account happens to sign in first.

**Verification boundary:** source inventory only. No tests, Flutter analysis, runtime, CI, builds or backend changes were performed.
