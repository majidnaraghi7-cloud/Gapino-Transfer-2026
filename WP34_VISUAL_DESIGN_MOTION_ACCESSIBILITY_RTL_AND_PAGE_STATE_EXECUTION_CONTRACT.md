# Gapino — WP-34 Visual Design, Motion, Accessibility, RTL and Page-State Execution Contract

## 1. Boundary

Reconciles WP-08 and the complete UX/accessibility blueprint. This contract specifies a page-by-page visual execution standard; it does not claim that every route currently meets it. No visual source or asset is changed here.

## 2. Brand and navigation invariants

- Preserve red, white and gold identity and approved G/crown/diamond logo direction.
- Show creator name exactly as `Majid Naraghizadeh` in approved brand/about placements.
- Preserve the six approved primary destinations: Home, Games, Gold & Rewards, Profile, Settings and Themes.
- Preserve the existing Messaging and YOU & ME placements; do not move or remove them.
- Preserve page background imagery while maintaining contrast and not obscuring controls.

## 3. Shared visual tokens

Define semantic tokens for primary/secondary/accent colors, surfaces, borders, elevation, typography, spacing, radii, focus, selected/disabled/error/success states and overlay scrims. Avoid one-off hard-coded colors in page widgets. Gold effects must not reduce text contrast or imply a real-money balance where none exists.

## 4. Motion and particle behavior

Use motion to clarify hierarchy and state transitions, not as constant distraction. Shared particle/ambient effects must have bounded count, lifecycle and repaint scope. Pause offscreen/inactive routes; avoid duplicate animation controllers and repeated expensive blur layers. Provide reduced-motion and disable-animation preferences, respecting system accessibility settings. Motion must not block taps, focus or screen readers.

## 5. Page-state coverage

Every remote page must define:
- Initial loading and skeleton.
- Empty state with meaningful next action.
- Offline state with local/remote distinction.
- Stale cached state and refresh.
- Permission denied/OS permission unavailable.
- Validation and server errors with recovery.
- Success confirmation tied to server acknowledgement.
- Disabled/unavailable feature explanation.

Apply to Home, Games, Gold, Profile, Settings, Themes, Messaging, YOU & ME, Groups, Marketplace, Notifications, Support, Privacy and Security. No false success for queued or unconfirmed writes.

## 6. Persian, RTL and mixed scripts

Use directional layout primitives, not hardcoded left/right assumptions. Test Persian numerals policy, punctuation, phone numbers, Latin creator name, URLs, codes, currency and mixed-language text. Keep icon direction semantically correct. Avoid mirrored brand marks or logos.

## 7. Accessibility

Support TalkBack labels, logical traversal, visible focus, adequate contrast, scalable text, touch target size, keyboard/assistive input where applicable, non-color status cues and reduced motion. Charts and game status must have text equivalents. Announce state changes without repeatedly interrupting.

## 8. Page-level delivery sequence

1. Design tokens and shared typography.
2. App shell, navigation and background layers.
3. Reusable cards, buttons, dialogs, forms and state components.
4. Home and core daily surfaces.
5. Games and interactive controls.
6. Gold, profile, settings and themes.
7. Messaging and YOU & ME without moving them.
8. Groups, marketplace, notifications, support, privacy and security.
9. Small-screen, large-text, RTL and reduced-motion pass.

## 9. Performance acceptance — future only

Measure frame stability, memory, raster/repaint cost, animation controller count, image decode/cache behavior and route lifecycle on representative low/mid-range Android devices. Static code inspection cannot prove runtime performance. No measurements or tests are run here.

## 10. Acceptance evidence

Capture route screenshots at agreed device sizes; test TalkBack, large text, RTL, reduced motion, contrast and focus; verify background does not obscure interactions; compare visual regression after each shared-widget change. Record device/build identifiers and known limitations.

## 11. Stop/go and non-actions

Do not replace approved logo assets or alter navigation without owner approval. Do not claim accessibility or performance pass without device evidence. No source/assets/theme/user settings/tests/build/runtime changed.