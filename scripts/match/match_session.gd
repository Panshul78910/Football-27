class_name MatchSession
extends Node3D
## Exhibition match scene (11v11 or 5-a-side): builds stadium, ball, two
## squads in their formations, team brains, match rules, camera, HUD and the
## half-time / full-time screens. The user controls one player of their team
## (switching manual + automatic); everyone else is AI. With --bot both teams
## are AI-controlled (soak tests).

var ctx: SimContext
var rules: MatchRules
var ball: Ball
var stadium: StadiumBuilder
var camera: CameraRig
var hud: HUD
var pause_menu: PauseMenu
var teams: Array[TeamData] = []
var brains: Array[TeamBrain] = []
var human: FootballPlayer = null
var human_team := 0
var config := {}
var subs: Substitutions

var _human_ctl: HumanController = null
var _overlay: CanvasLayer = null
var _rng := RandomNumberGenerator.new()
var _switch_cd := 0.0
var _log_timer := 0.0
var _bot_continue := -1.0
var _last_shooter: FootballPlayer = null
var _last_shot_time := -99.0
var _intro: StadiumIntro = null


func _ready() -> void:
	var router := get_node_or_null("/root/SceneRouter")
	config = router.match_config.duplicate() if router != null else {}
	FootballPlayer.use_avatars = GameSettings.player_models == 1
	_rng.randomize()
	var home_i: int = config.get("home", 0)
	var away_i: int = config.get("away", 1)
	if away_i == home_i:
		away_i = (home_i + 1) % ClubLibrary.count()
	var home := ClubLibrary.make(home_i)
	var away := ClubLibrary.make(away_i)
	ClubLibrary.resolve_clash(home, away)
	teams = [home, away]
	human_team = -1 if DebugCapture.bot else int(config.get("human_team", 0))
	var five := str(config.get("format", "11v11")) == "5v5"
	# "club" = the formation / tactics saved in the squad screen (database).
	var fh := str(DebugCapture.args.get("home-formation", config.get("formation", "club")))
	var fa := str(DebugCapture.args.get("away-formation", config.get("away_formation", "club")))
	var f_home := Formation.create("5v5" if five else (home.formation_id if fh == "club" else fh))
	var f_away := Formation.create("5v5" if five else (away.formation_id if fa == "club" else fa))
	if five:
		# 5-a-side uses the first five of the XI in the 5v5 slots; no bench changes.
		home.bench_records.clear()
		away.bench_records.clear()

	var st_id := str(config.get("stadium", StadiumStyle.IDS[clampi(GameSettings.stadium, 0, StadiumStyle.IDS.size() - 1)]))
	if st_id == "home":
		st_id = home.stadium_style if home.stadium_style != "" else "english"
	var st_cfg := {
		"stadium": st_id,
		"time": config.get("time", Atmosphere.TIMES[clampi(GameSettings.time_of_day, 0, 2)]),
		"weather": config.get("weather", Atmosphere.WEATHERS[clampi(GameSettings.weather, 0, 3)]),
		"home_color": home.primary_color, "away_color": away.primary_color,
		"home_name": home.short_name, "away_name": away.short_name,
	}
	stadium = StadiumBuilder.new().configure(DebugCapture.stadium_overrides(st_cfg))
	stadium.name = "Stadium"
	add_child(stadium)
	ball = Ball.new()
	ball.name = "Ball"
	ball.world = BallWorld.create_stadium()
	add_child(ball)
	ctx = SimContext.new(ball, _rng.randi())
	rules = MatchRules.new(ctx, float(config.get("half_seconds", GameSettings.half_real_seconds())))
	# Difficulty = the computer team's decision quality; the user's AI
	# teammates play at Professional level. Watching: both sides use it.
	var level := GameSettings.difficulty
	if DebugCapture.args.has("difficulty"):
		var dv := str(DebugCapture.args["difficulty"])
		level = AIProfile.NAMES.find(dv.capitalize()) if not dv.is_valid_int() else int(dv)
		level = clampi(level, 0, 4)
	var profiles: Array = [AIProfile.for_level(level), AIProfile.for_level(level)]
	if human_team >= 0:
		profiles[human_team] = AIProfile.for_level(2)
	var th := str(DebugCapture.args.get("home-tactics", config.get("tactics", "club")))
	var ta := str(DebugCapture.args.get("away-tactics", config.get("away_tactics", "club")))
	var tactics: Array = [
		TeamTactics.preset(home.tactics_preset if th == "club" else th),
		TeamTactics.preset(away.tactics_preset if ta == "club" else ta),
	]
	brains = MatchFactory.build(ctx, rules, teams, [f_home, f_away] as Array[Formation], -1, 1.0, profiles, tactics)
	for p in ctx.players:
		add_child(p)
	subs = Substitutions.new(rules, ctx, teams)
	if human_team >= 0:
		subs.ai_teams[human_team] = false
	subs.substituted.connect(_on_substitution)

	camera = CameraRig.new()
	camera.name = "Camera"
	camera.ball = ball
	add_child(camera)
	camera.make_current()

	hud = HUD.new()
	add_child(hud)
	var dbg := AIDebugOverlay.new()
	dbg.name = "AIDebug"
	dbg.ctx = ctx
	dbg.difficulty_text = "%s (computer)" % AIProfile.NAMES[level]
	add_child(dbg)
	if DebugCapture.args.has("ai-debug"):
		dbg.set_mode(clampi(int(str(DebugCapture.args["ai-debug"])), 0, 2) if str(DebugCapture.args["ai-debug"]).is_valid_int() else 1)
	hud.minimap.ctx = ctx
	hud.minimap.team_colors = [home.primary_color.lightened(0.15), away.primary_color.lightened(0.15)]
	hud.setup_match(home.short_name, away.short_name, home.primary_color, away.primary_color)

	pause_menu = PauseMenu.new()
	pause_menu.restart_label = "RESTART MATCH"
	pause_menu.restart_requested.connect(func() -> void: SceneRouter.goto_match(config))
	if human_team >= 0 and not five:
		pause_menu.subs = subs
		pause_menu.subs_team = human_team
	add_child(pause_menu)
	if DebugCapture.args.has("open-subs") and pause_menu.subs != null:
		get_tree().create_timer(float(str(DebugCapture.args["open-subs"]))).timeout.connect(func() -> void:
			pause_menu.open()
			pause_menu.open_subs())

	if human_team >= 0:
		_human_ctl = HumanController.new()
		_human_ctl.fallback = OutfieldAI.new(brains[human_team])
		var start := _best_player_near(human_team, Vector3.ZERO)
		_set_human(start)
	else:
		camera.focus_player = null
	camera.attack_side = ctx.attack_side(maxi(human_team, 0))

	_connect_events()
	rules.begin(0)
	_debug_force_restart(str(DebugCapture.args.get("force-restart", "")))
	AudioBank.set_crowd(true)
	DebugCapture.apply_camera_args(camera)
	var want_intro := GameSettings.show_intro and not DebugCapture.bot and not DebugCapture.args.has("capture") \
		and not DebugCapture.args.has("force-restart") and not DebugCapture.args.has("cam-pos")
	if want_intro or DebugCapture.args.has("intro"):
		_intro = StadiumIntro.new()
		add_child(_intro)
		camera.cinematic = true
		hud.visible = false
		_intro.finished.connect(_on_intro_done)
		_intro.start(camera, stadium, "%s  v  %s" % [home.team_name, away.team_name])
	else:
		_on_intro_done()
	DebugCapture.log_event("match started %s vs %s format=%s half_seconds=%.0f" % [home.team_name, away.team_name, "5v5" if five else "11v11", float(config.get("half_seconds", 0.0))])


func _on_intro_done() -> void:
	camera.resume(false)
	hud.visible = not DebugCapture.args.has("no-hud")
	AudioBank.play("whistle", -3.0)
	stadium.crowd_event("kickoff", -1)


func _exit_tree() -> void:
	AudioBank.set_crowd(false)


## Debug / visual-inspection hook (--force-restart=corner|freekick|penalty|throwin).
func _debug_force_restart(kind: String) -> void:
	match kind:
		"corner":
			rules.award(MatchRules.Restart.CORNER, 0, Vector3(FieldDims.HALF_LENGTH - 0.4, 0, FieldDims.HALF_WIDTH - 0.4))
		"freekick":
			rules.award(MatchRules.Restart.FREE_KICK, 0, Vector3(30.0, 0, 6.0))
		"penalty":
			rules.award(MatchRules.Restart.PENALTY, 0, Vector3(FieldDims.HALF_LENGTH - FieldDims.PENALTY_SPOT_DIST, 0, 0))
		"throwin":
			rules.award(MatchRules.Restart.THROW_IN, 0, Vector3(15.0, 0, FieldDims.HALF_WIDTH))


# ------------------------------------------------------------------ control
func _set_human(p: FootballPlayer) -> void:
	if p == null or _human_ctl == null:
		return
	if human != null and human != p:
		human.controller = OutfieldAI.new(brains[human_team])
		human.is_human = false
		if human.model != null:
			human.model.set_controlled(false)
		_human_ctl.charging_action = ""
	human = p
	p.controller = _human_ctl
	p.is_human = true
	if p.model != null:
		p.model.set_controlled(true)
	camera.focus_player = p
	hud.minimap.human = p


func _best_player_near(team: int, point: Vector3, exclude: FootballPlayer = null) -> FootballPlayer:
	var best: FootballPlayer = null
	var bd := INF
	for p in ctx.players:
		if p.team_id != team or p == exclude or p.role == FootballPlayer.Role.GOALKEEPER:
			continue
		var d := (p.position - point).length()
		if d < bd:
			bd = d
			best = p
	return best


func _switch_to_best() -> void:
	if human_team < 0:
		return
	var target: FootballPlayer = null
	var brain := brains[human_team]
	if ctx.possession.holder == null and brain.chaser != null and brain.chaser != human:
		target = brain.chaser
	else:
		target = _best_player_near(human_team, ball.ground_position(), human)
	if target != null:
		_set_human(target)
		_switch_cd = 0.4


# ------------------------------------------------------------------ loop
func _physics_process(dt: float) -> void:
	ctx.camera_basis = camera.global_transform.basis
	if _intro != null and _intro.active:
		# Teams wait in their kick-off positions; only their animation runs.
		for p in ctx.players:
			if p.model != null:
				p.model.animate(dt, p)
		return
	_switch_cd = maxf(0.0, _switch_cd - dt)
	ctx.tick(dt)
	subs.update(dt)
	if _bot_continue > 0.0:
		_bot_continue -= dt
		if _bot_continue <= 0.0:
			_continue_second_half()
	if DebugCapture.log_events:
		_log_timer += dt
		if _log_timer >= 20.0:
			_log_timer = 0.0
			DebugCapture.log_event("status %s score %d-%d phase=%s %s" % [rules.clock_text(), rules.score[0], rules.score[1],
				MatchRules.Phase.keys()[rules.phase], _stats_line()])


func _process(_dt: float) -> void:
	var phase_text := ""
	match rules.phase:
		MatchRules.Phase.STOPPED, MatchRules.Phase.SETUP, MatchRules.Phase.WAIT_RESTART:
			phase_text = MatchRules.RESTART_NAMES[rules.restart] + " · " + teams[rules.restart_team].short_name
		MatchRules.Phase.HALF_TIME:
			phase_text = "HALF-TIME"
		MatchRules.Phase.FULL_TIME:
			phase_text = "FULL-TIME"
		MatchRules.Phase.GOAL:
			phase_text = "GOAL"
	hud.set_score(rules.score[0], rules.score[1], rules.clock_text(), phase_text)
	stadium.set_scoreboard(rules.score[0], rules.score[1], rules.clock_text(), phase_text)
	hud.set_player(human)
	if human != null:
		hud.set_charge(_human_ctl.charging_kind(), _human_ctl.charge, _human_ctl.is_charging())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and _overlay == null:
		pause_menu.open()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("camera_toggle"):
		camera.toggle_mode()
		hud.toast("CAMERA: " + GameSettings.CAMERA_NAMES[camera.mode].to_upper())
	elif event.is_action_pressed("toggle_help"):
		hud.toggle_help()
	elif event.is_action_pressed("switch_player") and human != null and rules.is_live():
		_switch_to_best()


# ------------------------------------------------------------------ events
func _connect_events() -> void:
	var ev := ctx.events
	ev.kicked.connect(_on_kicked)
	ev.ball_contact.connect(_on_contact)
	ev.keeper_save.connect(_on_save)
	ev.possession_changed.connect(_on_possession)
	ev.tackle.connect(func(t: Node3D, _v: Node3D, ok: bool) -> void:
		if ok:
			AudioBank.play("kick", -8.0, 0.8)
		if t == human:
			hud.toast("TACKLE WON" if ok else "MISSED", UITheme.ACCENT if ok else UITheme.DANGER))
	ev.header.connect(func(_p: Node3D) -> void: AudioBank.play("bounce", -4.0, 1.2))
	rules.goal_scored.connect(_on_goal)
	ctx.events.kicked.connect(func(pl: Node3D, kind: int, _power: float) -> void:
		if kind in [KickRequest.Kind.SHOT, KickRequest.Kind.FINESSE_SHOT, KickRequest.Kind.CHIP_SHOT]:
			_last_shooter = pl as FootballPlayer
			_last_shot_time = ctx.time)
	rules.restart_awarded.connect(_on_restart)
	rules.phase_changed.connect(func(ph: int) -> void:
		if ph == MatchRules.Phase.HALF_TIME:
			stadium.screen_message("HALF-TIME", 12.0)
			stadium.crowd_event("applause", -1)
		elif ph == MatchRules.Phase.FULL_TIME:
			stadium.screen_message("FULL-TIME", 30.0)
			stadium.crowd_event("applause", -1))
	rules.foul_called.connect(_on_foul)
	rules.offside_called.connect(_on_offside)
	rules.player_sent_off.connect(_on_sent_off)
	rules.advantage_played.connect(func(_t: int) -> void: hud.toast("ADVANTAGE", UITheme.ACCENT2))
	rules.restart_ready.connect(func(cut: bool) -> void:
		if cut:
			hud.cut_flash())
	rules.half_time.connect(_on_half_time)
	rules.full_time.connect(_on_full_time)
	rules.ball_in_play.connect(func(kind: int) -> void:
		DebugCapture.log_event("ball in play from %s" % MatchRules.RESTART_NAMES[kind]))


func _on_kicked(p: Node3D, kind: int, power: float) -> void:
	AudioBank.play("kick_hard" if power > 0.7 else "kick", -2.0 - (1.0 - power) * 6.0, _rng.randf_range(0.92, 1.08))
	var fp := p as FootballPlayer
	if fp != null and KickRequest.is_shot_kind(kind):
		DebugCapture.log_event("shot %s by %s (team %d)" % [KickRequest.kind_name(kind), fp.display_name, fp.team_id])


func _on_possession(new_holder: Node3D, _old: Node3D) -> void:
	var p := new_holder as FootballPlayer
	if p == null or human_team < 0 or not GameSettings.auto_switch:
		return
	if p.team_id == human_team and p != human and p.role == FootballPlayer.Role.OUTFIELD and _switch_cd <= 0.0:
		_set_human(p)


func _on_save(_k: Node3D, caught: bool) -> void:
	AudioBank.play("groan", -6.0)
	stadium.crowd_event("save", -1)
	hud.toast("SAVED!" if caught else "PARRIED!", UITheme.ACCENT2)
	DebugCapture.log_event("keeper %s" % ("catch" if caught else "parry"))


func _on_contact(flags: int, speed: float) -> void:
	if flags & BallPhysics.HIT_POST:
		AudioBank.play("post", -2.0)
		AudioBank.play("groan", -4.0)
		hud.toast("OFF THE WOODWORK!", UITheme.ACCENT2)
		camera.add_shake(0.4)
		DebugCapture.log_event("woodwork")
	elif flags & BallPhysics.HIT_NET and rules.phase != MatchRules.Phase.GOAL:
		AudioBank.play("net", -10.0)
	elif flags & BallPhysics.HIT_GROUND and speed > 2.5:
		AudioBank.play("bounce", linear_to_db(clampf(speed / 18.0, 0.05, 1.0)) - 4.0)
	elif flags & BallPhysics.HIT_BOARD:
		AudioBank.play("bounce", -6.0, 0.7)


func _on_goal(team: int, scorer: Node3D, own_goal: bool) -> void:
	var fp := scorer as FootballPlayer
	var who := fp.display_name if fp != null else ""
	var sub := "%s  %s'" % [who + (" (OG)" if own_goal else ""), rules.minute()]
	hud.announce("GOAL!", "%s  ·  %s" % [teams[team].team_name.to_upper(), sub], teams[team].primary_color.lightened(0.3), 2.2)
	AudioBank.play("net", -2.0)
	AudioBank.play("cheer", -2.0)
	stadium.crowd_event("goal", team)
	camera.add_shake(1.0)
	DebugCapture.log_event("GOAL team %d by %s own_goal=%s at %s -> %d-%d" % [team, who, own_goal, rules.clock_text(), rules.score[0], rules.score[1]])
	# body language: scorers celebrate, the other side drops heads
	for q: FootballPlayer in ctx.players:
		var am := q.model as AvatarModel
		if am == null:
			continue
		if q.team_id == team:
			am.emote("fb_celebrate_point" if q == fp and not own_goal else ("ual1_Dance" if _rng.randf() < 0.25 else "fb_celebrate"), 5.0)
		else:
			am.emote("fb_react_concede", 5.0)


func _on_restart(kind: int, team: int, spot: Vector3) -> void:
	if kind != MatchRules.Restart.KICK_OFF:
		AudioBank.play("whistle", -6.0)
	var label: String = MatchRules.RESTART_NAMES[kind]
	if kind in [MatchRules.Restart.THROW_IN, MatchRules.Restart.CORNER, MatchRules.Restart.GOAL_KICK]:
		hud.toast("%s · %s" % [label, teams[team].short_name], UITheme.TEXT)
	DebugCapture.log_event("restart %s team %d at (%.1f, %.1f)" % [label, team, spot.x, spot.z])
	# a shot that went out for a goal kick: the shooter reacts to the miss
	if kind == MatchRules.Restart.GOAL_KICK and _last_shooter != null and ctx.time - _last_shot_time < 5.0 \
			and _last_shooter.team_id != team and _last_shooter.model is AvatarModel:
		(_last_shooter.model as AvatarModel).emote("fb_react_miss", 2.4)
	if kind == MatchRules.Restart.GOAL_KICK and _last_shooter != null and ctx.time - _last_shot_time < 5.0 and _last_shooter.team_id != team:
		stadium.crowd_event("chance", _last_shooter.team_id)
		_last_shooter = null
	# The user takes his team's set pieces (except goal kicks).
	if team == human_team and rules.taker != null and rules.taker.role == FootballPlayer.Role.OUTFIELD:
		_set_human(rules.taker)


func _on_foul(offender: Node3D, victim: Node3D, card: int, restart_kind: int) -> void:
	var o := offender as FootballPlayer
	stadium.crowd_event("foul", -1)
	AudioBank.play("whistle", -3.0)
	var txt := "FOUL BY %s" % o.display_name.to_upper()
	if restart_kind == MatchRules.Restart.PENALTY:
		hud.announce("PENALTY!", teams[(victim as FootballPlayer).team_id].team_name.to_upper(), UITheme.DANGER, 1.6)
	if card == 1:
		txt += "  ·  YELLOW CARD"
	elif card == 2:
		txt += "  ·  RED CARD"
	hud.toast(txt, UITheme.DANGER if card == 2 else (Color(1.0, 0.85, 0.1) if card == 1 else UITheme.TEXT))
	DebugCapture.log_event("foul by %s (team %d) card=%d restart=%s" % [o.display_name, o.team_id, card, MatchRules.RESTART_NAMES[restart_kind]])


func _on_offside(p: Node3D) -> void:
	AudioBank.play("whistle", -4.0)
	hud.toast("OFFSIDE · %s" % (p as FootballPlayer).display_name.to_upper(), UITheme.ACCENT2)
	DebugCapture.log_event("offside %s (team %d)" % [(p as FootballPlayer).display_name, (p as FootballPlayer).team_id])


func _on_sent_off(p: Node3D) -> void:
	var fp := p as FootballPlayer
	fp.visible = false
	fp.process_mode = Node.PROCESS_MODE_DISABLED
	DebugCapture.log_event("sent off %s (team %d)" % [fp.display_name, fp.team_id])
	# A dismissed goalkeeper is replaced in goal by an outfield player.
	if fp.role == FootballPlayer.Role.GOALKEEPER:
		var sub := _best_player_near(fp.team_id, FieldDims.goal_centre(rules.own_goal_side(fp.team_id)))
		if sub != null:
			if sub == human:
				_switch_to_best()
			sub.role = FootballPlayer.Role.GOALKEEPER
			var kai := KeeperAI.new()
			kai.brain = brains[fp.team_id]
			kai.profile = brains[fp.team_id].profile
			sub.controller = kai
	if fp == human:
		human = null
		var next := _best_player_near(human_team, ball.ground_position())
		_set_human(next)


func _on_substitution(p: FootballPlayer, off_name: String, on_name: String, team: int) -> void:
	p.rebuild_model()
	if p.model != null:
		p.model.set_controlled(p == human)
	AudioBank.play("whistle", -10.0)
	hud.announce("SUBSTITUTION", "%s   off  %s   ·   on  %s" % [teams[team].short_name, off_name, on_name], teams[team].primary_color.lightened(0.3), 3.0)
	DebugCapture.log_event("substitution team %d: %s off, %s on (minute %d)" % [team, off_name, on_name, rules.minute()])


func _on_half_time() -> void:
	AudioBank.play("whistle_long", -3.0)
	DebugCapture.log_event("HALF-TIME %d-%d %s" % [rules.score[0], rules.score[1], _stats_line()])
	_show_overlay("HALF-TIME", false)
	if DebugCapture.bot:
		_bot_continue = 2.0


func _on_full_time() -> void:
	AudioBank.play("whistle_long", -2.0)
	DebugCapture.log_event("FULL-TIME %d-%d %s" % [rules.score[0], rules.score[1], _stats_line()])
	_show_overlay("FULL-TIME", true)


func _continue_second_half() -> void:
	_bot_continue = -1.0
	if _overlay != null:
		_overlay.queue_free()
		_overlay = null
	rules.start_second_half()
	camera.attack_side = ctx.attack_side(maxi(human_team, 0))
	AudioBank.play("whistle", -3.0)
	DebugCapture.log_event("second half started")


func _stats_line() -> String:
	var parts := []
	for t in 2:
		var s: Dictionary = rules.stats[t]
		parts.append("[T%d shots %d/%d passes %d/%d poss %d%% fouls %d yc %d rc %d corners %d offsides %d]" % [t, s["on_target"], s["shots"],
			s["passes_completed"], s["passes"], rules.possession_percent(t), s["fouls"], s["yellow"], s["red"], s["corners"], s["offsides"]])
	return " ".join(parts)


# ------------------------------------------------------------------ screens
func _show_overlay(title: String, final: bool) -> void:
	_overlay = CanvasLayer.new()
	_overlay.layer = 40
	add_child(_overlay)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UITheme.get_theme()
	_overlay.add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.08, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(cc)
	var panel := PanelContainer.new()
	cc.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	var t := UITheme.label(title, 60, UITheme.ACCENT, 900)
	t.add_theme_font_override("font", UITheme.display_font())
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var sc := UITheme.label("%s   %d - %d   %s" % [teams[0].team_name, rules.score[0], rules.score[1], teams[1].team_name], 32, UITheme.TEXT, 800)
	sc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sc)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 40)
	v.add_child(grid)
	var rows := [["Possession", "%d%%" % rules.possession_percent(0), "%d%%" % rules.possession_percent(1)]]
	for key in [["Shots", "shots"], ["On target", "on_target"], ["Passes completed", "passes_completed"], ["Passes", "passes"],
			["Tackles won", "tackles_won"], ["Fouls", "fouls"], ["Yellow cards", "yellow"], ["Red cards", "red"], ["Corners", "corners"], ["Offsides", "offsides"]]:
		rows.append([key[0], str(rules.stats[0][key[1]]), str(rules.stats[1][key[1]])])
	for r in rows:
		var a := UITheme.label(r[1], 22, UITheme.TEXT, 700)
		a.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		a.custom_minimum_size = Vector2(120, 0)
		grid.add_child(a)
		var m := UITheme.label(r[0], 20, UITheme.TEXT_DIM, 600)
		m.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		m.custom_minimum_size = Vector2(240, 0)
		grid.add_child(m)
		var b := UITheme.label(r[2], 22, UITheme.TEXT, 700)
		b.custom_minimum_size = Vector2(120, 0)
		grid.add_child(b)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(h)
	var first: Button
	if final:
		first = _overlay_button(h, "PLAY AGAIN", func() -> void: SceneRouter.goto_match(config))
	else:
		first = _overlay_button(h, "SECOND HALF", _continue_second_half)
	_overlay_button(h, "MAIN MENU", func() -> void: SceneRouter.goto_menu())
	first.grab_focus()


func _overlay_button(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(260, 58)
	b.pressed.connect(func() -> void:
		AudioBank.play("ui_click", -4.0)
		cb.call())
	parent.add_child(b)
	return b
