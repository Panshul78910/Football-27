# FOOTBALL 27 — Development Plan

Each phase ends with: unit tests green, headless soak of every mode, screenshots reviewed,
docs updated, git checkpoint.

## Phase 0 — Environment ✅ (2026-12-10)
Hardware/software inspection, Godot 4.7.2 installed to `%LOCALAPPDATA%\Programs\Godot`,
repository, tooling scripts, documentation set.

## Phase 1 — Core simulation + training ground ✅ (2026-12-10)
Ball physics, inverse kick solvers, possession/dribbling/first touch, player locomotion and
actions, goalkeeper/support/defender AI, procedural stadium, broadcast/pro cameras, HUD,
menus, settings, pause, procedural audio, three drills, 28 unit tests, soak + capture tooling.

## Phase 2 — Core match engine ✅ (2026-12-10)
Built incrementally: one player + ball (techniques: header, slide, chip, cross, volley, aerial
control) → 5-a-side → 11v11. `MatchRules` (clock, halves, every restart, offside, fouls,
advantage, cards, penalties, DOGSO), `TeamBrain` + `OutfieldAI`, `MatchSession`, exhibition
setup screen, configurable keyboard + gamepad bindings, 45 unit tests. Not yet human-playtested.

## Phase 3 — Realistic characters & animation (next)
Rigged humanoid pipeline (Blender → glTF/GLB → Godot), body/face customisation for hundreds of
distinct players, PBR skin and kits with numbers/names, skeletal animation with blending and IK
synchronised to gameplay contact frames, LODs, player inspection screen.

## Phase 4 — Feel, balance & rules depth
1. Human playtesting with keyboard + gamepad; tune AI pass frequency, shot volume, keeper save rate
   (target ~65–70 % of on-target shots), 1v1 balance.
2. Missing laws: handball, back-pass, keeper 6-second rule, double touch, substitutions, injuries.
3. Shielding, skill moves; ball trail/impact particles, net deformation.
4. Fix test-teardown reference cycle (`SimContext.dispose()`).

## Phase 5 — Presentation
Replays (deterministic re-sim from the input log), kick-off cinematics, night matches with
floodlight shadows, weather (rain affects friction/bounce), crowd audio reacting to danger,
simple text commentary feed, photo mode.

## Phase 6 — Modes & persistence
Season/league with fictional clubs, squad editor, kit creator, career-lite, save slots,
accessibility options (colour-blind HUD palette, text size).

## Phase 7 — Release engineering
Export presets (Windows x86_64), installer/zip, crash logging, performance profiling,
automated build + test script, licence bundle (Godot MIT + any CC-BY attributions).

## Risks
| Risk | Mitigation |
|---|---|
| GDScript performance with 22 players | Shared prediction cache, staggered AI thinking (e.g. 10 Hz decisions), move hot loops to C# if profiling demands |
| Character art quality without paid assets | CC0 rigged bodies + procedural customisation; stylised-realistic look over uncanny realism |
| Gameplay feel needs human playtesting | Telemetry log (`--log-events`), quick tuning constants, test scenarios for each mechanic |
