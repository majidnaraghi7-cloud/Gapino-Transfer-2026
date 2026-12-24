# Game Visual Quality and Stage Economy — Binding Requirements

These requirements apply to both Godot games: Speed Race and Mystery Case.

## 1. Visual quality is mandatory
- Both games must be genuinely real-time 3D games, not 2D screens, flat mockups, or 3D-looking menus.
- The in-game worlds, playable objects, camera, lighting, materials, animation, and interactions must communicate convincing 3D depth.
- The art direction must feel modern, premium, polished, and luxurious while remaining coherent with Gapino.
- Speed Race: a visually rich, believable racing environment and attractive vehicles, trackside details, responsive camera, convincing motion, and polished race presentation.
- Mystery Case: a believable, explorable 3D investigation environment with carefully designed props, evidence, materials, lighting, camera movement, and polished discovery feedback.
- Primitive placeholder meshes are permitted only during prototyping; they are not acceptable as final art.
- Visual quality must be achieved with mobile-conscious assets and scalable settings, not by requiring flagship hardware.

## 2. Android performance is equally mandatory
- Use the Godot Compatibility renderer as the baseline unless measured device evidence justifies otherwise.
- Provide Low, Balanced, and High quality profiles with sensible automatic defaults.
- Prioritize stable frame pacing, low memory use, responsive touch controls, reasonable load times, and thermal stability.
- Reduce expensive shadows, overdraw, transparency, post-processing, particle counts, and geometry on lower tiers without hiding clues or gameplay information.
- Release acceptance requires tests on real lower-tier and mid-range Android devices.

## 3. Stage access and coin economy
- Only Stage 1 of each game is free to play.
- Every subsequent stage is locked and must be unlocked by paying the clearly displayed in-game coin price.
- Show the coin price, current balance, and unlock confirmation before spending.
- Deduct coins only after explicit player confirmation; prevent duplicate charges and preserve unlock state across app restarts.
- If the balance is insufficient, explain that clearly and provide the available legitimate coin-earning route. Do not silently charge or unlock.
- Coin prices and unlock conditions must be deterministic and transparent. No random-reward purchases, gambling mechanics, or paid loot boxes.
- A stage that has been legitimately unlocked remains available to that player; do not charge again for replay.
- Coin balances and stage entitlements must be stored safely and reconciled with the host app economy when online integration is available. Offline play must not corrupt balances or lose earned progress; use a clear pending-sync approach if authoritative server validation is required.

## 4. Acceptance gates
A game is not complete merely because it exports or launches:
1. Genuine 3D visual review passes.
2. Stage 1 is playable end-to-end.
3. Later stages are correctly locked and coin-unlock flow is tested.
4. Coin deductions, insufficient-balance handling, repeat entry, save/load, and offline/online reconciliation are tested.
5. Performance and lifecycle tests pass on real lower-tier and mid-range Android devices.
6. Flutter/Godot integration and Android packaging pass CI.

These are binding product requirements, not claims that implementation is already complete.
