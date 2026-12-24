# Gapino Visual System — Godot Reference Brief

Status: design specification committed; source reference images are visible in the ChatGPT conversation but have not yet been copied as binary assets into this repository.

## Source references
- Reference A (six-screen composite): primary composition, hierarchy, color language, premium materials, and navigation reference. Use the six panels as the layout guide for Home, Games, Gold & Rewards, Profile, Settings, and Themes.
- Reference B (extruded RETRO lettering): typography treatment reference only. Do not copy its word, gray background, or watermark into Gapino.

When the image files are added to this folder, use these filenames:
- `gapino-six-screen-layout-reference.png`
- `extruded-3d-type-reference.jpg`

## Brand lockup
- Primary mark: glossy dimensional red capital G, gold crown, gold orbital crescent/ring, restrained warm glow.
- Product name: Gapino, gold dimensional lettering.
- Persian slogan: «گپینو؛ فراتر از یک اپلیکیشن»
- English slogan: “Gapino — Beyond an App”
- Creator credit, exact Latin spelling: **Majid Naraghizadeh**.
- Show “Majid Naraghizadeh” on every major app/game page in a consistent, unobtrusive brand signature/footer or compact creator plaque. Keep it legible; never let it compete with page titles or controls.

## Six-screen composition
1. Home: centered hero logo and bilingual slogan; city-at-night / illuminated premium platform backdrop; creator plaque; four shortcut tiles; bottom navigation.
2. Games: two large cinematic game cards for Speed Race and Mystery Case; realistic game artwork, readable titles, clear start actions; trophy/challenge feature panel below.
3. Gold & Rewards: prominent gold chest and coin balance; clear add-coins action; premium tier cards; daily reward panel. Keep all prices and balances as live app data, not baked into artwork.
4. Profile: portrait medallion with gold crown/laurel treatment; creator/user name; concise stats; details and settings actions. Do not bake sample scores into static art.
5. Settings: dark premium panel with violet/purple light accents; clear rows, icons, toggles, language and privacy actions.
6. Themes: four large visual theme previews (gold, pink, red, orange); selected state obvious; apply action.

## 3D typography rules
- Use real depth/extrusion for the brand wordmark, major page headings, game titles, and hero slogan where supported by the scene.
- Use bevel/highlight, controlled metallic or enamel materials, soft contact shadows, and restrained bloom. Avoid flat gray text with a generic hard black shadow.
- For Persian, use a font with correct shaping and right-to-left layout. Validate joining, punctuation, and line direction in the actual Android build before acceptance.
- Body copy, labels, prices, and small controls should remain crisp, high-contrast UI text. Give them subtle layered depth only; do not extrude every small label.
- Keep creator credit in English exactly as “Majid Naraghizadeh” on all six major screens and game overlays where space permits.

## Realistic image direction
- Prefer bespoke, high-resolution cinematic artwork over generic icon packs or primitive placeholder meshes.
- Speed Race: realistic red sports car, reflective wet/neon city circuit, cinematic but readable composition.
- Mystery Case: atmospheric detective scene, realistic evidence case, investigator silhouette, warm practical lights and cool blue ambience.
- Gold: physically plausible metallic gold, detailed chest/coins, controlled specular highlights.
- Themes: distinct premium material/light treatments, not merely recolored flat rectangles.
- Use images as background/card art with safe text zones; do not bake interactive labels, coin amounts, ratings, or buttons into the images.

## Performance and accessibility
- Provide Low / Balanced / High visual profiles. Use compressed textures, mipmaps, limited transparent layers, restrained bloom/particles, baked/static lighting where possible, and minimal real-time shadow casters.
- Keep UI responsive and readable on low-end Android devices; avoid excessive full-screen blur, glow, and overdraw.
- All actions, labels, balances, and navigation remain real Godot/Flutter UI elements; reference images are guides, not flattened full-screen screenshots.

## Acceptance checklist
- [ ] Six screens follow the reference hierarchy and visual language.
- [ ] Real 3D G logo and dimensional Gapino wordmark.
- [ ] Persian and English slogan on Home.
- [ ] “Majid Naraghizadeh” appears consistently on every major page.
- [ ] 3D/extruded hero typography renders correctly, including Persian shaping.
- [ ] Realistic game/card art replaces placeholder primitives.
- [ ] Low/Balanced/High profiles tested on representative Android hardware.
- [ ] No static artwork contains fake balances, ratings, buttons, or sample account data.
- [ ] Visuals are verified in the integrated Android app, not only in the Godot editor.
