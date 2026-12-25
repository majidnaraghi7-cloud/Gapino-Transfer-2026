# Gapino — Binding Visual Reference Record

Status: USER-APPROVED / MANDATORY
Date recorded: 2026-12-25
Reference files supplied in the conversation:
- Reference 01: 1536x1536 montage of six Gapino mobile screens (home, games, Gold & Rewards, profile, settings, themes).
- Reference 02: 1536x1536 close-up of extruded 3D lettering on a charcoal background (RETRO sample). This defines the dimensional typography treatment, not the Gapino wordmark itself.

These are the controlling visual references for all future implementation and review. Do not replace them with a merely similar palette or an independently invented layout.

## Reference 01 — screen-by-screen visual requirements

### Home
- Near-black premium city/night background with warm gold light trails and illuminated platform.
- Red dimensional G emblem, gold crown, gold GAPINO wordmark.
- Persian descriptor and English supporting line.
- Founder identity card with portrait slot, exact Latin name "Majid Naraghizadeh", founder/creator role.
- Four prominent quick-action tiles: Games, Gold & Rewards, Marketplace, Other sections.
- Bottom navigation: Home, Messages, Achievements, Profile.
- Notification and settings affordances in the top corners.

### Games
- Dedicated page with back affordance, title, and game icon.
- Two large, rich illustrated cards: Speed Race and Mystery Case.
- Each card has title, Persian descriptor, rating treatment, and clear start action.
- A highlighted rewards/challenges banner below the cards.
- This is a separate page, not merely two cards embedded in a generic six-button dashboard.

### Gold & Rewards
- Dedicated gold/black page with luminous treasure chest illustration.
- Wallet balance panel and a prominent coin top-up action.
- Three premium offer cards: Golden Premium, Ruby Premium, Pink Premium.
- Daily reward banner.
- Any currency, purchase, or reward operation must be connected to real app logic; artwork alone is not functional.

### Profile
- Dedicated red/black page.
- Circular founder/user portrait treatment, gold crown and laurel frame.
- Exact Latin display name "Majid Naraghizadeh".
- Persian role/description and three stat tiles (points, achievements, Gold membership).
- More information and settings actions.

### Settings
- Dedicated dark page with vivid purple accent lighting.
- Individual rows for notifications, visual themes, sound, language, privacy, and About Gapino.
- Toggles and navigation affordances must work, persist, and reflect actual settings.

### Themes
- Dedicated page with four large preview cards: Gold, Pink, Dark Red, Orange.
- Selected state clearly marked.
- Selection action applies the theme across all screens and persists.

## Reference 02 — 3D typography treatment
- Visible extrusion/depth behind the front face; not a flat glyph with a drop shadow.
- Beveled or softened front edges, reflective highlights, controlled metallic material.
- Directional cast shadows that reinforce actual depth.
- Use this treatment for the Gapino wordmark, key headings, and selected prominent labels.
- Preserve readability and Persian shaping. If the chosen 3D text mesh/font pipeline cannot shape Persian correctly, use a verified shaping-capable path; do not silently substitute broken glyph order or detached characters.

## Shared art direction
- Premium black/charcoal base with red, white/ivory, metallic gold.
- Pink and purple are accent colors where shown in the reference; orange is a selectable theme.
- Glossy layered cards, clear edge highlights, controlled bloom/glow, dimensional icons, realistic lighting and shadows.
- The six dedicated pages must retain the visual hierarchy and composition shown in Reference 01.
- Exact maker name everywhere: "Majid Naraghizadeh".
- Persistent slogan: "در لحظه زندگی کن" / "LIVE IN THE MOMENT".

## Implementation and acceptance gates
1. Godot is the primary renderer for the user-facing interface. Flutter is allowed as a platform/service bridge, not as the visible substitute UI.
2. Build the six dedicated pages and navigation in Godot 3D. UI panels, cards, icons, and text treatment must have real depth/material geometry where specified.
3. Keep the two existing game experiences and connect the Games page to them.
4. Connect all visible actions to working account, settings, messaging, marketplace, wallet/reward, and theme behavior. If a backend feature is not available, mark it clearly as pending rather than faking success.
5. Check responsive portrait layout, safe areas, touch targets, Persian typography, app lifecycle, and Android performance.
6. Verify Godot scene parsing, Android integration/export, APK artifact, installability, and real-device behavior before calling the work complete.
7. Do not claim pixel-accurate matching until the supplied references have been directly compared against a running build.

## Release review checklist
- [ ] Six distinct screens match Reference 01 composition.
- [ ] Dimensional G + crown and Gapino identity.
- [ ] 3D extruded typography follows Reference 02.
- [ ] Four theme previews and persistent theme switching.
- [ ] Working controls and service integrations.
- [ ] Both game cards launch the correct games.
- [ ] Android APK built and artifact verified.
- [ ] Real-device smoke test completed.
