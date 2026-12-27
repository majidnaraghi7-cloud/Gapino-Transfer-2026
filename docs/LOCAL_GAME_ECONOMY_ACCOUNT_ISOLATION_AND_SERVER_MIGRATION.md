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

## Home-page loading and Gold disclosure correction — 2026-12-27

The current call-site review found that `HomePage.initState()` invokes `GameScore.loadCoins()`, but the static `GameScore` class does not subscribe to Supabase auth changes or clear its in-memory notifiers when the active UUID changes. `AuthGate` keys and disposes the signed-in widget subtree on account changes, but static class state survives that widget disposal. Consequently, the next account can display the previous account's in-memory values before/while the device-wide preferences are loaded again. The current load path also reads and may repair the same global preference keys.

The Gold balance UI now explicitly states that this is local game credit on the current device, not a server wallet or transferable balance. This is a disclosure correction only; it does not fix the shared storage or make local purchases authoritative.

### Required implementation order before changing GameScore

1. Introduce an explicit account-session binding owned by the game-state layer, keyed by immutable Supabase Auth UUID; sign-out must bind to no account.
2. On every identity transition, synchronously invalidate the prior generation and reset all static counters, notifiers, owned/equipped sets, stage unlocks, progress maps, warnings and pending purchase markers to safe defaults before rendering account-owned game UI.
3. Capture `userId` and a monotonically increasing generation at the start of every load, mutation, purchase, history write and queued progress write. Recheck both after every await and before mutating memory or writing a preference.
4. Partition progress/history save queues by captured account (or use one queue whose closures carry the captured UUID); never resolve the account from `currentUser` only after waiting in a queue.
5. Namespace every fixed and dynamic GameScore key by the captured UUID, including checkpoint subkeys. A key helper must accept an explicit user ID; it must not implicitly read whichever account is current later.
6. Make load a single-flight operation per account/generation. An old account's completion must not set `coinsLoaded`, clear warnings, or overwrite the current account's notifiers.
7. Make purchase rollback operate only on the captured account namespace and restore the matching account's state only if its generation is still active.
8. Preserve all legacy unsuffixed values untouched. Do not assign them to the first signed-in account, merge them into a new namespace, or credit them to server Gold.
9. Keep local game credits clearly labelled as local-only until a server-authoritative reward/purchase ledger exists. Do not imply that local credits are transferable or have cash value.

### Required regression coverage after test authorization

- A→B while a load is pending; A's completion cannot alter B's state.
- A→B while a progress/history save is queued; the write remains in A's namespace.
- Sign-out during load, save, purchase and rollback.
- Rapid A→B→A transitions with monotonically increasing generations.
- Same-account token refresh does not reset progress.
- Legacy unsuffixed keys remain byte-for-byte unchanged.
- Cosmetic ownership/equipment and stage checkpoints remain isolated by UUID.
- No client-held local balance is credited to the server wallet.

No GameScore storage keys or purchase mechanics were changed in this pass. Only a visible local-credit disclosure and this implementation specification were added. No tests, Flutter analysis, app execution, CI, build, database/RPC/Auth mutation or deployment was performed.

## Expanded GameScore static call-graph inventory — 2026-12-27

A follow-up static inspection of `GameScore` in `lib/main.dart` identified these mutation and persistence paths that must be refactored together; changing only key strings is insufficient:

- `loadCoins`: loads and repairs balance, total/best/played, history, stage unlocks, cosmetics, badges, per-game progress, checkpoints and equipped styles; it mutates static fields and ValueNotifiers after awaits.
- `unlockStage`: mutates the static unlock set before awaiting persistence.
- `_recordGoldTransaction`: uses a static global history queue and reads the current in-memory history only after the queued operation starts.
- `purchaseCosmetic`: snapshots global balance/ownership, writes balance then ownership, records history, and performs rollback across multiple awaits; `_purchasingCosmetics` is also global.
- `equipCosmetic` / `equipProfileStyle`: persist selection and update static notifiers after awaits.
- `_queueProgressSave` / `_saveProgress`: a single static queue captures values before the queued closure runs, but does not capture account identity; closures can persist to a later account's currently shared keys.
- `recordGame` / `add`: mutate shared progress, counters, coins and notifiers synchronously, then schedule persistence/history operations.
- Dynamic checkpoint keys are generated by `_readCheckpoint` and `_saveCheckpoint`; they must use the same explicit owner-bound key namespace as the corresponding per-game progress.

Observed call sites include HomePage's `loadCoins`, game completion callbacks into `recordGame`, mini-game score callbacks into `add`, and store/profile UI calls into purchase/equip methods. A safe refactor therefore needs one captured account-session context passed through every mutation path, not a partial wrapper around storage calls.

**Implementation decision:** defer the source rewrite until the full state-reset and queue ownership design is implemented as one coherent change. The existing local-only disclosure and legacy-key preservation policy remain in force. No GameScore source code or keys were changed; no tests, analysis, runtime, CI or build were run.


## Stage 2 implementation blueprint — immutable session binding

The source rewrite remains deferred, but the implementation contract is now explicit.

### Session model
- Introduce an immutable GameScoreSession value containing userId and generation. A null user means signed out and is not a valid owner for account-owned progress.
- Keep the active session and a monotonically increasing generation in one coordinator. Every auth identity transition increments generation synchronously, including sign-out and A→B→A. A same-user token refresh does not increment it.
- A session is valid only when both its UUID and generation equal the coordinator's current values. UUID equality alone is insufficient for A→B→A stale completion protection.
- Auth transition handling must be wired at the application/auth boundary and occur before account-owned game UI can render. Do not depend on HomePage.dispose() to reset static state.

### State and queue ownership
- Prefer an instance-backed GameScoreStore per session over process-wide mutable statics. If migration must retain the static facade temporarily, every public mutation must require a captured GameScoreSession.
- Reset balance, counters, progress maps, unlocks, cosmetic ownership/equipment, history, purchase-in-flight markers, and warning/loading flags synchronously when the active session changes. Reset to neutral non-account values; never briefly display the previous account's values.
- Use per-session single-flight loads and per-session serialized write queues. Each queued closure captures its session and computes all preference keys from that session before any await.
- A stale operation may finish a write only into its original owner's namespace. It must never update active notifiers or clear active-account warnings unless the session is still current.
- Use an account-specific purchase mutex, not the current global _purchasingCosmetics set. Keep a purchase transaction's previous/next snapshots and every rollback key bound to the same captured session.
- Re-check session validity after every await before changing in-memory state. A session mismatch returns a typed stale/cancelled outcome; it is not a generic purchase failure that triggers a rollback against whichever account is now active.

### API/call-site migration order
1. Add session coordinator and pure key builder; do not change key storage yet.
2. Route HomePage auth lifecycle through coordinator; ensure the new account sees neutral state until its own load completes.
3. Convert loadCoins and checkpoint reads to accept a session and return an immutable loaded snapshot; only the current generation may publish it.
4. Convert recordGame, add, unlockStage, history, cosmetics, equip, save, and rollback paths to require the captured session.
5. Update game completion, mini-game, store, profile, and home call sites to pass the session they started under; a callback from an old screen must be rejected after identity transition.
6. Namespace every GameScore key with explicit user UUID. Keep the old unsuffixed family untouched as legacy local data.
7. Only after all paths are converted, remove the old static mutable storage facade.

### Failure semantics
- Storage failure must not silently publish an unpersisted ownership or purchase result.
- A stale account operation must not rollback current-account state.
- If a multi-key local purchase partially writes and rollback is uncertain, surface a recovery warning scoped to the originating account and keep the UI from claiming a completed purchase.
- Local credits remain device-local gameplay points; no local history entry or balance is an authoritative financial ledger.

### Verification cases after explicit authorization
Add deterministic tests for A→B during load, A→B during queued save, logout during purchase/rollback, A→B→A generation invalidation, concurrent purchases in one account, independent purchases in two accounts, same-user token refresh, stale game callbacks, checkpoint isolation, and byte-for-byte preservation of all legacy unsuffixed keys. No test was run or authorized in this documentation pass.
