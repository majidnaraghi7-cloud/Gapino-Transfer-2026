# Speed Race — Vertical Slice

## Core experience
A third-person mobile driving experience in a fully navigable 3D track environment. The player controls a vehicle; the camera follows with stable damping; collision and vehicle response are physical, not a lane-switching animation.

## Required first scene
- A bounded 3D test track with visible road surface, barriers and readable depth.
- One controllable vehicle with steering, acceleration, braking and nitro.
- Chase camera with collision-aware positioning.
- At least one moving traffic obstacle and collision response.
- Start, pause, resume, finish, result and retry states.
- Best-score persistence and clear failure/retry feedback.
- Mobile touch controls with adjustable sensitivity.

## Performance checks
Profile CPU/GPU frame time, memory, thermal throttling and battery drain on the HONOR Magic5. Test sustained play, not only a short launch. Quality tiers must be scalable; do not hide stutter by silently reducing all visual quality.

## Not accepted
A 2D lane game, parallax road, static vehicle render, prerecorded video, or UI-only driving simulation.
