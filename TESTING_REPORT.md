# FOOTBALL 27 — Testing Report

Last full run: **2026-12-10**, Godot 4.7.2 stable, Windows 11, Intel Core Ultra 7 256V /
Arc 140V, window 1600×900 (UI authored at 1920×1080).

## 1. How to reproduce
```powershell
.\tools\run_tests.ps1      # unit tests; non-zero exit on any failure or SCRIPT ERROR
.\tools\smoke_all.ps1      # 3 drill soaks (75 s simulated each, bot-driven) + 4 screenshots
.\tools\run_godot.ps1 -Timeout 120 -- --headless -s res://tests/bench.gd                     # micro-benchmarks
.\tools\run_godot.ps1 -Timeout 150 -- --disable-vsync -- --scene=training --drill=free --bot --perf --quit-frames=3000   # frame timing
```

## 2. Unit tests — 28 / 28 passing
| Suite | Tests | What is verified |
|---|---|---|
| test_ball_physics | 12 | free-fall time (10 m in 1.42–1.48 s), grass rebound ratio 0.30–0.55, drag (30 m/s loses 15–35 % in 1 s), Magnus direction + size (1–5 m bend over 20 m), topspin dips vs backspin floats, skid→roll transition, 3-D roll == 1-D model (±2 %), FIFA-like roll distances, post rebound, net keeps the ball in the goal, side netting from outside, determinism |
| test_kick_solver | 5 | ground passes arrive at the requested pace (±0.35 m/s at 10/20/35 m), lofted passes land within 1.2 m (20/35/50 m), driven + curled shots pass within 0.3 m of the target, live 360 Hz ball matches the 60 Hz solver (±0.35 m), execution-error spread scales with sigma |
| test_rules_and_team | 6 | goal-line rule (whole ball), out of play, penalty area, 4-3-3 / 4-4-2 positions on the pitch and ahead of the keeper (256 checks), deterministic squad generation, attribute effects |
| test_player_and_ai | 5 | 0→90 % top speed in 0.9–2.5 s and attribute top speed reached, sprint dribble + 90° turn keeps the ball, 18 m pass received ≥ 4/5, shots vs keeper produce goals and saves, defender dispossesses a static dribbler ≥ 3/6 |

Runner safety: a test passes only if it reaches its final `done()`, makes ≥ 1 assertion and
no assertion fails; the PowerShell wrapper also fails the run on any `SCRIPT ERROR`.
(An early version of the runner reported aborted tests as passes — found and fixed.)

## 3. Gameplay soak tests (headless, `--fixed-fps 120`, AttackerBot as the user)
Event counts from representative runs (bot is deliberately simple — no skill moves):
| Drill | Duration | Result |
|---|---|---|
| Free Training | 75 s | 18–20 shots, 1–3 goals, 6–7 catches, 7–8 parries, 1–2 woodwork, outs reset correctly, no errors |
| Shooting Challenge | full 60 s | 16–19 shots, 1–7 goals (latest: 17 shots, 1 goal — keeper strong), drill finishes with results screen, records untouched by bot |
| 1v1 Attack | 10 rounds | exactly 10 outcomes; bot wins 1–2/10 (defender tackles, interceptions, saves, misses) |
All three: **0 script errors, 0 timeouts** (smoke_all.ps1 exit code 0).

## 4. Visual inspection (rendered captures in `tests/output/`, git-ignored)
Reviewed: main menu (live stadium, idle players, UI), free training (goal announcement,
keeper dive), shooting challenge (timer, HUD), 1v1. Issues found and fixed during review:
- Goal-mouth wear rendered as brown blotches → reduced and smoothed.
- Near-stand shadow covered a third of the pitch → sun moved behind the main stand, higher.
- Broadcast camera too close / in front of the boards → pulled back and lowered.
- Radar translucent over bright areas, thin lines vanishing at UI scale → opaque, thicker lines.
- Anchored HUD panels used absolute `position` (would be off-screen) → anchor offsets.

## 5. Performance
- Frame timing, free drill, High quality, V-Sync off: **120 fps** sustained, worst frame 8.3 ms in
  11 of 12 two-second windows; **one 50 ms hitch in 3,000 frames** (first large announcement /
  glyph + pipeline warm-up suspected — not yet confirmed).
- Micro-benchmarks: `BallPhysics.step` 0.012 ms; 3 s prediction 0.95 ms; ground-pass solve
  2.9 ms; lofted 0.76 ms; driven shot 0.38 ms; curled shot 1.0 ms.

## 6. Not tested (honest gaps)
- **No human playtesting yet** of input feel (keyboard or gamepad). All gameplay verification
  is automated (unit tests, bot soaks, screenshots). Gamepad mappings are configured but
  were not exercised with a physical controller.
- Fullscreen toggle, V-Sync toggle and quality presets were not visually verified after switching
  (code paths run without errors at start-up; settings persist).
- Audio was synthesised and played without errors, but not listened to by a human.
- Low/Medium/Ultra quality performance not measured; no other GPUs tested.
- Main-menu button navigation was not driven automatically (scene start-up verified only).

## 7. Known issues
| # | Issue | Severity | Plan |
|---|---|---|---|
| 1 | Keeper too strong vs. the bot (unit test: 19 saves vs 3 goals from 24 shots ≈ 86 % save rate on target) | Medium | Phase 2 tuning with human play; target 65–70 % |
| 2 | Exit-time "ObjectDB instances leaked" warnings in test runs (SimContext ↔ player reference cycle in teardown) | Low (tests only) | add `SimContext.dispose()` |
| 3 | One ~50 ms first-time hitch observed | Low | warm up fonts/materials during the fade-in |
| 4 | Player bodies are primitive meshes with procedural animation; no faces beyond eyes/nose/hair | High (visual target) | Phase 2 rigged CC0 characters |
| 5 | No headers/volleys as distinct techniques; high balls can only be controlled when they drop | Medium | Phase 2 |
| 6 | 1v1 drill difficulty against humans unknown (bot wins 1–2/10) | Medium | playtest + tune defender stand-off and tackle rates |
