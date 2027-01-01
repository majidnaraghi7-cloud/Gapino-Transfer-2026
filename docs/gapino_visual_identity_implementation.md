# Gapino visual identity implementation

## Approved visual direction
- Official brand mark: the user-provided red gemstone **G**, gold crown with red ruby, GAPINO wordmark, and maker name `Majid Naraghizadeh`.
- Brand slogan is live UI text: Persian `در لحظه زندگی کن` and English `Live in the Moment`.
- Shared foundation: charcoal `#111214`, royal red `#8B001B`, bright red `#C8102E`, and champagne-gold highlights.
- The six primary destinations remain Home, Games, Gold & Rewards, Profile, Settings, and Themes. Discovery remains an accessible feature from Home, not a seventh bottom-navigation destination.
- Each destination has a distinct primary accent plus coordinated secondary and tertiary hues:
  - Home: champagne gold `#E4BD69`; secondary `#8C6A2B`; tertiary `#FFE8A6`.
  - Games: amethyst `#B69CFF`; secondary `#4C8DFF`; tertiary `#58E0E8`.
  - Gold & Rewards: emerald `#55D6A5`; secondary `#E4C36B`; tertiary `#B8F28B`.
  - Profile: rose quartz `#FF91B5`; secondary `#B94C78`; tertiary `#FFC2A6`.
  - Settings: sapphire `#77BDFB`; secondary `#C4D7F2`; tertiary `#B1F0FF`.
  - Themes: warm spectrum `#FFB86B`; secondary `#B875FF`; tertiary `#65DCC8`.
- The Home page may feature cinematic crimson-and-gold city artwork. Background artwork must not contain menus, buttons, slogans, fake balances, or profile portraits.

## Shared background and motion
The reusable widget `lib/widgets/gapino_visual_background.dart` provides:
- A safe dark gradient fallback and optional optimized image asset.
- Per-page tint overlay, ambient radial lighting, and a slow moving light sweep using the active page's three palette hues.
- Reduced-motion handling through Flutter's `MediaQuery.disableAnimations`.
- Live slogan text, keeping it accessible and preventing duplicated wording in artwork.
- Decorative layers ignore pointer input; the original page widgets remain above the background.

The main navigation applies the selected page's accent colors to the local page theme and uses a restrained fade/slide/scale transition. Existing page content and interactive controls are retained.

## Page and theme matrix
| Destination | Primary identity | Additional treatment |
|---|---|---|
| Home | Champagne gold | Crimson city artwork with gold/red ambient light |
| Games | Amethyst / violet | Electric-blue and cyan highlights |
| Gold & Rewards | Emerald | Gold and soft-lime highlights |
| Profile | Rose quartz | Berry and warm-peach highlights |
| Settings | Sapphire | Pale-blue and ice-cyan highlights; lower image opacity |
| Themes | Warm spectrum | Violet and teal highlights |
| Discovery (inside Home) | Home identity | Shared backdrop with its own card layout |

## Asset package
- Optimized background: `assets/gapino_home_background.webp`, registered in `pubspec.yaml`.
- Source artwork: `assets/gapino_home_background_source.png` (kept as source material where present).
- Official logo asset: `gapino_logo_official.jpg`; Home header and launcher-icon generator use the same source.
- The previous mismatched `gapino_logo_full.png` asset is retired.
- The optimized background is a compact first-pass mobile asset; inspect sharpness on the target device before release.

## Acceptance checklist
- [x] Preserve the official logo artwork and use the same source for Home and launcher-icon generation.
- [x] Add the compact background asset and register it in `pubspec.yaml`.
- [x] Integrate the shared background behind all six primary tabs.
- [x] Keep existing 3D menus/cards and interactive controls in place.
- [x] Add the slogan as live text on Home and Discovery.
- [x] Add Discovery on Home without creating a seventh primary tab.
- [x] Apply six distinct primary palettes with coordinated secondary and tertiary hues.
- [x] Add page-specific ambient light sweeps and reduced-motion handling.
- [x] Apply page identity to the active page theme and add restrained navigation transitions.
- [x] Add widget coverage for distinct page palettes and the Games destination theme.
- [x] GitHub Actions CI passed on the current-main integration branch (Dart analysis and Flutter tests; run 53121389808).
- [ ] Generate and visually verify Android launcher mipmap icons during the final Android build.
- [ ] Inspect contrast at multiple screen sizes and in all four themes.
- [ ] Inspect animation smoothness, frame pacing, and responsive layout on the target Honor Android 12 device.
- [ ] Run final APK build and integration checks only after all required feature and device checks.

## Current integration status — 2027-01-01
The six-page visual identity is on branch `work/gapino-visual-sync-main-2027-01-01`, based directly on the current `main` baseline. PR #29 remains open, draft, and unmerged. CI run 53121389808 completed successfully, including Dart analysis and Flutter tests. No APK build, production change, migration, or deployment is included. Physical-device visual, contrast, and frame-pacing verification remains outstanding.
