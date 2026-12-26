# Gapino — Navigation, Visual System, Accessibility and UI Readiness Audit

Date: 2026-12-26  
Branch: `design/no-ci-completion`  
Method: read-only inspection of `lib/main.dart`, `lib/widgets/gapino_visual_background.dart`, asset tree and prior navigation/animation audits.

## Executive summary

The repository has a reusable branded background, a persisted motion preference, platform reduced-motion handling, a live accent-color theme and a consistent dark/red/gold visual foundation. The main remaining UI work is not simply adding more animation: it is resolving the product navigation structure, reducing duplicate rendering cost, verifying small-screen/accessibility behavior and confirming the final brand assets.

## Confirmed implementation

- Main app background uses a shared `GapinoVisualBackground` with a gradient, optional image asset, tint layer and particle painter.
- The background image asset `assets/gapino_home_background.webp` exists in the reviewed branch.
- The particle painter defines 24 particle positions and a six-color ambient-light palette.
- The app-level `GapinoLightShowOverlay` is mounted above the app navigator, so it can affect routes even when they use opaque scaffolds.
- The app stores a local `gapino_motion_effects` preference; the animation layer also checks `MediaQuery.disableAnimations` and `TickerMode`.
- The theme page has four locally persisted accent choices: gold, red, pink and orange. The selected accent is applied through a `ValueListenableBuilder` and theme controls.
- The current source tree includes `assets/gapino_launcher.png`, `assets/gapino_home_background.webp`, `assets/founder_avatar.jpg`, `assets/gapino_founder_full.jpg` and `gapino_logo_official.jpg`.

## Findings and blockers

### UI-01 — Primary navigation does not match the approved six-destination architecture

The active bottom bar has five entries: Home, Messaging, Discovery, Gold and Profile. Games are nested inside Discovery; Settings are in the end drawer; Themes are nested inside Settings. The approved product architecture specifies six primary destinations: Home, Games, Gold & Rewards, Profile, Settings and Themes.

**Impact:** the product's agreed information architecture and the current navigation disagree. Messaging and Discovery also remain important capabilities, so simply removing them would silently discard product scope.

**Required decision:** design a six-destination primary navigation and explicitly decide where Messaging, Discovery and YOU & ME live (for example, a secondary hub/drawer or a clearly structured Home/Discovery surface). Do not implement a replacement until this routing map is approved.

### UI-02 — Ambient lighting is drawn twice

The global `GapinoLightShowOverlay` draws six blurred ambient lights. Each `GapinoVisualBackground` particle painter independently draws another six blurred lights, in addition to its 24 particles. The global overlay and page backgrounds can therefore duplicate the same lighting treatment.

**Impact:** unnecessary blur and repaint work. Exact frame time, GPU load and battery cost are unknown because profiling is prohibited under the current hold.

**Required direction:** choose one owner for the six-light wash, preserve the intended multicolor appearance, and retain particle movement only where it adds distinct value.

### UI-03 — Multiple page backgrounds can own independent animation controllers

Every mounted `_GapinoParticleLayer` owns a repeating controller; the global light overlay owns another controller. Route stacks and nested pages may therefore keep more than one animation active depending on navigation lifecycle.

**Impact:** avoidable animation work may accumulate when routes remain mounted. The number of concurrently active controllers and actual device impact have not been measured.

**Required direction:** use a shared animation source or ensure offstage/inactive routes stop ticking. Preserve `TickerMode`, system reduced-motion support and the user switch.

### UI-04 — Brand image and launcher asset still need final visual verification

The asset tree contains a launcher PNG and official logo JPG, and the home background image is present. Static tree inspection cannot confirm the visual crop, transparency, legibility at launcher sizes, exact approved logo composition or consistency between app icon, splash and in-app brand surfaces.

**Required direction:** inspect the actual rendered assets at target densities and confirm one approved master logo plus its launcher/splash derivatives. Do not treat file presence as visual approval.

### UI-05 — Responsive layout and accessibility remain unverified

The existing source has some useful tooltip labels and reduced-motion behavior, but the reviewed audits still leave small-screen clipping, text scaling, RTL layout, contrast, semantic labels, focus order and touch-target coverage for final review.

**Impact:** a page can look correct at one viewport and still clip or become difficult to use with larger text, screen readers or compact devices.

**Required direction:** establish a screen-size and accessibility review matrix. Check long Persian labels, English maker-name placement, dialog sizing, navigation labels, text scaling and touch targets. Keep animation decorative and never let it compete with interactive content.

### UI-06 — Theme catalogue and brand-color rules need a product decision

The current choices are gold, red, pink and orange, while the fixed brand identity remains dark with red and gold accents. The theme page says the background and red/gold identity remain fixed while the accent changes.

**Impact:** the distinction between a full theme and an accent-color variation is not explicit.

**Required direction:** decide whether these are four accent palettes or four complete themes. Document which colors may change and which brand colors remain invariant; check contrast for every allowed pairing.

### UI-07 — Settings currently represent local preferences, not service controls

Notification and sound switches save local preferences; they do not prove push delivery or server notification settings. The motion switch is a real local accessibility preference.

**Required direction:** label local-only controls precisely until push services are integrated. Keep motion and reduced-animation controls available independently of account sign-in.

## Recommended implementation order

1. Approve a complete route map for six primary destinations plus Messaging, Discovery and YOU & ME.
2. Finalize the theme model: accent-only palettes or complete themes, with explicit invariant brand colors.
3. Consolidate ambient lighting and animation ownership; stop inactive route animation.
4. Verify logo, launcher, splash and background assets visually at target sizes.
5. Complete responsive, RTL, text-scale, contrast, semantic-label and touch-target review.
6. Wire notification settings to a real push-token and preference lifecycle only after identity and notification infrastructure are ready.
7. Run device profiling and UI/accessibility tests only after the owner explicitly lifts the current hold.

## Acceptance criteria

- The six approved primary destinations are reachable directly and the location of Messaging, Discovery and YOU & ME is documented.
- No core capability disappears during navigation cleanup.
- One intentional ambient-light layer is rendered per visible surface; inactive routes do not keep unnecessary animation loops running.
- Reduced motion works both from the OS preference and the in-app setting.
- Every approved theme has verified contrast and readable Persian/English text.
- The approved logo renders correctly in-app, launcher and splash contexts.
- Layout remains usable at compact widths and increased text scales, with RTL and accessible labels verified.
- Local preferences are never presented as proof of server-side push or account synchronization.

## Non-actions and verification boundary

This audit is source/tree inspection only. No app source, image asset, theme, setting, route, database, backend, workflow or account was changed. No screenshot rendering, image inspection, Flutter test, Flutter analysis, app execution, device profiling, PHP/Composer command, migration, deployment or APK/AAB build was performed.

The current APK workflow was re-read before the documentation-only update. Its push branches are `main` and `feature/premium-gapino-redesign`, its pull-request target is `main`, and the documentation path is outside its app/build path filters. No workflow was dispatched. Work remains on `design/no-ci-completion`; `main` remains untouched.
