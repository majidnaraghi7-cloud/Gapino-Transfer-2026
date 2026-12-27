# Gapino — Local Profile, Message Drafts, and Preference Isolation Audit

Date: 2026-12-27
Source: `lib/main.dart` on the active review branch.
Method: static inspection only.

## Findings

### 1. Local profile editor is not the authenticated Supabase profile

The `ProfilePage` loads and saves `gapino_profile_display_name` and `gapino_profile_bio` in SharedPreferences. It does not call `ApiService.me()` or `ApiService.updateProfile()`. The fields are therefore device-local draft/profile presentation, not the server profile shown to other users. The keys are global to the installation, so another account on the same device can see and overwrite them.

**Risk:** misleading UI wording ("name others see") and cross-account exposure of profile text. The actual server profile editor path exists in `ApiService.updateProfile()`, so the product should choose one canonical profile editor rather than keep two conflicting sources of truth.

### 2. Local message panel is not the online messaging service

The messaging/groups section in `main.dart` loads, appends, deletes and clears a `gapino_local_messages` string list in SharedPreferences. Its own UI labels these as local messages and says the conversation is only on this device. These messages are not tied to a user UUID and can be visible to another account on the same installation.

This local demo must not be confused with the separate Supabase-backed direct/group conversation pages (`real_conversation_page.dart` and `real_room_page.dart`). The product should either remove/replace the local panel with a clear navigation entry to online conversations, or namespace it by account and label it unambiguously as private device-only notes. Do not merge local strings into server conversations automatically.

### 3. Preferences that can reasonably remain device-scoped

The following appear to be device-level preferences rather than user-owned content:
- `gapino_theme`
- `gapino_motion_effects`
- `gapino_sound`
- `gapino_notifications`

Keeping these global is defensible because theme, animation, sound and notification preferences often describe the device/app installation. If a product requirement later says preferences follow the user across devices, move them to a user settings table with explicit synchronization. Do not unnecessarily namespace device accessibility preferences.

### 4. Related data ownership classification

| Data | Current source | Correct ownership |
|---|---|---|
| Public account profile | Supabase `profiles` via ApiService | Account/server |
| Local ProfilePage name/bio | SharedPreferences | Replace with canonical Supabase profile or clearly label local draft |
| Local message list | SharedPreferences | Device-private notes or remove |
| Direct/group conversations | Supabase tables and Storage | Account/server |
| Game progress/currency/cosmetics | SharedPreferences | Progress may be local legacy; spendable value/ownership must be server-authoritative |
| Ad drafts/contact fields | SharedPreferences | Account-scoped draft or server draft service |
| Theme/sound/motion preferences | SharedPreferences | Device-level preference by default |
| Notification toggle | SharedPreferences | Device-level preference unless cross-device sync is required |

## Recommended action sequence

1. Decide whether the ProfilePage is intended to edit the actual public profile. Prefer wiring it to the existing `ApiService.updateProfile()` flow and removing the duplicate local profile source; preserve local text as an explicit draft only if necessary.
2. Replace the local message panel with a clear entry to Supabase conversations, or keep it as device-only notes with account namespace and explicit privacy copy.
3. Introduce a reusable account-scoped preference namespace for user-owned local content (game progress, ad drafts, local profile drafts, private notes). Do not apply it to device accessibility/theme preferences by default.
4. On account changes, invalidate in-flight local reads/writes and clear in-memory account-owned state before loading the next namespace.
5. Do not auto-migrate local profile, message notes, game currency, or ad contact drafts into another account or into server records.

## Non-actions

No Dart source was changed. No local preference was read from a real user device. No account data was migrated or deleted. No test, Flutter analysis, app execution, CI, build, SQL write, RPC call, Auth change or deployment was performed.
