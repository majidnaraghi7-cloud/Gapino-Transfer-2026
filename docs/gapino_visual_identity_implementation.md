# Gapino visual identity implementation

## Approved visual direction
- Official brand mark: the user-provided red gemstone **G**, gold crown with red ruby, GAPINO wordmark, and the maker name `Majid Naraghizadeh`.
- Brand slogan is live UI text: Persian `در لحظه زندگی کن` and English `Live in the Moment`.
- Shared foundation: charcoal `#111214`, royal red `#8B001B`, bright red `#C8102E`, and champagne gold highlights.
- Approved destination identities: Home = champagne gold, Games = amethyst/electric violet, Gold & Rewards = emerald, Profile = rose quartz, Settings = sapphire, Themes = warm multicolor spectrum. Each page also has coordinated secondary and tertiary hues.
- The home page may feature a cinematic crimson-and-gold city backdrop. The background must not contain menus, buttons, slogans, fake balances, or profile portraits.
- The six primary destinations remain: Home, Games, Gold & Rewards, Profile, Settings, Themes. Discovery is an accessible feature from Home, not a seventh bottom-navigation destination.

## Shared background behavior
The reusable widget `lib/widgets/gapino_visual_background.dart` provides:
- A safe gradient fallback.
- Optional image rendering from `assets/gapino_home_background.webp`.
- A tint overlay so each page/theme can adjust contrast.
- Live slogan widgets, keeping text selectable/accessibility-friendly and preventing duplicated text in artwork.

## Page and theme matrix
| Surface | Treatment |
|---|---|
| Home | Crimson city artwork, subtle gold/red tint |
| Games | Darker red tint to keep game cards legible |
| Gold & Rewards | Warm gold tint |
| Profile | Neutral charcoal/red tint |
| Settings | Low-intensity charcoal tint |
| Themes | Theme-specific tint preview |
| Discovery (inside Home) | Uses the same shared backdrop with a distinct card layout |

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
- [ ] Run final APK build and integration checks only at the end of development.

The official logo asset and launcher-icon generation configuration are committed. The generated Android mipmap icons will be produced by the existing build workflow; no APK build or runtime test has been run in this development step.


## Page identity and motion implementation — 2027-01-01

- [x] Synced the approved six-page primary, secondary, and tertiary palettes onto a fresh branch based on the current `main`.
- [x] Applied page-specific ambient light sweeps and reduced-motion handling in the shared background widget.
- [x] Applied the page identity to the active page theme and added a restrained fade/slide/scale navigation transition.
- [x] Added widget coverage for distinct page palettes and the Games destination theme.
- [ ] Confirm CI on this current-main integration branch.
- [ ] Inspect visual contrast, animation smoothness, and responsive layout on the target Honor Android 12 device.
- [ ] Build and verify a release APK only after all required feature and device checks.
