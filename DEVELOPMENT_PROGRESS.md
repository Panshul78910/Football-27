# FOOTBALL 27 — Development Progress

Updated 2026-12-10 · Version 0.1.0 · Phase 1 complete (training build)

Legend: ✅ complete & verified · 🟡 partial · ⬜ not started

## Platform & tooling
- ✅ Godot 4.7.2 stable installed (official build), project runs natively on Windows
- ✅ Git repository with checkpoints; `.gitattributes` / `.gitignore`
- ✅ Headless unit-test runner (28 tests), soak + screenshot tooling, perf + bench tools, timeouts
- ⬜ Windows export preset / packaged build (needs export templates download — Phase 7)

## Simulation
- ✅ Ball physics: drag crisis, Magnus, spin decay, grass bounce, skid→roll, rolling resistance
- ✅ Goal frame, nets, boards collisions; player body deflections
- ✅ Inverse solvers: ground pass, lofted pass, driven and curled shots
- ✅ Possession, first touch, dribble touches, interception of loose touches
- ✅ Player locomotion (attributes, momentum, stamina), kick wind-up/contact, tackles, stumbles
- ✅ Kick planning: receiver selection, lead/through passes, shot aim, attribute-based error
- ✅ Deterministic seeded simulation, cached ball prediction + intercept queries
- 🟡 Goalkeeping: positioning, dives, catches/parries, rushing, distribution ✅ — balance too strong (see TESTING_REPORT)
- ⬜ Headers, volleys technique, shielding, skill moves, slide tackles
- ⬜ Fouls, offside, restarts, match clock

## AI
- ✅ Support teammate (runs, receiving, shooting, passing choices)
- ✅ Defender (goal-side jockey, engage + tackle, interceptions, clearances)
- ✅ Goalkeeper (above)
- ✅ AttackerBot for automated testing
- 🟡 Formation system (4-3-3, 4-4-2) implemented + tested, not yet driving a full team
- ⬜ Team brain for 11v11 (phases, pressing, marking, offside line)

## Presentation
- ✅ Procedural stadium: pitch shader with all markings, goals + nets, LED boards, 4 stands with
  animated crowd that celebrates, roofs, floodlights, corner flags, sky, shadows, SSAO, glow
- ✅ Cameras: Broadcast (3 distances) and Pro; shake on goals/woodwork; toggle with V
- ✅ HUD: drill card, stats, timer, announcements, toasts, player card, stamina, power meter,
  radar, controls panel (toggle H)
- ✅ Main menu over live 3D scene, Controls screen, Settings (display mode, V-Sync, quality,
  camera, distance, difficulty, volumes, help panel — all functional and saved), Pause menu,
  results screens with personal bests
- ✅ Procedural audio: kicks, bounces, post, net, whistles, crowd bed/cheer/groan, UI sounds
- 🟡 Player visuals: procedural primitive humanoids, kits, numbers, skin/hair variety,
  procedural animation set (run, kick, tackle, dive, hold, throw, keeper stance) — not AAA quality
- ⬜ Rigged characters, faces, kit textures, replays, commentary, night/weather

## Modes
- ✅ Training Ground (free play, stats, player switching, ball reset)
- ✅ Shooting Challenge (60 s, top-corner bonus, personal best)
- ✅ 1v1 Attack (10 attempts, personal best)
- ⬜ Exhibition 11v11, set-piece training, season/career

## Next actions (Phase 2 → see DEVELOPMENT_PLAN.md)
1. Human playtest with keyboard and a gamepad; tune keeper save rate and 1v1 balance.
2. Rigged CC0 humanoid + skeletal animation behind the `PlayerModel` interface.
3. Headers/volleys/chest control, skill moves.
4. Start `MatchSession` + `TeamBrain` for 11v11.
