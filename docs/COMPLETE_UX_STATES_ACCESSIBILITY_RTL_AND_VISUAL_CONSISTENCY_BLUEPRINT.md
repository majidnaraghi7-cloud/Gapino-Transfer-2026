# Gapino — Complete UX State, Accessibility, RTL and Visual Consistency Blueprint

Date: 2026-12-26
Branch: design/no-ci-completion
Status: design-only specification; no source or runtime behavior changed.

## 1. Purpose and boundaries

This blueprint defines consistent behavior for every Gapino screen when content is loading, absent, unavailable, offline, stale, failed, restricted or successfully updated. It complements the existing visual identity, animation performance review, functional work packages, messaging/offline, profile/privacy, moderation, monetization and administration contracts.

It is a UX and implementation specification, not evidence that every state already exists. The inventory records substantial visual groundwork, but runtime validation, RTL review, contrast review and small-screen inspection remain outstanding.

Preserve the approved information architecture and current placement of:
- Home
- Games
- Gold and rewards
- Profile
- Settings
- Themes
- Messaging at its already-approved location
- YOU & ME at its already-approved location

Do not move, remove, rename or restructure Messaging or YOU & ME as part of this work. Do not invent a new navigation hierarchy. The existing visual language remains red, white and gold with the approved Gapino logo, shared background, cards, themes and creator credit **Majid Naraghizadeh**.

The project hold remains in force: no tests, Flutter analysis, app execution, PHP/Composer commands, database writes/migrations, workflow dispatch, APK/AAB build or deployment.

## 2. UX state model — one reusable contract

Every data-driven screen must explicitly model the following states. A screen may combine states for independent regions, but must never represent unknown data as confirmed success.

### 2.1 Initial loading

- Reserve the final layout dimensions to avoid content jumping.
- Use restrained skeleton shapes matching the real card/list structure.
- Avoid fake names, balances, message text, counts or avatars in skeletons.
- Do not animate skeleton shimmer when reduced motion is enabled.
- Use a bounded loading indicator for short operations; do not spin indefinitely without explanation.
- For a screen with cached content, prefer showing clearly marked cached data while refreshing.

### 2.2 Empty state

- Explain what is absent in plain language.
- Explain the next safe action only if that action is available to the current user.
- Distinguish “nothing here yet” from “no results”, “not connected” and “not permitted”.
- Do not use empty-state artwork as the only source of meaning.
- Never imply that a user has no messages/rewards if the server response failed.

### 2.3 Offline state

- Display a compact, persistent connectivity indicator only when it materially affects the current task.
- Separate local draft, queued, sending, sent/confirmed and failed states.
- Show the last successful synchronization time where useful and available.
- Do not label local-only data as server-saved.
- Queue only operations explicitly designed for offline replay; never queue security-sensitive actions, account changes, payments, moderation decisions or irreversible actions without an approved server protocol.
- Retry with bounded backoff and jitter; allow user retry where appropriate.
- Preserve user-entered drafts on transient failure, with clear ownership and logout/account-switch cleanup.

### 2.4 Error state

- Use a human-readable explanation and a stable recovery action.
- Do not expose stack traces, SQL details, JWT claims, provider secrets or internal route names.
- Distinguish retryable network/provider errors from validation, permission, expired-session and permanent errors.
- Avoid repeating a destructive operation when the outcome is uncertain; query operation status or use the same idempotency key.
- Provide a support reference only when a real case/reference was created.

### 2.5 Stale or cached data

- Mark cached data as last updated when freshness matters.
- Never use cached wallet balance, payment state, access permissions, moderation status or session validity as authority for a new mutation.
- Refresh authorization-sensitive state before allowing high-impact actions.
- Do not silently overwrite a newer local draft with older server content; use a conflict-resolution state.

### 2.6 Permission and unavailable states

- Explain whether a feature is unavailable, disabled by account state, requires a permission, or is not yet connected.
- Do not show a disabled button as though it will succeed.
- For platform permissions (notifications, camera, media), explain why access is requested and provide a route to system settings when appropriate.
- If the backend capability is not implemented, use an honest preview/unavailable label; do not create a fake success path.

### 2.7 Success state

- Confirm success only after authoritative service confirmation.
- For queued work, say “queued” or “waiting to send”, not “sent”.
- For payments and Gold, show confirmed server state only.
- For uploads, distinguish upload completion from content publication/processing.
- Provide a stable receipt/reference for important operations without exposing private internal IDs unnecessarily.

## 3. Shared visual and component system

### 3.1 Design tokens

Create one source of truth for:
- Brand red, gold, white, dark/neutral surfaces and semantic success/warning/error/info colors.
- Text hierarchy, font families and Persian/Latin fallback behavior.
- Spacing scale, corner radii, elevation, borders and focus outlines.
- Icon sizes, touch target dimensions and card density.
- Motion durations, easing and reduced-motion behavior.
- Surface opacity and overlay contrast over the persistent background.

Do not introduce a new arbitrary palette per page. Gold is a brand accent and currency indicator, not a substitute for semantic success. Red should not be the only indication of destructive/error state.

### 3.2 Typography and bilingual content

- Persian text uses a readable Persian-capable font and correct shaping.
- Latin brand text, email, phone, URLs, order references and numeric identifiers use stable direction handling so mixed text does not reorder punctuation.
- Keep the maker credit exactly **Majid Naraghizadeh** wherever the design requires it.
- Use consistent Persian numerals or Latin numerals by field purpose; do not mix formats within one value.
- Avoid very small captions and long all-caps Latin labels.
- Support dynamic font scaling without clipping buttons, cards, dialogs or navigation labels.

### 3.3 Cards, surfaces and background

- Preserve the approved layered/glossy card language while maintaining sufficient foreground contrast.
- Persistent background art must not compete with text, icons or interactive controls.
- Use a controlled scrim/surface behind text on busy image regions.
- Do not add a second opaque background that hides the intended shared image.
- Keep interactive surfaces visually distinct from decorative layers.
- Ensure shadows and glow are decorative only and never the sole boundary indicator.

### 3.4 Buttons, forms and feedback

- Primary, secondary, tertiary and destructive actions have consistent visual hierarchy.
- Disabled controls have visible disabled styling and an explanation when the reason is not obvious.
- Inputs show label, current value, validation feedback and focus state.
- Error text is adjacent to the relevant field and announced accessibly.
- Destructive or financial actions require an explicit confirmation summary; do not rely on color alone.
- Prevent accidental double-submit while a request is pending, but do not assume the server did not process a timed-out request.
- Preserve typed form content when safe after transient errors.

## 4. RTL, layout and responsive behavior

- Persian screens default to RTL, but directional content is isolated with explicit LTR handling where needed.
- Mirror directional navigation affordances, not universal symbols such as play, media, brand logos or currency marks without a semantic reason.
- Keep icon/text order consistent with reading direction.
- Align timestamps, phone numbers, emails, URLs, transaction IDs and mixed-script text intentionally.
- Avoid hard-coded left/right padding for logical start/end placement.
- Ensure dialogs, bottom sheets, menus and snackbars fit short screens and keyboard-open states.
- Scrollable forms keep the active field and validation message visible above the keyboard.
- Test long Persian labels, long Latin names, large font sizes and narrow device widths during the later authorized device-validation phase.
- Avoid horizontal overflow in cards, tables, scoreboards and profile headers.

## 5. Accessibility and motion

### 5.1 Touch, keyboard and screen readers

- Minimum touch targets should follow current Android accessibility guidance; use a practical target around 48 dp where layout permits.
- Every icon-only control has a meaningful semantic label and state.
- Focus order follows the visual and reading order, including dialogs and nested cards.
- Focus is trapped in modal dialogs and returned to the invoking control on close.
- Error, success, loading and connectivity changes are announced without flooding screen readers.
- Do not encode meaning only through color, glow, animation, position or sound.
- Provide text alternatives for decorative/meaningful imagery as appropriate.
- Support system font scaling and display-size changes.

### 5.2 Reduced motion and animation governance

- Respect Android/system `disableAnimations` and the existing in-app motion toggle.
- Reduced motion must stop continuous particles, parallax, pulsing, shimmer and nonessential page transitions; keep a visually complete static composition.
- Essential state changes use a brief non-motion cue such as text/icon/state change.
- Avoid flashing, rapid oscillation and motion that distracts from reading.
- Keep one owner for shared ambient lighting; the static review found duplicated six-light blur layers between global overlay and page particle backgrounds.
- Ensure offstage/inactive routes do not continue expensive animation work.
- Do not claim battery/FPS improvements until authorized profiling has actually been run.

### 5.3 Audio and haptics

- Sound and haptics are supplementary, never the only confirmation.
- Respect device silent/vibration settings and in-app preferences.
- Do not play repeated attention sounds for background retries.
- Provide a quiet, non-disruptive default.

## 6. Page-by-page state coverage matrix

Every page below must implement the shared state model where applicable. This matrix is a design checklist, not proof of implementation.

| Area | Loading | Empty | Offline / stale | Error / permission | Confirmed success |
|---|---|---|---|---|---|
| Home | Dashboard skeleton | New-user guidance | Cached summary marked | Partial service warning | Fresh summary timestamp |
| Games | Stage/card skeleton | No saved run | Local progress marked | Locked/unavailable reason | Checkpoint saved only when confirmed |
| Gold/rewards | Server balance placeholder | No activity yet | Balance never treated as spendable authority | Payment/reward pending or failed | Server-confirmed ledger event |
| Profile | Profile skeleton | Missing optional fields | Draft vs server profile | Visibility/permission denial | Saved profile revision |
| Settings | Preference load | Not applicable | Device-local vs account setting label | OS permission denied | Setting persisted at correct scope |
| Themes | Theme catalogue skeleton | No remote themes | Installed local theme marked | Asset unavailable | Selected theme applied |
| Messaging | Inbox skeleton | No conversations | Cached messages + sync status | Session expired/block/attachment failure | Message delivered/confirmed status |
| YOU & ME | Feed skeleton | No posts/discovery results | Cached feed timestamp | Privacy/block/unavailable state | Server-confirmed follow/post action |
| Groups/channels | List skeleton | No memberships | Offline read-only cached state | Invite/role denied | Membership/role transition confirmed |
| Stories/live/calls | Media/session placeholder | No active content | Draft vs published | Camera/mic/network permission | Published/connected only after service confirmation |
| Support/help | Help content skeleton | No tickets | Draft inquiry retained safely | Attachment/security restriction | Case reference after server creation |
| Reports/appeals | Form/queue skeleton | No cases | Pending submission clearly marked | Target unavailable/duplicate/denied | Report/appeal reference |
| Management | Capability loading | No assigned queue | Never present stale admin permission as current | Explicitly unavailable without backend | Audited server-confirmed action |
| Marketplace/ads | Catalogue/campaign skeleton | No eligible items | Do not permit stale checkout | Provider/review/eligibility reason | Confirmed order/campaign state |
| Wallet/history | Balance/activity skeleton | No transactions | Stale balance clearly non-authoritative | Reconciliation/permission state | Ledger-backed statement |
| Notifications | Inbox skeleton | No notifications | Last sync and pending delivery | OS permission/provider state | Delivery state when known |
| Search/discovery | Results skeleton | No results | Cached results marked | Privacy/consent/rate limit | Fresh results with visibility enforced |

## 7. Feature-specific interaction rules

### 7.1 Messaging

- Keep Messaging in its approved current navigation position.
- Conversation list distinguishes unread, muted, archived and blocked states without exposing sensitive content in notifications by default.
- Message composer distinguishes draft, queued, sending, sent, delivered and failed only when each state has a real defined source.
- Attachment chips show upload/processing/failed states and safe retry.
- Offline outbox is account-bound; switching account must never send another account's pending messages.
- Do not show a green sent tick for a locally queued message.

### 7.2 YOU & ME and social discovery

- Keep YOU & ME in its approved current location and preserve its established design.
- Mark sample/preview content clearly until server-backed.
- Distinguish follow request pending, following, unfollowed and private-account approval.
- Respect block, discoverability consent and audience visibility in all states.
- Never reveal whether a private account exists through an unauthorized lookup error.

### 7.3 Gold, rewards, store and ads

- Display spendable balance only from a fresh server-authoritative response.
- Separate pending reward, confirmed reward, expired reward and rejected claim.
- Checkout shows SKU, price, currency, renewal terms, refund policy and platform billing route before confirmation.
- Timed-out payment remains “checking status” until provider/server state resolves; never invite duplicate purchase blindly.
- Rewarded ad completion is not a reward until server-side verification confirms eligibility.
- Label sponsored content clearly and preserve an obvious dismiss/report path.

### 7.4 Games

- Keep the approved two-game scope: Mind Room and Brain Arena.
- Distinguish local opponent simulation from real multiplayer.
- Save/checkpoint UI distinguishes local saved state from server-synced state.
- A restart or stage transition must explain whether progress is preserved before destructive confirmation.
- Score, XP and Gold are visually and semantically separate.
- Never show a reward animation as proof that Gold was credited before server confirmation.

### 7.5 Profile, privacy and account

- Explain public vs private profile fields at the point of editing.
- Show unsaved changes and conflict state.
- Sensitive account changes require reauthentication/step-up and clear notice.
- Logout/account switch clears account-scoped caches and pending private content according to the session contract.
- User-facing privacy settings must reflect server-confirmed settings, not merely a local switch.

### 7.6 Support, moderation and management

- Keep staff tools unavailable until server-side authorization and queue ownership exist.
- Report confirmation must not imply a policy violation has been established.
- Explain moderation outcomes and appeal routes without exposing reporter identities or internal notes.
- Support forms must never request passwords, OTPs, tokens or full payment credentials.
- Admin actions show target, scope, consequence, reason and approval status before confirmation.

## 8. Content, localization and error-copy standards

Use a calm, direct and non-blaming tone. Avoid technical blame or vague “something went wrong” where a safe next step is known.

Recommended message patterns (adapt to actual server state):
- Offline: “اتصال اینترنت برقرار نیست. پیش‌نویس شما روی این دستگاه نگه داشته شده است.”
- Queued: “در صف ارسال است؛ هنوز تحویل سرور تأیید نشده است.”
- Session: “نشست شما منقضی شده است. برای ادامه دوباره وارد شوید.”
- Permission: “برای استفاده از این قابلیت، اجازهٔ مربوطه در تنظیمات دستگاه لازم است.”
- Empty: “هنوز موردی ثبت نشده است.”
- Retryable failure: “ارتباط برقرار نشد. می‌توانید دوباره تلاش کنید.”
- Pending payment: “وضعیت پرداخت هنوز تأیید نشده است؛ از خرید دوباره خودداری کنید تا نتیجه مشخص شود.”
- Unavailable management: “این بخش هنوز به سامانهٔ مدیریتی متصل نشده است.”

Do not show these strings as successful outcomes unless their corresponding state is true. Localize numbers, dates and currency explicitly. Avoid machine-translated policy/legal explanations without human review.

## 9. Privacy and notification presentation

- Lock-screen notifications default to minimal content; user controls sensitive preview behavior.
- Avoid showing full message text, phone number, report details, financial amount or recovery evidence on shared screens unless explicitly opted in and safe.
- Hide private content in app switcher previews where platform support permits.
- Use redacted analytics and crash reporting.
- Do not send sensitive form values through analytics events.
- Avoid using message contents or private profile data for ad targeting.
- Ensure clipboard actions are explicit and provide no silent copying of sensitive identifiers.

## 10. Design-to-implementation map

Proposed shared building blocks (names illustrative; reconcile with existing code before any implementation):
- `AppAsyncState`: initial/loading/data/empty/offline/stale/error/forbidden.
- `GapinoStatePanel`: icon/illustration, title, explanation, optional safe action.
- `GapinoInlineStatus`: queued/sending/confirmed/failed/pending.
- `GapinoSkeleton`: layout-matched placeholders with reduced-motion path.
- `GapinoFormField`: label, hint, validation and accessible semantics.
- `GapinoConfirmSheet`: consequence summary and explicit confirm/cancel.
- `GapinoConnectivityBanner`: connectivity and sync status.
- `GapinoLastUpdated`: freshness timestamp.
- `GapinoPermissionPrompt`: purpose explanation and system settings route.
- `GapinoSemanticIconButton`: icon, semantic label, enabled/disabled state.

Potential integration points include `lib/main.dart`, `lib/api_service.dart`, existing visual/background widgets, theme definitions and feature-specific pages. These are candidate locations only; no file changes are prescribed without a later source-level task and explicit authorization.

## 11. Design review checklist

For each route and modal, record:
- page name and navigation entry point;
- loading, empty, offline, stale, error, forbidden and success states;
- data source: local draft, cache, PHP API, Supabase or external provider;
- authoritative state and last-updated semantics;
- RTL and mixed-direction behavior;
- large text and small-screen behavior;
- keyboard/focus and screen-reader labels;
- contrast and color-independent meaning;
- reduced-motion and static fallback;
- permission prompts and privacy exposure;
- retry/idempotency and double-submit behavior;
- account switch/logout cleanup;
- whether the feature is real, preview, local-only or unavailable.

No page may be marked “complete” solely because the default happy-path mockup looks correct.

## 12. Delivery packages and acceptance criteria

### UX-1 — State inventory
Map every route and overlay to its true data source and the shared state model.
Acceptance: no ambiguous local-vs-server state; no success claim without authoritative confirmation.

### UX-2 — Shared component and token contract
Consolidate tokens, typography, forms, cards, status components and dialogs.
Acceptance: consistent semantic states, focus behavior, scalable text and theme support.

### UX-3 — RTL and responsive review
Review Persian, mixed-direction fields, narrow screens, keyboard and large text.
Acceptance: no clipping/overflow in reviewed layouts; direction is correct for every field class.

### UX-4 — Accessibility and reduced motion
Map semantic labels, focus order, touch targets, system motion preference and in-app motion toggle.
Acceptance: every action has accessible name/state; reduced motion provides a complete static experience.

### UX-5 — Page-by-page state completion
Apply the matrix to all listed surfaces without changing approved navigation.
Acceptance: every relevant state has a truthful explanation and safe next action.

### UX-6 — Performance-aware visual refinement
Remove duplicated ambient lighting and prevent inactive route animation work only after source review and later authorized profiling.
Acceptance: visual identity retained; no unsupported FPS/battery claims.

### UX-7 — Authorized validation gate
After the owner explicitly lifts the hold, validate representative devices, accessibility, RTL, offline transitions and visual regressions.
Acceptance: test evidence, device matrix and issue disposition recorded. This package is not authorized now.

## 13. Risks and controls

| Risk | Control |
|---|---|
| Fake success in offline mode | Separate queued and server-confirmed states |
| Stale financial or permission data | Refresh authoritative state before mutations |
| Persian/Latin bidi corruption | Explicit direction handling by field type |
| Motion harms accessibility/performance | System and in-app reduced-motion; shared animation ownership |
| Background reduces text contrast | Scrims and contrast review |
| Disabled feature looks operational | Honest unavailable/preview state |
| Retry duplicates financial/message actions | Idempotency and operation-status resolution |
| Account switch leaks cached data | Account-scoped cache/outbox cleanup |
| UI hides authorization flaw | Server-side authorization remains authoritative |
| Layout breaks with large text | Responsive layout and later device validation |

## 14. Owner decisions

Before implementation, confirm:
1. Supported minimum Android version and device-size range.
2. Persian font and Latin fallback choices.
3. Default numeral convention by field category.
4. Whether cached previews may be shown for each content type.
5. Notification lock-screen privacy default.
6. Motion quality profiles, while preserving system reduced-motion.
7. Accessibility review owner and acceptance checklist.
8. Which pages remain intentionally preview/local-only until their backend packages ship.

## 15. Non-actions and evidence boundary

This document does not claim that the listed states/components are implemented. It does not change navigation, source code, assets, dependencies, backend routes, database schema/data, Auth, RLS, Storage, providers, settings or workflows.

No Flutter test, analysis, app execution, PHP/Composer command, SQL operation, workflow dispatch, APK/AAB build, performance profile or deployment was run. Main remains untouched. The current hold remains active.

## 16. Related documents

- `docs/VISUAL_ANIMATION_PERFORMANCE_STATIC_REVIEW.md`
- `docs/GAPINO_FINAL_EXECUTION_BLUEPRINT.md`
- `docs/EXECUTABLE_WORK_PACKAGES_AND_FILE_MAP.md`
- `docs/ADMINISTRATION_SUPPORT_MODERATION_AND_OPERATIONS_CONSOLE_BLUEPRINT.md`
- `docs/PROFILE_PRIVACY_SOCIAL_GRAPH_AND_DISCOVERY_IMPLEMENTATION_BLUEPRINT.md`
- `docs/MESSAGING_GROUPS_NOTIFICATIONS_AND_REALTIME_INTEGRATION_BLUEPRINT.md`
- `docs/GOLD_WALLET_PURCHASES_REWARDS_ADVERTISING_AND_MONETIZATION_CONTRACT.md`

---
End of design-only UX state and accessibility blueprint.
