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

## Phase 2 — Feel & visual fidelity (next)
1. Human playtesting pass with keyboard + gamepad; tune touch weights, turn rates, power curves,
   keeper difficulty curve (target: Professional keeper saves ~65–70 % of on-target shots).
2. Replace primitive players with a rigged CC0 humanoid (glTF) + skeletal animation
   (locomotion blend space, kicks by power/foot, keeper dives, celebrations); kit/number textures,
   several face/hair variations. Keep `PlayerModel.animate()` as the interface.
3. Headers and volleys (aerial contest, timing window), chest/thigh control, shielding,
   2–3 skill moves, slide tackle.
4. Ball trail/impact particles, grass kick-up, net deformation (vertex shader driven by hits).
5. Fix test-teardown reference cycle (`SimContext.dispose()`).

## Phase 3 — 11v11 exhibition match
1. `MatchSession` + kick-off flow, two `TeamData` squads, formation selection (4-3-3 / 4-4-2).
2. `TeamBrain` per side: phases (build-up, attack, defensive block, transition), pressing
   triggers, marking, offside line, support triangles; role behaviours per formation slot.
3. Automatic + manual player switching, human team-mate AI runs.
4. `MatchRules`: clock and halves, throw-ins, corners, goal kicks, offside, basic fouls.
5. Match HUD (scoreboard, clock, radar for 22), half-time/full-time screens, match stats.
6. Performance target: 60 fps at High on the Arc 140V with 22 players.

## Phase 4 — Set pieces & rules depth
Free kicks (wall, curl aim), penalties (keeper guessing), corners (delivery types), cards,
advantage, injuries (light), substitutions.

## Phase 5 — Presentation
Replays (deterministic re-sim from the input log), kick-off cinematics, night matches with
floodlight shadows, weather (rain affects friction/bounce), crowd audio reacting to danger,
simple text commentary feed, photo mode.

## Phase 6 — Modes & persistence
Season/league with fictional clubs, squad editor, kit creator, career-lite, save slots,
key rebinding UI, accessibility options (colour-blind HUD palette, text size).

## Phase 7 — Release engineering
Export presets (Windows x86_64), installer/zip, crash logging, performance profiling,
automated build + test script, licence bundle (Godot MIT + any CC-BY attributions).

## Risks
| Risk | Mitigation |
|---|---|
| GDScript performance with 22 players | Shared prediction cache, staggered AI thinking (e.g. 10 Hz decisions), move hot loops to C# if profiling demands |
| Character art quality without paid assets | CC0 rigged bodies + procedural customisation; stylised-realistic look over uncanny realism |
| Gameplay feel needs human playtesting | Telemetry log (`--log-events`), quick tuning constants, test scenarios for each mechanic |
