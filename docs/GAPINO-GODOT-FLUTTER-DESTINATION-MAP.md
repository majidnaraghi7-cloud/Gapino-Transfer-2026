# Godot to Flutter destination map

Status: source inspection only. No UI bridge has been implemented and no runtime test/build has been performed.

## Verified existing destinations

| User intent | Existing Flutter destination | Verified implementation |
|---|---|---|
| Home | `GapinoDashboard` / `HomePage` tab 0 | `lib/main.dart` |
| Messages | `ChatHubPage` | `lib/chat_hub.dart`; uses `ApiService` for login, private chat, groups, and threads |
| Games | `DiscoverHubPage(initialIndex: 1)` → `GamesPage` | `lib/main.dart`; delegates to `BoardGamesHubPage` |
| Daily challenge | `DiscoverHubPage(initialIndex: 0)` | `lib/main.dart`; persists daily progress with SharedPreferences |
| Knowledge | `DiscoverHubPage(initialIndex: 2)` | `lib/main.dart` |
| Gold plans | `GoldHubPage` | `lib/gold_hub.dart`; loads plans from `ApiService` |
| Wallet | `WalletPage` | `lib/wallet_page.dart`; reads wallet and transactions through `ApiService`, checks account ownership |
| Advertisements/services | `RevenueHubPage` | `lib/revenue_hub.dart`; server calls plus locally saved drafts |
| Account/profile | `ProfilePage` and `_AccountIdentityCard` | `lib/main.dart`; account restore, profile editing, logout |
| Admin/moderation | `AdminCenterPage` | `lib/admin_center.dart`; moderation, users, audit, revenue administration |

## Important truthfulness and security notes

- The older `MessagesPage` in `lib/main.dart` is a local in-memory demonstration. It is not the real chat destination. The real chat entry is `ChatHubPage` in `lib/chat_hub.dart`.
- The real chat and revenue destinations depend on account/API state. A Godot click must not imply a successful operation until the Flutter/API operation reports success.
- Wallet balance and purchases must stay in `WalletPage` / `ApiService`; do not render invented balances or complete purchases in Godot.
- Admin destination must be role-gated by existing Flutter logic; do not expose it as an unrestricted Godot action.
- Marketplace is not yet verified as a standalone destination from this source inspection; do not map it to an unrelated screen.
- The six-page Godot shell is not yet the primary app surface: `GapinoApp` still starts at `HomePage`.

## Suggested typed action identifiers (proposal only; not implemented)

- `home`
- `messages`
- `games`
- `daily_challenge`
- `knowledge`
- `gold`
- `wallet`
- `revenue`
- `profile`
- `admin`

Before implementation, each action needs an explicit allowlist, account/role checks where relevant, an acknowledged result/error path, and a tested return-to-Godot lifecycle. Do not treat this proposal as a working bridge.
