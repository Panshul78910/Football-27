# FOOTBALL 27 — Technical Architecture

## 1. Technology choice
| Requirement | Choice | Why |
|---|---|---|
| Free, open-source, native Windows 3D | **Godot 4.7.2 stable** (MIT) | Modern Forward+ renderer (PBR, SSAO, glow, shadow cascades), small footprint, no royalties, headless mode for automated tests |
| Language | **GDScript (typed)** | Fast iteration, no external toolchain; hot paths kept small. C# (.NET 8 is installed) remains an option for heavy AI later |
| Physics | **Custom deterministic ball + kinematic players** | Engine rigid bodies cannot model drag crisis, Magnus, shell rolling or be re-simulated cheaply for AI prediction and inverse kick solving |
| Assets | Procedural meshes, shaders and synthesised audio | Zero licensing risk; ASSET_MANIFEST tracks any future CC0 imports |

Development machine (inspected 2026-12-10): Intel Core Ultra 7 256V (8C), Intel Arc 140V 8 GB,
15.6 GB RAM, Windows 11, 2560×1600. Git 2.55, Python 3.13, Node, .NET installed.

## 2. Layering
```
 Presentation   scenes/, scripts/ui, scripts/world, scripts/camera, scripts/training
      │  listens to SimContext.events (signals), reads state
 Simulation     scripts/gameplay  SimContext · PossessionSystem · KickPlanner · KickSolver
      │                           SimEvents · KickRequest
 Actors         scripts/player    FootballPlayer (kinematics + actions) · PlayerModel (visual)
                scripts/ai        PlayerController ← HumanController / SupportAI / DefenderAI /
                                  KeeperAI / AttackerBot
 Physics core   scripts/ball      BallPhysics (pure static) · BallState · BallWorld · Ball (node)
 Data           scripts/core FieldDims · scripts/team Formation, TeamData · PlayerAttributes
 Services       scripts/autoload  GameSettings · SceneRouter · AudioBank · DebugCapture
```
Rule: lower layers never reference higher ones or autoloads. This keeps the physics,
possession, kick and AI layers unit-testable headless and reusable for 11v11.

## 3. Simulation loop (120 Hz, `SimContext.tick`)
1. Controllers write intents (`move_intent`, `sprint_intent`, `look_target`, kick requests).
2. `FootballPlayer.integrate` — actions (kick contact, tackle resolution, dive), locomotion,
   stamina, facing.
3. Player separation (strength-weighted).
4. `PossessionSystem.update` — loose-ball claims, first touch, dribble touches, interceptions.
5. Player body capsules → `BallWorld.dynamic_segments`.
6. `Ball.simulate` — 3 sub-steps of `BallPhysics.step` (360 Hz) with world collisions.
7. Post-update: procedural animation.
Drill/rules logic then runs (goal, out of play, attempt resolution). Rendering interpolates
(Godot physics interpolation); the camera uses `get_global_transform_interpolated()`.

Determinism: all randomness goes through `SimContext.rng` (seeded). Same seed + inputs ⇒ same
result (unit-tested for the ball). This is the base for replays and future networking.

## 4. Key algorithms
- **Ball model** (`BallPhysics`): semi-implicit Euler; air: gravity + quadratic drag with
  smooth drag crisis + capped Magnus; ground: sliding friction exchange until slip < 0.25 m/s,
  then pure rolling with resistance × 0.6 (thin-shell inertia). Bounce: restitution vs impact
  speed + Coulomb impulse with spin coupling.
- **Inverse solvers** (`KickSolver`): ground pass = bisection on the exact 1-D rolling model;
  lofted = range iteration on the full model; driven/curled shot = 2-D Newton iteration on
  (yaw, pitch) with finite-difference Jacobian against the full model, including Magnus;
  a smooth "landed short" error keeps the gradient alive.
- **Intent → trajectory** (`KickPlanner`): receiver selection (cone + distance), lead passes,
  through-ball run projection, shot target from aim ray / keeper gap, attribute-based error.
- **Prediction** (`SimContext.ball_prediction`): cached 3 s forecast at 30 Hz with world
  collisions, invalidated on every strike; `intercept_for()` gives the earliest reachable point.
- **Keeper**: plane-crossing prediction → set / shuffle / dive decision; hand reach sphere.

## 5. Scenes & data flow
- `scenes/main_menu.tscn` → `main_menu.gd` builds stadium + idle players + UI.
- `scenes/training.tscn` → `TrainingSession` reads `SceneRouter.drill_id`, builds everything.
- Settings: `GameSettings` (ConfigFile `user://settings.cfg` →
  `%APPDATA%\Godot\app_userdata\FOOTBALL 27\settings.cfg`), emits `changed`.
- Input map is created in code (`GameSettings.setup_input_map`) — keyboard + gamepad.

## 6. Extending to 11v11 (Phase 3 plan)
- `MatchSession` (new) mirrors `TrainingSession`: spawns 2×11 from `TeamData`, each outfield
  player gets a `TeamAI` controller that blends `Formation.world_position()` with role behaviours
  (existing Support/Defender logic) under a per-team `TeamBrain` (phase: attack/defend/transition).
- `MatchRules` (new): restarts, offside, fouls, clock — consumes `SimEvents`.
- Human control: `HumanController` attached to the switched player (switch logic already exists).
- Performance budget: 22 players × controller + prediction cache (shared) fits easily; the
  heaviest per-frame cost is `intercept_for` — cache per player per 0.1 s when scaling.

## 7. Testing infrastructure
- `tests/run_tests.gd` (SceneTree script) + `TestBase`; tests must end with `done()` so runtime
  errors cannot masquerade as passes. `tools/run_tests.ps1` additionally fails on any
  `SCRIPT ERROR` in the log.
- `DebugCapture` autoload: `--scene/--drill/--bot/--capture/--quit-frames/--log-events` for
  headless soak tests (gameplay event log) and rendered screenshots.
- `tools/run_godot.ps1` enforces timeouts.

## 8. Directory map
```
project.godot  icon.svg  *.md
scenes/            main_menu.tscn, training.tscn
scripts/core       field_dims.gd
scripts/ball       ball.gd, ball_state.gd, ball_physics.gd, ball_world.gd
scripts/player     football_player.gd, player_model.gd, player_attributes.gd
scripts/gameplay   sim_context.gd, sim_events.gd, possession_system.gd,
                   kick_request.gd, kick_planner.gd, kick_solver.gd
scripts/ai         player_controller.gd, human_controller.gd, support_ai.gd,
                   defender_ai.gd, keeper_ai.gd, attacker_bot.gd
scripts/team       formation.gd, team_data.gd
scripts/world      stadium_builder.gd
scripts/camera     camera_rig.gd
scripts/ui         ui_theme.gd, hud.gd, minimap.gd, main_menu.gd, pause_menu.gd, settings_panel.gd
scripts/training   training_session.gd
scripts/autoload   game_settings.gd, scene_router.gd, audio_bank.gd, debug_capture.gd
shaders/           pitch, ball, net, crowd, led_board
tests/             run_tests.gd, test_base.gd, test_*.gd   (output/ is git-ignored)
tools/             godot.ps1, run_godot.ps1, run_tests.ps1, smoke_all.ps1
```
