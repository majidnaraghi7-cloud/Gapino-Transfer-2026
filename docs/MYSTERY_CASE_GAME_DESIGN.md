# Gapino — Mystery Case Game Design

Status: approved product direction; implementation specification, not a claim that the game is complete.

## Product promise

A cinematic, fully 3D investigation game in which the player explores physical spaces, discovers and examines evidence, interviews people, connects facts, and makes consequential deductions. It must not collapse into a text quiz or static multiple-choice flow.

## Core player loop

1. Receive a case briefing with a clear objective and a small set of initial facts.
2. Enter a navigable 3D location in first-person or over-the-shoulder view.
3. Inspect interactive objects. Each clue has a close inspection state, readable/usable details, and a reason it matters.
4. Collect evidence into a case inventory. Important evidence records provenance and discovery context.
5. Interview suspects and witnesses. Dialogue options unlock or change based on evidence already found.
6. Use a case board to connect clues, timeline events, statements, and people. The player must justify deductions rather than merely tap a guessed answer.
7. Submit a conclusion: what happened, who was involved, how the evidence supports it, and which details remain uncertain.
8. Receive a score, case outcome, and story consequences; unlock alternate paths or a follow-up case.

## First vertical slice: “Room 13”

A fictional locked-room disappearance at a boutique hotel. The first playable slice should include:
- A compact, polished 3D hotel corridor and room with readable spatial landmarks.
- Three suspects with distinct motives and conflicting accounts.
- At least six examinable evidence objects, including physical clues and a digital record.
- A timeline that can be reconstructed from evidence.
- An evidence-gated interview sequence.
- A case board with at least three meaningful clue links.
- Multiple conclusions: correct reconstruction, plausible but incomplete reconstruction, and incorrect accusation.
- Clear feedback explaining which deductions were supported or contradicted.

No graphic violence is needed. The tone should be suspenseful, intelligent, and accessible.

## Interaction and presentation requirements

- Real 3D geometry, lighting, shadows, camera movement, object interaction, and spatial navigation in Godot 4.x.
- Touch-first Android controls: tap to inspect, drag to look/rotate, contextual action buttons, optional simplified navigation for accessibility.
- Premium dark visual language with restrained gold/cyan evidence highlights; avoid visual clutter.
- All critical evidence must remain discoverable without pixel-hunting. Provide subtle proximity cues and optional hint assistance.
- Local save/resume for case progress; server-backed leaderboard and daily cases can be added later.
- Dialogue, clues, and case logic should be data-driven so new cases can be authored without rewriting core systems.

## Scoring and replay

Score evidence completeness, timeline accuracy, contradiction detection, and quality of final reasoning. Do not reward random guessing. Hints may reduce score but must not block completion. Replay should expose alternate dialogue and missed evidence without forcing a full reset of account progress.

## Technical architecture

- Godot 4.x owns the 3D scene, navigation, interaction, evidence inspection, dialogue presentation, case board, and game state.
- Flutter owns the Gapino shell, account, subscriptions, wallet, navigation, and platform-level UI.
- Define a stable Flutter/Godot bridge for launch parameters, save identity, completion summary, score, and error reporting.
- Case content is versioned data. Keep authoritative rewards and leaderboard validation on the backend; never trust client-submitted currency changes.
- Target stable performance on Honor Magic5-class and lower-end Android devices: mobile renderer, baked/static lighting where appropriate, limited dynamic shadows, LODs, texture budgets, and scalable quality settings.

## Delivery gates

1. Godot 3D vertical slice runs standalone on Android.
2. Touch controls, lifecycle pause/resume, back navigation, and save/resume work.
3. Flutter launches the actual case scene and receives completion/score callbacks.
4. Automated checks validate case logic, evidence gating, and all endings.
5. Physical-device performance and memory tests pass.
6. Only then call the first case playable; add further cases after the core loop proves engaging.

## Explicit non-goals

- No static quiz disguised as an investigation.
- No fake “3D” made only from 2D layers or camera effects.
- No payment, reward, or leaderboard trust placed solely in client-side logic.
- No expansion into unrelated board games while the two selected games are the priority.
