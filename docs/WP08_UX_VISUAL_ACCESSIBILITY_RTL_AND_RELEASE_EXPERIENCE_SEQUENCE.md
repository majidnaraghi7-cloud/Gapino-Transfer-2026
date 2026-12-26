# Gapino — WP-08 UX Integration, Visual System, Accessibility and Release Experience Sequence

Date: 2026-12-26
Branch: `design/no-ci-completion`
Status: documentation-only delivery plan. No Flutter/PHP source, asset, workflow, runtime, device test or release state changed.

## 1. Purpose and fixed boundaries

WP-08 consolidates the approved UX-state blueprint, visual-animation static review, final execution blueprint and release evidence governance into a practical sequence for a coherent, accessible, performant Gapino experience.

The owner hold remains active. This document does not authorize Flutter analysis/tests, app execution, PHP/Composer, database changes, workflow dispatch, APK/AAB creation, profiling, deployment or store submission.

The approved information architecture is fixed: Home, Games, Gold and rewards, Profile, Settings and Themes retain their established roles. Messaging and YOU & ME remain exactly at their already-approved navigation locations. Do not move, remove, rename or restructure those destinations.

The brand remains red, white and gold; use the approved Gapino logo and creator credit **Majid Naraghizadeh**. Do not invent a replacement brand, slogan or navigation hierarchy.

## 2. Evidence boundary and known visual risks

The current repository inventory and static reviews establish:
- Shared animated backgrounds, ambient effects, theme accents, transitions and a reduced-motion setting exist in source.
- The shared background is intended across primary and nested routes; this does not prove every route renders correctly on device.
- Contrast, RTL, small-screen layout, accessibility and final launcher-icon output remain unverified.
- Each branded background may own an independent repeating particle animation controller.
- The particle painter uses 24 particle positions and six large blurred ambient lights; a separate global overlay draws another six blurred ambient lights.
- The duplicated blur treatment is a concrete optimization candidate, but actual frame rate, battery cost and concurrent controller count were not measured.
- Reduced motion already respects `MediaQuery.disableAnimations` and `TickerMode` in the inspected implementation.

No benchmark or visual inspection on a device is claimed. Asset presence/configuration is not proof of final launcher output or visual correctness.

## 3. Shared design system contract

Before page-by-page polishing, define and reuse semantic tokens rather than one-off colors and dimensions.

### 3.1 Color and surfaces
- Preserve the approved red/white/gold identity with dark/light surface variants where the existing theme system supports them.
- Define semantic roles: primary action, secondary action, accent, background, elevated surface, border, primary text, secondary text, success, warning, error and disabled.
- Gold is a visual accent, not an automatic indicator of account balance, payment success or entitlement.
- Check every text/control pairing for readable contrast in every theme; never rely on color alone to communicate status.
- Keep the shared background visible but sufficiently subdued behind text, forms, lists and controls.

### 3.2 Typography and layout
- Establish a consistent Persian/Arabic-capable type scale and Latin fallback behavior.
- Use logical start/end alignment and padding, not hard-coded left/right assumptions.
- Support Persian numerals or Latin numerals consistently according to product locale; do not mix formats within one value.
- Use stable spacing, corner, elevation and card tokens. Avoid page-specific arbitrary radii/shadows.
- Respect system font scaling and long translated strings; avoid clipping, forced single-line labels and fixed-height text containers.
- Keep touch targets comfortably usable and provide spacing between adjacent controls.

### 3.3 Cards, icons and branding
- Keep the approved layered/glossy card language restrained enough that content hierarchy remains clear.
- Icons must have consistent stroke/weight and accessible labels when meaning is not obvious.
- Preserve the approved G/crown/diamond logo source and creator credit; do not use placeholder/default launcher icon output as evidence of completion.
- Creator credit must remain exactly **Majid Naraghizadeh**, with a quiet visual hierarchy that does not compete with page content.

## 4. Navigation and page coverage

Create a route-to-state coverage matrix before editing page widgets. Required areas:
- Home/dashboard;
- Games landing, Mind Room and Brain Arena;
- Gold, rewards, store and purchase history;
- Profile and privacy controls;
- Settings, notification preferences and motion;
- Themes;
- Messaging;
- YOU & ME;
- Groups/channels/communities/pages when those features are actually enabled;
- Stories, live, voice/video and group calls only when their services are implemented;
- Support, report, block, moderation and management surfaces.

For each route, record: owner/data source, authentication requirement, online/local capability, loading/empty/offline/stale/error/restricted/success state, primary action, destructive action, accessibility label, RTL review, motion behavior and evidence link.

Do not display inactive future services as working controls. Clearly distinguish local-only, preview, disconnected and server-confirmed capabilities. Do not turn sample content into implied real users or live activity.

## 5. Reusable UX state model

Every data-driven page and independent content region must define:
- Initial loading: layout-stable skeletons matching real content; no fake balances, names, avatars or message bodies.
- Empty: explain what is absent and offer only a valid next action.
- No search results: distinguish from an empty account or disconnected service.
- Offline: show cached data as cached and pending writes as pending; never imply server confirmation.
- Stale: identify last synchronization where useful and offer a safe refresh.
- Error: human-readable, actionable, non-technical wording; preserve retry context.
- Permission denied: explain the missing permission and system-level control without repeated prompting.
- Authentication expired: preserve safe draft state while blocking private data/actions until re-authentication.
- Restricted/blocked: disclose only what the current user is allowed to know.
- Success: show only after authoritative operation success; distinguish queued, submitted, provider accepted and completed states.
- Destructive confirmation: explain scope and reversibility; prevent accidental duplicate submission.

Avoid endless spinners, false success, fabricated counts and ambiguous generic error pages.

## 6. Motion and particle-system delivery

The requested dynamic, animated, particle-based identity should be applied consistently without making every surface continuously animated.

### 6.1 Architecture priorities
1. Eliminate redundant ambient-light rendering where the global six-light overlay duplicates six lights already drawn by each page background.
2. Avoid one independent repeating animation controller per mounted route when a shared source or route-scoped lifecycle can safely serve the visible surface.
3. Ensure offstage/inactive routes stop ticking and dispose resources.
4. Keep particle painting isolated with repaint boundaries where they reduce unrelated redraws.
5. Provide standard and reduced-motion behavior; reduced motion removes nonessential drift, shimmer, parallax and decorative transitions.
6. Keep static gradients/surface styling attractive when motion is disabled or unsupported.
7. Make particle count, blur radius and animation frequency configurable by a quality profile only if later device profiling justifies it.
8. Do not use rapid flashing, intense pulsing or motion that obscures reading/touch targets.

### 6.2 Motion hierarchy
- Primary: brief state transitions that communicate navigation or completion.
- Secondary: restrained ambient particles and subtle surface movement.
- Optional: decorative shimmer/parallax, disabled under reduced-motion and low-quality modes.
- Never animate every card independently at high frequency.
- Respect OS animation preferences, app motion preference and widget lifecycle together; the most restrictive setting wins.

### 6.3 Performance acceptance (future, not run)
After explicit authorization, profile representative low-, mid- and high-tier Android devices. Record frame timing/jank, memory, battery/thermal behavior, controller count, raster cost and route lifecycle. Set numeric budgets only after baseline measurement; do not invent performance claims now.

## 7. Accessibility contract

- Semantic labels and roles for buttons, navigation, switches, images, progress, dialogs and status.
- Logical TalkBack traversal order, including RTL layouts.
- Visible keyboard/focus states where keyboard navigation applies.
- System font scaling without clipped controls or overlapping cards.
- Contrast checks for normal text, large text, icons, disabled controls and themed surfaces.
- Do not use color, animation or icon shape as the sole status signal.
- Provide text alternatives for decorative/meaningful images as appropriate.
- Motion reduction must remove nonessential animation, not hide content or state.
- Dialogs announce purpose and initial focus; focus returns to the initiating control on close.
- Error messages are associated with the relevant field/control and remain available to assistive technology.
- Touch targets and spacing support users with motor accessibility needs.
- Avoid time-limited interactions unless there is a clear user benefit and a way to extend/disable them.

## 8. RTL, Persian and localization

- Use direction-aware layout primitives and verify mixed Persian/Latin strings, email addresses, URLs, phone numbers, OTPs, dates, currency and identifiers.
- Keep Latin creator name **Majid Naraghizadeh** spelled exactly as approved and prevent bidirectional punctuation from reversing it.
- Test long Persian text, short labels, numerals, punctuation, emoji and mixed-script content.
- Ensure text entry cursor, selection handles, password visibility and validation messages behave correctly in RTL.
- Do not reverse brand marks, logos, media controls or directional icons whose meaning is not directional.
- Localize date/time and number presentation consistently; store canonical server values independent of display locale.
- Avoid hard-coded Persian strings in shared logic; use a single localization resource path for future languages.

## 9. Screen-specific polish sequence

### P0 — App shell and shared components
- Theme tokens, typography, spacing, surfaces and common controls.
- Global background/particle lifecycle and reduced-motion behavior.
- Navigation active/selected states and safe-area/inset behavior.
- Common loading, empty, offline, error and success components.

### P1 — Core daily surfaces
- Home/dashboard and Games landing.
- Profile and Settings.
- Themes and appearance previews.
- Preserve the six approved primary destinations and existing Messaging/YOU & ME placement.

### P2 — Interactive and high-trust surfaces
- Messaging: pending/sent/failed states, connection state and safe retry; do not imply attachment/realtime/push features until implemented.
- YOU & ME: distinguish sample/local from server-backed profile, follow, story or feed data.
- Gold/rewards/store: distinguish local preview from authoritative balance, purchase and entitlement; never use visual success alone as payment proof.

### P3 — Community and operational surfaces
- Groups/channels/pages, support, report/block and moderation.
- Notification center, media, calls and live features only when their backend/provider gates are met.
- Admin/management controls must reflect actual permissions and active services, not decorative placeholders.

### P4 — Final consistency pass
- Small-screen and large-font review.
- Dark/light and all approved theme variants.
- RTL and mixed-script review.
- Accessibility traversal and reduced motion.
- Loading/offline/error/restricted states.
- Asset/logo/launcher evidence after authorized build only.

## 10. Design-to-source file map (proposed; re-fetch before editing)

- `lib/main.dart`: app shell, route composition, navigation and global overlays.
- `lib/widgets/gapino_visual_background.dart`: particle painter/controller lifecycle and reduced-motion behavior.
- Theme-related files under `lib/`: semantic color/type/spacing tokens; exact file names must be confirmed from a fresh tree before edits.
- Existing page widgets: page-specific state coverage and semantic controls; preserve their current approved route positions.
- Localization resources (if present): centralized Persian/English strings and formatting.
- `assets/`: approved logo/background/icon sources; never overwrite originals without explicit asset review.
- `pubspec.yaml`: only if a dependency is separately approved; no dependency is selected or added by this plan.
- `docs/PROJECT_COMPLETION_INVENTORY.md`: record evidence level and remaining validation honestly.

This file map is a planning aid, not authorization to modify source/assets or dependencies.

## 11. Release experience and evidence governance

Use the release evidence levels from the release governance register:
- E0 specified;
- E1 implemented in source;
- E2 environment configured;
- E3 integrated;
- E4 verified;
- E5 operationally accepted.

Do not promote a UI capability based on design documentation alone. A route may be visually polished while its service is unavailable; the UI must state that truthfully. A successful build alone does not verify identity, private media, push, payment, backup restore or moderation.

Before any release decision, retain evidence for:
- scope, markets, legal/privacy disclosures and age-appropriate content/ad controls;
- identity, session, account recovery and access-control behavior;
- messaging, media, notification and social privacy;
- wallet/payment/reward integrity;
- game score and competitive integrity;
- accessibility, RTL, motion and device performance;
- infrastructure, monitoring, backup/restore, rollback and incident response;
- signing, artifact provenance and store declarations.

Every gate needs an accountable owner, dated evidence and explicit go/no-go decision. Unknown or unverified capabilities remain blocked or clearly labelled unavailable.

## 12. Future acceptance evidence (not performed)

After separate explicit authorization:
- every route is reviewed against the state matrix;
- Messaging and YOU & ME remain at approved locations;
- all approved themes maintain readable contrast and correct RTL;
- Persian/Latin mixed text and creator credit render correctly;
- system font scaling and TalkBack traversal remain usable;
- reduced-motion disables nonessential animation;
- inactive routes do not leave animation controllers running;
- redundant ambient blur layers are removed or justified by measured evidence;
- low/mid/high-tier device profiling is recorded;
- launcher icon and brand assets are visually inspected from the actual built artifact;
- offline, stale, permission, error and success states never misrepresent server truth;
- every visible action maps to a real enabled capability or is clearly marked unavailable;
- release evidence is recorded at the correct E0–E5 level.

These are future criteria only; none is marked passed.

## 13. Stop/go checklist

- [ ] Navigation and brand constraints remain unchanged.
- [ ] Route-to-state coverage matrix completed.
- [ ] Semantic design tokens and theme roles approved.
- [ ] Persian typography, RTL and mixed-script rules approved.
- [ ] Accessibility and reduced-motion behavior approved.
- [ ] Particle/ambient rendering architecture reviewed.
- [ ] Device performance budgets measured after authorization, not guessed.
- [ ] Local-only, preview and server-backed states are truthfully distinguished.
- [ ] Backend/provider gates for messaging, media, push and commerce are independently met.
- [ ] Release E0–E5 evidence and accountable sign-offs are recorded.
- [ ] Owner separately authorizes source changes and later verification.

If any item is unresolved, keep the relevant capability unavailable or explicitly labelled; do not claim release readiness.

## 14. Source documents reconciled

- `docs/COMPLETE_UX_STATES_ACCESSIBILITY_RTL_AND_VISUAL_CONSISTENCY_BLUEPRINT.md`
- `docs/VISUAL_ANIMATION_PERFORMANCE_STATIC_REVIEW.md`
- `docs/GAPINO_FINAL_EXECUTION_BLUEPRINT.md`
- `docs/RELEASE_CANDIDATE_EVIDENCE_REGISTER_AND_GO_NO_GO_GOVERNANCE.md`
- `docs/PROJECT_COMPLETION_INVENTORY.md`
- `docs/WP06_GAMES_PROGRESSION_COMPETITIVE_INTEGRITY_AND_REWARD_DELIVERY_SEQUENCE.md`
- `docs/WP07_NOTIFICATIONS_MEDIA_DEVICE_LIFECYCLE_AND_REALTIME_DELIVERY_SEQUENCE.md`

## 15. Explicit non-actions

Documentation-only. No Flutter/PHP source, widget, route, theme, asset, logo, dependency, Android configuration, database schema/data, migration, Auth, RLS, Storage, Realtime, provider, secret, workflow or production setting was changed. No tests, Flutter analysis, app execution, PHP/Composer command, SQL operation, profiling, workflow dispatch, APK/AAB build, deployment or store submission was performed. The user's hold remains active; `main` remains untouched.
