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
1. `TeamBrain.update` per side (10 Hz decisions: chaser, presser, cover, marks, offside line,
   formation block positions).
2. Controllers write intents (`move_intent`, `sprint_intent`, `walk_intent`, `look_target`, kick
   requests, slide/tackle).
3. `FootballPlayer.integrate` — actions (kick wind-up/contact with planted-foot positioning,
   header jump, slide, tackle resolution, dive), locomotion, stamina/fatigue, facing, arena clamp.
4. Player separation (strength-weighted).
5. `PossessionSystem.update` (only while `MatchRules.possession_active()`) — loose-ball claims,
   ground and chest/thigh first touch, dribble touches, interceptions.
6. Player body capsules → `BallWorld.dynamic_segments` (sliding/heading players excluded).
7. `Ball.simulate` — 3 sub-steps of `BallPhysics.step` (360 Hz) with world collisions; body
   deflections become `possession.last_touch` and emit `body_deflection`.
8. `MatchRules.update` — clock, goal / out-of-play detection, restart state machine.
9. Procedural animation.
An intercept-time cache (per player per tick) keeps 22-player AI at ~0.6 ms per tick.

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

## 6. Match engine (`scripts/match/`)
- `MatchFactory.build` creates 2 × N players from `ClubLibrary`/`TeamData` + `Formation`, with
  `OutfieldAI` / `KeeperAI` controllers and one `TeamBrain` per side.
- `MatchRules` phases: `PLAYING → STOPPED (0.9 s) → SETUP (2 s) → WAIT_RESTART → PLAYING`, plus
  `GOAL`, `HALF_TIME`, `FULL_TIME`. `award(restart, team, spot)` places the ball, chooses the taker
  (keeper for goal kicks, best finisher for penalties), assigns set-piece targets (wall, corner zones)
  and `legalize()` enforces distances (9.15 m, own half at kick-off, outside the box at goal kicks
  and penalties). When the restart is ready, fixed-shape set pieces are snapped into place and a
  `restart_ready(cut)` signal lets the HUD hide it with a cut.
- Offside: snapshot of offside-position players whenever a team-mate plays the ball; penalised when
  one of them plays/deflects it; cleared when an opponent plays it; restarts exempt per the laws.
- Fouls arrive as `SimEvents.foul(offender, victim, severity)` from tackles and slides; rules decide
  advantage, card (severity, DOGSO), free kick or penalty, and sending-off.
- `MatchSession` (scene) wires rules, HUD, camera, audio and human control (`HumanController` with an
  `OutfieldAI` fallback during dead balls unless the human is the taker).
- Key bindings: `GameSettings.ACTIONS` + `bindings` dictionary → `rebuild_input_map()`; pad inputs
  encoded as 0–99 buttons, 100 + axis·2 (+1 positive) for stick halves/triggers.

## 7. Testing infrastructure
- `tests/run_tests.gd` (SceneTree script) + `TestBase`; tests must end with `done()` so runtime
  errors cannot masquerade as passes. `tools/run_tests.ps1` additionally fails on any
  `SCRIPT ERROR` in the log.
- `tests/diag_match.gd`: headless AI-vs-AI match with pass outcomes, possession by zone, stats.
- `DebugCapture` autoload: `--scene=menu|training|match --drill --bot --capture --quit-frames
  --log-events --format=11v11|5v5 --half-seconds --force-restart=corner|freekick|penalty|throwin
  --menu-panel=match|bindings|controls|settings` for
  headless soak tests (gameplay event log) and rendered screenshots.
- `tools/run_godot.ps1` enforces timeouts.

## 8. Directory map
```
project.godot  icon.svg  *.md
scenes/            main_menu.tscn, training.tscn, match.tscn
scripts/core       field_dims.gd
scripts/ball       ball.gd, ball_state.gd, ball_physics.gd, ball_world.gd
scripts/player     football_player.gd, player_model.gd, player_attributes.gd
scripts/gameplay   sim_context.gd, sim_events.gd, possession_system.gd,
                   kick_request.gd, kick_planner.gd, kick_solver.gd
scripts/ai         player_controller.gd, human_controller.gd, support_ai.gd,
                   defender_ai.gd, keeper_ai.gd, attacker_bot.gd, team_brain.gd, outfield_ai.gd
scripts/match      match_rules.gd, match_factory.gd, match_session.gd
scripts/team       formation.gd, team_data.gd, club_library.gd
scripts/world      stadium_builder.gd
scripts/camera     camera_rig.gd
scripts/ui         ui_theme.gd, hud.gd, minimap.gd, main_menu.gd, pause_menu.gd, settings_panel.gd,
                   match_setup_panel.gd, key_bindings_panel.gd
scripts/training   training_session.gd
scripts/autoload   game_settings.gd, scene_router.gd, audio_bank.gd, debug_capture.gd
shaders/           pitch, ball, net, crowd, led_board
tests/             run_tests.gd, test_base.gd, test_*.gd   (output/ is git-ignored)
tools/             godot.ps1, run_godot.ps1, run_tests.ps1, smoke_all.ps1
```
