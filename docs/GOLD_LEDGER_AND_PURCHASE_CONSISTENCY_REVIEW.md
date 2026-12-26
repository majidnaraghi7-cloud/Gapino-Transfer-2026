# Gold Ledger and Purchase Consistency Review

Date: 2026-12-26
Branch: design/no-ci-completion
Source: lib/main.dart
Method: read-only static inspection of GameScore reward, persistence, history and purchase paths.

## Confirmed findings

### GOLD-01 — Reward balance and history are persisted independently
`GameScore.add()` increments the in-memory coin balance, updates the notifier, starts `_recordGoldTransaction()` without awaiting or checking its boolean result, and separately calls `_saveProgress()`. The history writer uses its own `_goldHistoryQueue`; the balance/progress writer uses `_progressSaveQueue`.
- Impact: a reward can be reflected in the displayed/in-memory balance and persist to `gapino_coins` while its corresponding history entry fails to persist, or vice versa. The history warning is separate from the general progress-save warning.
- Recommendation: represent each reward as one durable transaction with a unique idempotency key and derive or atomically update balance and ledger on the trusted server. For local-only fallback, expose partial-save state and provide a reconciliation routine; do not imply the history is a complete authoritative ledger.
- Status: CONFIRMED CROSS-STORE CONSISTENCY GAP.

### GOLD-02 — Reward path has no transaction identity or duplicate guard
`GameScore.add(int points)` accepts only a points value and has no session/event identifier. Each invocation increments total, played and coins, then records a new history item. The per-widget `_saved` flags protect the inspected Mind Room and Brain Arena completion callbacks, but they do not make the shared reward boundary idempotent for other callers or retries.
- Impact: repeated invocation of the same logical reward event can increment balance and counters more than once. This is a boundary-level robustness gap; the inspected UI guards reduce accidental repeats for those two game flows.
- Recommendation: require a stable event/session ID, reject already-processed IDs, and separate session completion from reward issuance.
- Status: CONFIRMED API DESIGN GAP; no exploit through the guarded two game callbacks established.

### GOLD-03 — Purchase uses compensating writes rather than an atomic transaction
`purchaseCosmetic()` validates the catalog ID and price, then persists the reduced coin balance, persists ownership, and persists the history entry sequentially. If a later step fails it attempts to restore prior values. Those rollback writes are themselves fallible and only set `purchaseRecoveryWarning` when they fail.
- Impact: a crash or rollback failure between writes can leave balance, ownership and history inconsistent. The code does attempt recovery, so this is not an absence of safeguards; it is a limitation of multi-key local persistence.
- Recommendation: move purchases to a server-side database transaction with ownership uniqueness and an idempotency key. Until then, retain recovery warnings and reconcile stored ownership/balance/history on next load.
- Status: CONFIRMED NON-ATOMIC LOCAL PURCHASE FLOW.

### GOLD-04 — History is intentionally capped at 100 entries
`_recordGoldTransaction()` prepends new entries and keeps only the latest 100. `loadCoins()` also cleans malformed entries and caps the restored list at 100.
- Impact: this is a bounded recent-activity list, not a complete financial/audit ledger. Older records are discarded by design.
- Recommendation: label it as recent activity in the UI; retain a durable server-side ledger if Gold has commercial or transferable value.
- Status: CONFIRMED PRODUCT SEMANTICS.

## Safeguards observed
- Purchase checks `coinsLoaded`, duplicate local ownership, catalog ID/price equality, positive price, and sufficient local balance.
- A local `_purchasingCosmetics` guard blocks overlapping cosmetic purchase attempts.
- Purchase attempts rollback balance/ownership when later writes fail and surface `purchaseRecoveryWarning` if rollback itself fails.
- `_recordGoldTransaction()` checks the `setStringList` result and surfaces `goldHistoryWarning`.
- `loadCoins()` clamps loaded coin and score values to the range 0..1,000,000,000 and attempts to persist repaired values.

## Recommended remediation order
1. Define a server-owned Gold ledger and authoritative balance before enabling purchases or transferable rewards.
2. Add idempotency keys to reward and purchase commands.
3. Make balance, ledger entry, and cosmetic ownership changes one database transaction.
4. Provide a reconciliation/read model for client display; treat local preferences as cache only.
5. Clarify in the UI that the current 100-entry history is recent activity, not a complete account statement.

## Non-actions
- No source code was modified.
- No tests, Flutter analysis, app execution, APK build, GitHub Actions workflow, or database mutation was performed.