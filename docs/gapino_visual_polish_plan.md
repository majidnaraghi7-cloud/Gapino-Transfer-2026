# Gapino visual polish — execution and acceptance

**Working branch:** `work/gapino-visual-polish-2026-12-31`  
**Base branch:** `work/gapino-six-axis-2026-12-29`  
**Repository visibility:** Public (preserve)  
**Release boundary:** No merge to `main`, APK distribution, or publication without explicit approval.

## Non-negotiable brand rules

- Preserve the approved Gapino logo artwork exactly: red gemstone G, gold crown/ruby, wordmark, and creator-name artwork. Do not redraw, crop destructively, recolor, distort, or replace the source.
- Retain the shared charcoal luxury foundation and the user-approved distinct page identities: Home = champagne gold, Games = amethyst/electric violet, Gold & Rewards = emerald, Profile = rose quartz, Settings = sapphire, Themes = a warm multicolor spectrum. Coordinated secondary/tertiary accents may support each page; do not collapse them back into one global red/gold accent.
- Keep all UI text, labels, balances, buttons, menus, and profile content as real app UI; never bake them into background artwork.
- Preserve the six primary destinations and all existing working flows. Do not add product sections as a design excuse.
- Motion must be subtle, purposeful, interruptible where practical, and inexpensive on mid-range Android devices. Page changes may use fade + slide + scale depth; ambient light sweeps must follow the active page identity.
- Accessibility and legibility take priority over glow, blur, gradients, and decorative depth.

## Shared visual system

- Dark charcoal foundations with layered crimson surfaces and restrained champagne-gold highlights.
- Consistent rounded geometry, fine warm borders, restrained elevation, and clear foreground/background separation.
- Unified Material 3 treatment for app bars, navigation, cards, dialogs, dividers, text fields, primary actions, and outlined actions.
- Typography hierarchy: strong page title, readable section title, quiet supporting copy, and high-contrast action labels.
- Keep the existing custom vector navigation icon family crisp at Android densities; selected state should be clear without oversized animation.

## Surface-by-surface review

| Surface | Required visual treatment | Acceptance condition |
|---|---|---|
| Home | Official logo, live bilingual slogan, crimson cinematic backdrop, restrained gold lighting | Logo remains untouched; content remains legible at narrow and large widths |
| Games | Dark ruby atmosphere and distinct game cards | Only Mind Room and Brain Arena; cards and controls remain readable |
| Gold & Rewards | Champagne-gold emphasis on charcoal, clear plan/coin hierarchy | Prices, balances, and purchase states are readable and not confused with decoration |
| Profile | Warm charcoal/ruby, clear identity and account state | Avatar, name, profile actions and status remain distinct |
| Settings | Quiet charcoal with warm accents | Low visual noise; settings remain easy to scan |
| Themes | Brand-consistent previews | Preview colors do not break core text contrast or logo fidelity |
| Chat | Clear message ownership, readable bubbles, obvious composer and send state | Long messages, errors, and loading states remain readable |
| Stories | Strong media framing and simple publishing controls | Image crop, loading, expiry, and empty states are visually clear |
| Ads | Clear preview, form hierarchy, package selection, and campaign status | Image and ad text remain separate; duration/price come from server |
| Admin | Calm, high-contrast review interface | Pending/approved/rejected states are distinguishable without relying on color alone |

## Motion and assets

- Existing Flutter animations may be retained when they clarify transitions or selection.
- Use Rive/Lottie only for small, purposeful interactions (for example, a lightweight state transition or an existing brand sparkle); do not add a dependency merely for decoration.
- Qolaba-generated assets must be reviewed at actual device scale before integration. Do not accept soft, stretched, watermarked, or inconsistent artwork.
- The current home WebP is documented as a first-pass mobile background. Replace it only with a verified high-resolution export, optimized for Android and without embedded UI.
- Do not spend credits or subscribe to a paid service as part of this work without explicit approval.

## Current implementation record

- [x] Created an isolated visual-polish branch from the current six-axis development branch.
- [x] Replaced the one-family accent system with six user-approved page identities and coordinated secondary/tertiary hues.
- [x] Applied shared Material 3 styling to app bars, navigation labels, cards, dialogs, dividers, primary buttons, outlined buttons, and fields.
- [x] Added page-specific ambient multicolor light sweeps and a restrained fade/slide/scale tab transition.
- [x] Reduced excess card glow while retaining the premium layered surface treatment.
- [x] Updated the visual identity implementation record.
- [x] Respect Android's reduced-animation accessibility setting for ambient background and slogan effects.
- [x] Give story media a consistent 4:5 frame with a clear loading and failure treatment.
- [x] Add a live 16:9 ad-image preview and visual previews in the user's ad list.
- [x] Refine chat bubbles, message width, and the composer surface for small-screen readability.
- [ ] Inspect all target pages at narrow, standard, and large Android widths.
- [ ] Verify page identity consistency across active navigation, cards, buttons, ambient light, and nested routes.
- [ ] Inspect contrast in each supported theme and system font scale.
- [ ] Review and integrate verified high-resolution artwork where needed.
- [ ] Review motion on a mid-range Android device and honor reduced-motion preferences.
- [ ] Run Flutter analysis and widget tests after visual implementation; no APK build is part of this pass.
- [ ] Verify launcher mipmaps in a final approved build.

## Safety

This pass is visual-only. Do not alter authentication, chat permissions, payment logic, wallet balances, ad prices, admin bindings, production database settings, or live user data. Do not merge to `main` or publish an APK as part of this work.


## Fine-detail pass — 2026-12-31

- Ambient light and slogan glow now honor the platform's reduced-animation preference, avoiding continuous decorative motion when the user requests less animation.
- Story images use a consistent portrait frame and calm loading/error surfaces.
- The ad editor shows a live landscape preview for HTTPS image links, and saved ads use consistent preview cards.
- Chat bubbles now use responsive width, restrained ownership styling, and a more integrated rounded composer.
- These are source-level UI changes only. Device rendering and Flutter analysis remain unverified until the CI workflow is available and run.


## Approved page-identity update — 2027-01-01

The previous single-family crimson/ruby/champagne restriction is superseded by the user's approval of distinct color identities for each primary destination. The shared charcoal foundation, official logo fidelity, legibility, and performance requirements remain unchanged. Current mapping: Home/champagne, Games/amethyst, Gold & Rewards/emerald, Profile/rose, Settings/sapphire, Themes/multicolor. The page-specific palette is implemented in the visual branch and remains subject to device review.
