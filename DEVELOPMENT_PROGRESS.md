# FOOTBALL 27 — Development Progress

Updated 2026-12-10 · Version 0.1.0 · Phase 3 (footballers & animation) complete as listed below — not yet human-playtested

Legend: ✅ complete & verified by automated tests/soaks/screenshots · 🟡 partial · ⬜ not started

## Platform & tooling
- ✅ Godot 4.7.2 stable, native Windows; Git + GitHub (`origin/main`)
- ✅ Blender 5.3 + MPFB character pipeline (`tools/blender/`), headless and repeatable
- ✅ Headless unit-test runner (48 tests), drill soaks + screenshots, match diagnostic (`tests/diag_match.gd`)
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
- ⬜ Replays, commentary, weather

## Footballers (Phase 3)
- ✅ Rigged, skinned MakeHuman-based footballer (CC0) with a game-engine skeleton, retargeted to Godot's humanoid profile
- ✅ One GLB with 52 shared shape keys: build (muscular / lean / heavy / slim), age, ethnic blends, ~35 face features (jaw, chin, nose, eyes, ears, cheeks, brows, head shape) and 9 expressions
- ✅ `CharacterLook`: deterministic per-player looks — skin texture + tint, face, build, height (≈1.60–1.95 m), 6 hairstyles + buzz cuts, hair colour, 6 eyebrow sets, 7 eye colours, 4 facial-hair styles; 300 seeds → ≥295 distinct players (tested)
- ✅ Kits generated from the body surface: shirt, long-sleeved keeper shirt, shorts, socks, closed boots, gloves; they follow every body shape key; patterns (stripes, hoops, halves, gradient…), collar/cuff trim, sock bands, boot sole/accent, back name + number, front number + crest, shorts number; home / away / keeper with clash resolution
- ✅ PBR-style skin shader (SSS, pore micro-relief, stubble/beard/goatee/chin-strap, buzz cut), alpha-tested hair/brow/lash shader with strand detail, CC0 iris textures
- ✅ Squad Viewer (main menu → SQUAD VIEWER): rotate/zoom any generated player, body / face / back / boots / hand views, home / away / keeper kit, animation preview
- 🟡 Realism: believable, varied and clean, but **not photorealistic** (texture resolution, hair cards and lighting are game-quality; no wrinkle/normal maps)
- 🟡 Facial expressions: shape keys exist and blink/expression API is implemented, but expressions are not yet driven during play
- ⬜ Real-player likenesses (no rights; original players only — by design)

## Animation (Phase 3)
- ✅ Skeletal animation with cross-fades; CC0 Quaternius idle / walk / jog / sprint / hit / get-up / throw / dance clips retargeted onto the character
- ✅ 21 original football clips + mirrored left-foot / other-side versions (`FootballAnims`): idle, kick, pass (side-foot), long ball, cross, chip, volley, dribble touch, header, standing tackle, slide tackle, throw-in, keeper ready / high dive / low dive / catch / punch, two celebrations, missed-chance and conceded reactions
- ✅ Contact sync: each kick/header/throw clip starts so its contact frame lands on the simulation's real contact moment; kicking foot chosen from the ball's side
- ✅ Locomotion rate matched to ground speed from each clip's measured planted-foot speed (less foot sliding); hovering source-clip feet pulled to the turf; authored clips solve hip height so a foot stays planted (tested)
- ✅ Directional movement: sideways → lower body turns toward motion; backwards → cycle played in reverse
- ✅ Head tracks the ball (LookAtModifier3D); goal celebrations / conceded reactions / missed-shot reaction in matches
- ✅ LOD: close-up detail (lashes, teeth, tongue, pores, knit) only within 6 m of the camera; "Simple" player-model setting for weak GPUs
- 🟡 No foot IK yet (TwoBoneIK3D planned); no dedicated strafe/back-pedal clips (approximated); no turn-on-the-spot clip
- 🟡 Keeper dive and slide clips are authored key poses — readable but stiffer than motion capture

## Modes
- ✅ Exhibition match (play or watch), Training Ground, Shooting Challenge, 1v1 Attack
- ⬜ Set-piece training, season/career

## Next actions
1. Human playtest with keyboard and gamepad; tune pass frequency, shot volume, keeper save rate.
3. Missing laws listed above.
