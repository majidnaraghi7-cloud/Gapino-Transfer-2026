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


## Account-switch UI containment update — 2026-12-27

Static inspection of the Supabase-backed conversation pages found that their loaded message lists and realtime channels are owned by the page state and are disposed only when the page is removed. The pages did not independently listen for Auth user changes. An account switch between two non-null users could therefore leave an already-open page mounted while the new profile bootstrap runs, potentially displaying stale conversation state until it is reloaded.

A source-side containment change was made in `lib/features/auth_gate.dart`:
- Track the active Auth user UUID in `AuthGate`.
- On a user-ID transition, immediately switch to the loading gate so the previous authenticated widget subtree is disposed before the next account is shown.
- Key the signed-in subtree by the active user UUID so a different account receives a fresh widget tree.
- Retain the refresh-generation guard and profile restore behavior.

The updated file was fetched again from the review branch and statically confirmed to contain all three elements. This is not runtime proof. After the test hold is lifted, verify account A to B switch while a private conversation is open, A to logout, logout to B, token refresh without user change, and rapid A-B-A transitions; confirm realtime channels are removed and no prior account content is visible during bootstrap.


## Local-only wording clarification — 2026-12-27

A further disclosure-only source change was made in `lib/main.dart`:
- The profile edit dialog now calls the content local profile notes; its name and bio fields explicitly state that the values remain on this device and are not published as the public profile.
- The messaging page subtitle now distinguishes the device-local notes from the online group/conversation features, and its initial empty-state text says the note is not sent to other users.

This does **not** resolve the underlying ownership issue: the legacy SharedPreferences keys remain installation-wide and can still be visible to another account using the same installation. No data was migrated, deleted, cleared, or uploaded. Account-scoped migration remains a separate source change requiring a deliberate legacy-data policy. No tests, analysis, app execution, CI, build, or backend mutation was performed.

## Account-scoped local profile and notes — 2026-12-27

A source-only containment change now derives the three local content preference keys from the currently authenticated Supabase user UUID:

- `gapino_profile_display_name`
- `gapino_profile_bio`
- `gapino_local_messages`

The account suffix is added by `_accountPreferenceKey()`. If no authenticated user UUID is available, the helper throws instead of falling back to a shared installation-wide key. The existing UI continues to identify these values as local-only notes; this change does not turn them into public profile data or online messages.

**Legacy-data policy:** the old unsuffixed SharedPreferences entries are intentionally left untouched. They are not copied into the first account that signs in, because their original owner cannot be established safely. This avoids silently assigning potentially shared device data to the wrong account. The old values may remain on the device until a separately approved user-facing export/review/cleanup flow exists.

**Scope and remaining gaps:** this change covers only the local profile name, local profile bio and local message-note list. Game progress/currency/cosmetics and ad drafts still use installation-wide keys and require separate account-ownership design. Device-level theme, sound and motion preferences remain device-scoped by design. The source change has not been runtime-tested; verify signed-in read/write, account A to B switch, sign-out behavior, and preservation of the legacy unsuffixed values after the test hold is explicitly lifted.

No local data was read, migrated, deleted or uploaded. No tests, Flutter analysis, app execution, CI, build, database write, RPC call, Auth change or deployment was performed.
## Advertising draft account isolation — 2026-12-27

All five local draft fields across all five slots now use account-suffixed preference keys based on the authenticated Supabase user UUID. This reduces cross-account exposure for new draft reads and writes. Legacy unsuffixed values remain untouched and are not automatically assigned to an account. The drafts remain local-only; this change does not create an advertiser workflow or publish ads.

GameScore data remains a separate unresolved device-wide data set and must not be mechanically migrated or credited to server Gold.

## Async account-switch race review — 2026-12-27

A follow-up source inspection found an important limitation in the current account-scoped local preference implementation. The key helper `_accountPreferenceKey(key)` resolves `Supabase.instance.client.auth.currentUser?.id` at the instant each call is made. Several page operations call it only after an asynchronous wait:

- Advertising draft load/save obtains SharedPreferences before resolving the account key; save and rollback resolve the key repeatedly across multiple awaits.
- Local message load/save/delete/clear obtains SharedPreferences before resolving the key.
- Local profile load/save obtains SharedPreferences before resolving the key; profile rollback also resolves the key repeatedly.

If the auth identity changes while one of these operations is pending, the old page operation may resume and resolve the *new* current UUID. Although AuthGate removes the previous widget subtree, disposal alone does not cancel an already-running Future. The `mounted` checks protect many UI updates, but they do not prevent every storage operation that occurs before those checks. In particular, repeated key resolution during save/rollback can cross account namespaces.

### Required correction

- Capture the authenticated UUID once when each state object is created (or at the beginning of each operation before its first await).
- Build every key for that operation from the captured UUID, not from a fresh read of `currentUser`.
- Keep the captured UUID fixed through all writes and rollback paths.
- After every await, verify the widget is still mounted and the active auth UUID still matches the captured owner before mutating UI state. Storage writes already begun must remain bound to the captured owner's key.
- For page instances that may outlive the session, invalidate their operation generation on dispose and reject stale completions.
- Apply the same pattern to advertising drafts, local profile, and local messages before treating their account isolation as fully hardened.

The earlier account-scoping work prevents normal cross-account key sharing, but this asynchronous identity-switch edge case remains open. No source code was changed for this race in this pass; no tests, Flutter analysis, app execution, CI or builds were run.

## Captured-owner source correction — 2026-12-27

The corresponding source correction is now present in `lib/main.dart`: the ad center, local messages and local profile capture the authenticated UUID synchronously in `initState`; all local preference reads/writes/deletes/rollback use explicit owner-bound keys; and stale UI completions are ignored when the widget is disposed or the active UUID no longer matches. The Messages page also guards stale room/conversation list completions.

This correction does not cover static `GameScore` state or its device-wide storage keys. Legacy unsuffixed preference keys remain untouched. No tests or Flutter analysis were run; the account-switch regression matrix remains pending authorization.
