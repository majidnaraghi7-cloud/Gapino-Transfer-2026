# Gapino visual identity implementation

## Approved visual direction
- Official brand mark: the user-provided red gemstone **G**, gold crown with red ruby, GAPINO wordmark, and the maker name `Majid Naraghizadeh`.
- Brand slogan is live UI text: Persian `در لحظه زندگی کن` and English `Live in the Moment`.
- Main palette: charcoal `#111214`, royal red `#8B001B`, bright red `#C8102E`, and champagne gold `#D6AD55`.
- The user approved a distinct premium hue family for each primary destination while retaining the shared charcoal luxury foundation: Home = champagne gold, Games = amethyst/electric violet, Gold & Rewards = emerald, Profile = rose quartz, Settings = sapphire, Themes = a warm multicolor spectrum. Secondary and tertiary hues are coordinated per page rather than applied as one global accent.
- The home page may feature a cinematic crimson-and-gold city backdrop. The background must not contain menus, buttons, slogans, fake balances, or profile portraits.
- The six primary destinations remain: Home, Games, Gold & Rewards, Profile, Settings, Themes. Discovery is an accessible feature from Home, not a seventh bottom-navigation destination.

## Shared background behavior
The reusable widget `lib/widgets/gapino_visual_background.dart` provides:
- A safe gradient fallback.
- Optional image rendering from `assets/gapino_home_background.webp`.
- A tint overlay so each page/theme can adjust contrast.
- Live slogan widgets, keeping text selectable/accessibility-friendly and preventing duplicated text in artwork.

## Page and theme matrix
| Surface | Identity and treatment |
|---|---|
| Home | Champagne gold accents over the shared charcoal/crimson foundation |
| Games | Amethyst and electric-violet accents; dark surfaces preserve game-card contrast |
| Gold & Rewards | Emerald accents with coordinated gold highlights |
| Profile | Rose-quartz / rose-gold accents over charcoal |
| Settings | Sapphire-blue accents with cool silver-blue support |
| Themes | Warm multicolor spectrum with coordinated secondary and tertiary hues |
| Discovery (inside Home) | Retains the Home identity and uses a distinct card layout |

## Asset package
The generated background package is prepared separately as `gapino_visual_package.zip`. It contains:
- `assets/gapino_home_background.webp` (optimized mobile background)
- `assets/gapino_home_background_source.png` (full-resolution source)

The optimized background WebP is now committed at `assets/gapino_home_background.webp` and registered in `pubspec.yaml`. The user-approved logo image is committed as `gapino_logo_official.jpg`; the Home header and Flutter launcher-icon generator both use this exact same asset. The previous mismatched `gapino_logo_full.png` asset is retired. The background file is a compact first-pass mobile asset; replace it with a higher-resolution optimized export before release if visual inspection shows softness on larger screens.

## Acceptance checklist
- [x] Replace the mismatched legacy logo with the exact user-provided crown, ruby G, GAPINO wordmark, and maker-name artwork.
- [x] Point the Home header and launcher-icon generator to the same official logo source.
- [ ] Generate and visually verify Android launcher mipmap icons during the final Android build stage.
- [x] Add the compact background asset to the repository and `pubspec.yaml`.
- [x] Integrate the shared background behind all six primary tabs.
- [x] Keep existing 3D menus/cards and interactive controls in place.
- [x] Add the slogan as live text on Home and Discovery.
- [x] Add the Discovery entry on Home without creating a seventh primary tab.
- [ ] Verify contrast at three screen sizes and in all four themes.
- [x] Give all six primary tabs their approved independent color identities while preserving the common dark luxury foundation.
- [x] Apply a consistent premium Material 3 treatment to app bars, navigation labels, cards, dialogs, dividers, and primary/outlined buttons.
- [ ] Replace the first-pass home backdrop with a higher-resolution art export after visual inspection; do not alter the approved logo artwork.
- [ ] Complete Qolaba-produced visual asset review and Flutter integration; use Rive/Lottie only where motion improves clarity and does not reduce performance.
- [ ] Run final APK build and integration checks only at the end of development.

The official logo asset and launcher-icon generation configuration are committed. The generated Android mipmap icons will be produced by the existing build workflow; no APK build or runtime test has been run in this development step.


## Visual polish pass — 2026-12-31

- Work is isolated on `work/gapino-visual-polish-2026-12-31`; the public repository and `main` are untouched.
- The shared Material 3 theme now applies a consistent premium treatment to navigation, app bars, cards, dialogs, dividers, buttons, and form fields.
- Historical note: the first visual polish pass temporarily unified the six tab accents into a single crimson/ruby/champagne family. This was superseded on 2027-01-01 when the user approved distinct premium hue families for each destination; see the current page-identity matrix below.
- Existing page layouts, approved logo artwork, app navigation, and feature behavior were preserved. This pass does not claim that generated art, animation assets, device contrast, or final runtime rendering have been visually verified.
- No APK was built and no production settings or data were changed.


## Page identity and motion pass — 2027-01-01

- [x] Apply independent primary, secondary, and tertiary accent palettes to Home, Games, Gold & Rewards, Profile, Settings, and Themes.
- [x] Carry each page identity into active navigation labels, selected indicators, primary actions, and the ambient lighting layer.
- [x] Add a restrained multicolor light sweep whose hues follow the active page.
- [x] Upgrade tab changes from fade/slide to a restrained fade + slide + scale transition.
- [x] Preserve reduced-motion behavior in the ambient background and slogan animation.
- [ ] Verify visual quality, contrast, and frame pacing on the target Honor Android 12 device; source changes and CI do not replace device inspection.
- [ ] Replace or retain the first-pass background only after reviewing its sharpness on the target device.
