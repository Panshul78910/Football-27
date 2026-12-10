# FOOTBALL 27 — Development Progress

Updated 2026-12-10 · Version 0.1.0 · Phase 2 (core match engine) complete — not yet human-playtested

Legend: ✅ complete & verified by automated tests/soaks/screenshots · 🟡 partial · ⬜ not started

## Platform & tooling
- ✅ Godot 4.7.2 stable, native Windows; Git + GitHub (`origin/main`)
- ✅ Headless unit-test runner (45 tests), drill soaks + screenshots, match diagnostic (`tests/diag_match.gd`)
- ⬜ Windows export preset / packaged build (needs export templates download)

## Ball physics
- ✅ FIFA size-5 ball (0.11 m radius, 0.43 kg), gravity, quadratic drag with drag crisis, Magnus lift, spin decay
- ✅ Grass bounce with restitution + friction, skid → roll transition, rolling resistance (matches 1-D model ±2 %)
- ✅ Posts, crossbar, nets, side netting, advertising boards; player body deflections (recorded as touches)
- ✅ Spin / curl / topspin / backspin; lofted, driven, chipped and curled trajectories via inverse solvers
- ✅ Tunnelling-safe: 360 Hz sub-steps (≤ 0.13 m per step at 45 m/s, below the 0.34 m ball+post diameter) — tested
- ✅ Foot–ball relationship: planted-foot strike positioning, wind-up → contact frame, touch-based dribbling (ball leaves the foot)

## Player controls (keyboard + gamepad, fully rebindable)
- ✅ Walk (Ctrl / LS click), jog, sprint; acceleration, deceleration, turning momentum; stamina affects speed, acceleration and kick accuracy
- ✅ Dribbling with touch length by speed; first touch on the ground and chest/thigh control of dropping balls
- ✅ Short pass, lofted pass, through ball, cross (lob from wide in the final third)
- ✅ Shot, finesse shot, chip shot; power by hold time
- ✅ Headers (jump timing, heading attribute) and volleys via the aerial kick buffer
- ✅ Standing tackle, slide tackle (wins the ball or fouls by geometry), player switching (manual + auto on receive)
- ✅ Key-binding screen (keyboard + pad buttons/sticks/triggers, conflict swap, reset, saved)

## Match system
- ✅ 11 v 11 (4-3-3 / 4-4-2) and 5-a-side (2-1-1); 6 fictional generated clubs
- ✅ Kick-off with legal positions, goals, own goals, score, scoreboard
- ✅ Match clock (configurable 4–90 real minutes), stoppage time, half-time (teams change ends), full-time, stats screens
- ✅ Throw-ins, corners, goal kicks, direct/indirect free kicks with wall at 9.15 m, penalties
- ✅ Fouls (careless / reckless / excessive) from tackles and slides, advantage, yellow & red cards, second yellow, DOGSO red, sent-off players leave
- ✅ Offside (snapshot at the pass, called on involvement, exempt from throw-ins / goal kicks / corners)
- ✅ Correct restart spots and legal positioning (set-piece shapes snapped with a brief broadcast cut)
- ⬜ Handball, back-pass rule, keeper 6-second rule, double touch, substitutions, injuries, extra time / shoot-outs

## AI
- ✅ TeamBrain (10 Hz): chaser, presser, cover, man-marking, offside line, formation block shifting with the ball
- ✅ Outfield AI: support runs, interception-margin pass choice, through/lofted balls, crosses, xG-based shooting, clearances, headers, slide tackles, set-piece taking
- ✅ Goalkeeper: positioning, dives, catches/parries, rushing, goal kicks, penalty guessing
- 🟡 Balance: AI completes ~70–80 % of passes but passes much less often than real teams and dribbles more; few shots

## Presentation
- ✅ Procedural stadium, cameras, HUD (scoreboard, restart banner, radar for 22, player card, stamina, live controls panel)
- ✅ Main menu: Exhibition Match setup (clubs, format, formations, length, play/watch), training modes, Controls → Customise, Settings
- ✅ Pause menu with controls rebinding; half-time / full-time stats overlays
- 🟡 Player visuals: procedural primitive humanoids with slide/header poses — not AAA quality (Phase 3)
- ⬜ Rigged characters, faces, replays, commentary, weather

## Modes
- ✅ Exhibition match (play or watch), Training Ground, Shooting Challenge, 1v1 Attack
- ⬜ Set-piece training, season/career

## Next actions
1. Phase 3: realistic rigged characters + skeletal animation.
2. Human playtest with keyboard and gamepad; tune pass frequency, shot volume, keeper save rate.
3. Missing laws listed above.
