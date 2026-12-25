# Gapino visual identity implementation

## Approved visual direction
- Official brand mark: the user-provided red gemstone **G**, gold crown with red ruby, GAPINO wordmark, and the maker name `Majid Naraghizadeh`.
- Brand slogan is live UI text: Persian `در لحظه زندگی کن` and English `Live in the Moment`.
- Main palette: charcoal `#111214`, royal red `#8B001B`, bright red `#C8102E`, and gold `#D6AD55`.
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

The binary assets have **not yet been committed to this repository**. Before enabling the image in the app, add the WebP path under Flutter's `assets:` section in `pubspec.yaml`.

## Acceptance checklist
- [ ] Commit the supplied official logo as a binary asset.
- [ ] Configure the real Android launcher icon from the official logo.
- [ ] Add the optimized background asset to the repository and `pubspec.yaml`.
- [ ] Integrate the shared background behind all six primary pages.
- [ ] Keep existing 3D menus/cards and interactive controls unchanged.
- [ ] Add the slogan as live text on Home and relevant brand surfaces.
- [ ] Add the Discovery entry on Home without creating a seventh primary tab.
- [ ] Verify contrast at three screen sizes and in all four themes.
- [ ] Run final APK build and integration checks only at the end of development.

No APK build or runtime test has been performed as part of this visual preparation.
