class_name TrainingSession
extends Node3D
## Training ground scene. Builds stadium, ball, players, camera, HUD and runs
## one of three drills:
##   free      — striker + AI teammate vs AI goalkeeper, open play, stats.
##   shooting  — 60-second shooting challenge from random spots vs keeper.
##   1v1       — 10 rounds: beat an AI defender and the keeper.

const DRILLS := {
	"free": ["Free Training", "Pass, dribble and shoot with your AI teammate."],
	"shooting": ["Shooting Challenge", "Score as many as you can in 60 seconds. Top corners score double."],
	"1v1": ["1v1 Attack", "Beat the defender and the keeper. 10 attempts."],
}
const SHOOT_TIME := 60.0
const ONE_V_ONE_ROUNDS := 10

var drill := "free"
var ctx: SimContext
var ball: Ball
var stadium: StadiumBuilder
var camera: CameraRig
var hud: HUD
var pause_menu: PauseMenu
var human: FootballPlayer
var teammate: FootballPlayer
var keeper: FootballPlayer
var defender: FootballPlayer
var home_team: TeamData
var away_team: TeamData

var _human_ctl: PlayerController
var _rng := RandomNumberGenerator.new()
var _reset_timer := -1.0
var _out_timer := 0.0
var _attempt_open := false
var _goal_locked := false
var _pending_pass := false
var _results_layer: CanvasLayer
var _finished := false

# Stats
var goals := 0
var shots := 0
var on_target := 0
var passes_made := 0
var passes_done := 0
var score := 0
var time_left := SHOOT_TIME
var round_index := 0
var rounds_won := 0


func _ready() -> void:
	var router := get_node_or_null("/root/SceneRouter")
	drill = router.drill_id if router != null else "free"
	FootballPlayer.use_avatars = GameSettings.player_models == 1
	if not DRILLS.has(drill):
		drill = "free"
	_rng.randomize()
	home_team = ClubLibrary.make(0)
	away_team = ClubLibrary.make(1)

	stadium = StadiumBuilder.new().configure(DebugCapture.stadium_overrides({"stadium": "training", "time": "day", "weather": "clear",
		"home_color": home_team.primary_color, "away_color": away_team.primary_color, "home_name": home_team.short_name, "away_name": away_team.short_name}))
	stadium.name = "Stadium"
	add_child(stadium)

	ball = Ball.new()
	ball.name = "Ball"
	ball.world = BallWorld.create_stadium()
	add_child(ball)
	ctx = SimContext.new(ball, _rng.randi())

	human = _spawn(home_team, 9, 0, FootballPlayer.Role.OUTFIELD)
	keeper = _spawn(away_team, 0, 1, FootballPlayer.Role.GOALKEEPER)
	var kai := KeeperAI.new()
	kai.skill_scale = GameSettings.keeper_skill_scale()
	kai.return_target = human
	keeper.controller = kai
	if drill == "free":
		teammate = _spawn(home_team, 10, 0, FootballPlayer.Role.OUTFIELD)
		teammate.controller = SupportAI.new()
	if drill == "1v1":
		defender = _spawn(away_team, 2, 1, FootballPlayer.Role.OUTFIELD)
		var dai := DefenderAI.new()
		dai.aggression = GameSettings.defender_aggression()
		defender.controller = dai

	_human_ctl = AttackerBot.new() if DebugCapture.bot else HumanController.new()
	human.controller = _human_ctl
	human.is_human = true

	camera = CameraRig.new()
	camera.name = "Camera"
	camera.ball = ball
	camera.focus_player = human
	camera.attack_side = 1
	camera.allow_free = true   # free orbit camera in training
	add_child(camera)
	camera.make_current()
	DebugCapture.apply_camera_args(camera)

	hud = HUD.new()
	add_child(hud)
	hud.minimap.ctx = ctx
	hud.minimap.team_colors = [home_team.primary_color.lightened(0.2), away_team.primary_color.lightened(0.25)]
	hud.minimap.human = human
	hud.set_title(DRILLS[drill][0], DRILLS[drill][1])

	pause_menu = PauseMenu.new()
	pause_menu.restart_requested.connect(func() -> void: SceneRouter.goto_training(drill))
	add_child(pause_menu)

	ctx.events.kicked.connect(_on_kicked)
	ctx.events.ball_contact.connect(_on_contact)
	ctx.events.keeper_save.connect(_on_save)
	ctx.events.possession_changed.connect(_on_possession)
	ctx.events.tackle.connect(_on_tackle)

	_set_human(human)
	_start_drill()
	AudioBank.set_crowd(true)
	DebugCapture.log_event("training started drill=%s" % drill)


func _exit_tree() -> void:
	AudioBank.set_crowd(false)


func _spawn(team: TeamData, idx: int, team_id: int, role: FootballPlayer.Role) -> FootballPlayer:
	var p := FootballPlayer.new()
	p.setup(role, team_id, team.attributes[idx], team.player_names[idx], team.numbers[idx])
	p.kit_primary = team.keeper_color if role == FootballPlayer.Role.GOALKEEPER else team.primary_color
	p.kit_shorts = team.shorts_color if role != FootballPlayer.Role.GOALKEEPER else team.keeper_color.darkened(0.5)
	p.kit_socks = p.kit_primary
	p.kit_def = team.kit("keeper") if role == FootballPlayer.Role.GOALKEEPER else team.kit("home")
	if idx < team.starter_records.size():
		MatchFactory.apply_record(p, team.starter_records[idx], team)
	var tones := [Color(0.93, 0.76, 0.62), Color(0.78, 0.58, 0.44), Color(0.55, 0.38, 0.26), Color(0.36, 0.24, 0.16)]
	var hairs := [Color(0.08, 0.06, 0.05), Color(0.25, 0.15, 0.08), Color(0.55, 0.4, 0.2), Color(0.04, 0.04, 0.04)]
	var h := hash(p.display_name)
	p.skin_tone = tones[absi(h) % tones.size()]
	p.hair_color = hairs[absi(h / 7) % hairs.size()]
	p.name = p.display_name.replace(" ", "_")
	add_child(p)
	ctx.add_player(p)
	return p


func _set_human(p: FootballPlayer) -> void:
	for q in ctx.players:
		if q.model != null:
			q.model.set_controlled(q == p)
	human = p
	camera.focus_player = p
	hud.minimap.human = p
	if keeper != null:
		(keeper.controller as KeeperAI).return_target = p


# ------------------------------------------------------------------ drills
func _start_drill() -> void:
	_finished = false
	match drill:
		"free":
			_place_player(human, Vector3(22, 0, 6), Vector3(1, 0, 0))
			_place_player(teammate, Vector3(30, 0, -14), Vector3(1, 0, 0))
			_place_player(keeper, Vector3(FieldDims.HALF_LENGTH - 1.0, 0, 0), Vector3(-1, 0, 0))
			ball.place(human.position + Vector3(0.7, 0, 0))
		"shooting":
			time_left = SHOOT_TIME
			score = 0
			_place_player(keeper, Vector3(FieldDims.HALF_LENGTH - 1.0, 0, 0), Vector3(-1, 0, 0))
			_next_shooting_ball()
		"1v1":
			round_index = 0
			rounds_won = 0
			_start_round()
	_update_stats()


func _place_player(p: FootballPlayer, pos: Vector3, face: Vector3) -> void:
	if p == null:
		return
	p.position = pos
	p.velocity = Vector3.ZERO
	p.facing = face.normalized()
	p.rotation.y = atan2(p.facing.x, p.facing.z)
	p.action = FootballPlayer.Action.NONE
	p.buffered_kick = null
	p.kick_ignore_time = 0.0
	p.reset_physics_interpolation()


func _next_shooting_ball() -> void:
	var dist := _rng.randf_range(17.0, 28.0)
	var ang := _rng.randf_range(-0.75, 0.75)
	var spot := Vector3(FieldDims.HALF_LENGTH - cos(ang) * dist, 0, sin(ang) * dist)
	var to_goal := (FieldDims.goal_centre(1) - spot).normalized()
	_place_player(human, spot - to_goal * 1.4, to_goal)
	ball.place(spot - to_goal * 0.6)
	_attempt_open = true
	_goal_locked = false


func _start_round() -> void:
	round_index += 1
	_goal_locked = false
	_attempt_open = true
	var z := _rng.randf_range(-12.0, 12.0)
	_place_player(human, Vector3(12, 0, z), Vector3(1, 0, 0))
	ball.place(Vector3(12.7, 0, z))
	_place_player(defender, Vector3(28, 0, z * 0.5), Vector3(-1, 0, 0))
	_place_player(keeper, Vector3(FieldDims.HALF_LENGTH - 1.0, 0, 0), Vector3(-1, 0, 0))
	hud.toast("ATTEMPT %d / %d" % [round_index, ONE_V_ONE_ROUNDS], UITheme.ACCENT2)


func _end_attempt(success: bool, text: String, color: Color) -> void:
	if not _attempt_open:
		return
	_attempt_open = false
	DebugCapture.log_event("attempt ended: %s %s" % ["success" if success else "fail", text])
	match drill:
		"shooting":
			if not success:
				hud.toast(text, color)
			_reset_timer = 1.3
		"1v1":
			if success:
				rounds_won += 1
			else:
				hud.toast(text, color)
			_reset_timer = 1.8
		_:
			_reset_timer = 2.4 if success else -1.0
	_update_stats()


func _update_stats() -> void:
	match drill:
		"free":
			var acc := 0 if passes_made == 0 else int(round(100.0 * passes_done / passes_made))
			hud.set_stats("Goals  %d    Shots  %d    On target  %d\nPasses  %d / %d  (%d%%)" % [goals, shots, on_target, passes_done, passes_made, acc])
			hud.set_timer(-1.0)
		"shooting":
			hud.set_stats("Score  %d    Shots  %d\nBest  %d" % [score, shots, GameSettings.best_shooting])
		"1v1":
			hud.set_stats("Won  %d / %d\nBest  %d" % [rounds_won, mini(round_index, ONE_V_ONE_ROUNDS), GameSettings.best_one_v_one])
			hud.set_timer(-1.0)


func _finish_drill() -> void:
	_finished = true
	var title := ""
	var lines := ""
	var record := false
	match drill:
		"shooting":
			record = GameSettings.set_record("shooting", score)
			title = "TIME!"
			lines = "Score  %d\nShots  %d    Goals  %d\nBest  %d" % [score, shots, goals, GameSettings.best_shooting]
		"1v1":
			record = GameSettings.set_record("one_v_one", rounds_won)
			title = "DRILL COMPLETE"
			lines = "You won %d of %d attempts\nBest  %d" % [rounds_won, ONE_V_ONE_ROUNDS, GameSettings.best_one_v_one]
	AudioBank.play("whistle_long", -4.0)
	_show_results(title, lines, record)
	DebugCapture.log_event("drill finished: %s" % lines.replace("\n", " | "))


func _show_results(title: String, lines: String, record: bool) -> void:
	_results_layer = CanvasLayer.new()
	_results_layer.layer = 40
	add_child(_results_layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UITheme.get_theme()
	_results_layer.add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.08, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(cc)
	var panel := PanelContainer.new()
	cc.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)
	var t := UITheme.label(title, 64, UITheme.ACCENT, 900)
	t.add_theme_font_override("font", UITheme.display_font())
	v.add_child(t)
	if record:
		v.add_child(UITheme.label("NEW PERSONAL BEST!", 26, UITheme.ACCENT2, 800))
	v.add_child(UITheme.label(lines, 28, UITheme.TEXT, 600))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	v.add_child(h)
	var retry := Button.new()
	retry.text = "TRY AGAIN"
	retry.custom_minimum_size = Vector2(240, 58)
	retry.pressed.connect(func() -> void: SceneRouter.goto_training(drill))
	h.add_child(retry)
	var menu := Button.new()
	menu.text = "MAIN MENU"
	menu.custom_minimum_size = Vector2(240, 58)
	menu.pressed.connect(func() -> void: SceneRouter.goto_menu())
	h.add_child(menu)
	retry.grab_focus()


# ------------------------------------------------------------------ loop
func _physics_process(dt: float) -> void:
	ctx.camera_basis = camera.global_transform.basis
	if _finished:
		for p in ctx.players:
			p.move_intent = Vector3.ZERO
	ctx.tick(dt)
	if _finished:
		return
	_check_goal()
	_check_out_of_play(dt)
	if drill == "1v1" and _attempt_open:
		var holder := ctx.possession.holder
		if holder == defender or (ball.last_kicker == defender and ball.state.velocity.length() > 6.0):
			_end_attempt(false, "DEFENDER WINS IT", UITheme.DANGER)
	if drill == "shooting":
		time_left -= dt
		hud.set_timer(maxf(time_left, 0.0))
		if time_left <= 0.0 and not _attempt_open:
			_finish_drill()
			return
		if time_left <= 0.0 and _attempt_open and ball.state.velocity.length() < 0.5:
			_finish_drill()
			return
	if _reset_timer > 0.0:
		_reset_timer -= dt
		if _reset_timer <= 0.0:
			_after_reset_delay()


func _after_reset_delay() -> void:
	_reset_timer = -1.0
	match drill:
		"shooting":
			if time_left > 0.0:
				_next_shooting_ball()
			else:
				_finish_drill()
		"1v1":
			if round_index >= ONE_V_ONE_ROUNDS:
				_finish_drill()
			else:
				_start_round()
		_:
			_restart_free_play()


## Free play restart: bring the striker back onto the pitch with the ball.
func _restart_free_play() -> void:
	_goal_locked = false
	_attempt_open = false
	var spot := FieldDims.clamp_to_pitch(human.position, 3.0)
	spot.x = minf(spot.x, FieldDims.HALF_LENGTH - 20.0)
	var face := (FieldDims.goal_centre(1) - spot).normalized()
	_place_player(human, spot, face)
	_place_player(keeper, Vector3(FieldDims.HALF_LENGTH - 1.0, 0, 0), Vector3(-1, 0, 0))
	ball.place(spot + face * 0.7)


func _check_goal() -> void:
	if _goal_locked:
		return
	var bp := ball.state.position
	for side in [1, -1]:
		if FieldDims.is_goal(bp, BallPhysics.RADIUS, side):
			_goal_locked = true
			_on_goal(side)
			return


func _on_goal(side: int) -> void:
	var scorer := ctx.possession.last_touch
	var by_us := scorer != null and scorer.team_id == 0
	if side != 1 or not by_us:
		hud.announce("OWN GOAL", "", UITheme.DANGER, 1.5)
		_end_attempt(false, "", UITheme.DANGER)
		return
	goals += 1
	var top_corner := absf(ball.state.position.z) > FieldDims.GOAL_WIDTH * 0.5 - 0.9 and ball.state.position.y > 1.55
	var pts := 2 if top_corner and drill == "shooting" else 1
	score += pts
	var sub := scorer.display_name if scorer != null else ""
	if top_corner:
		sub += "   ·   TOP CORNER" + ("  +2" if drill == "shooting" else "")
	hud.announce("GOAL!", sub, UITheme.ACCENT, 1.6)
	AudioBank.play("net", -2.0)
	AudioBank.play("cheer", -3.0)
	stadium.excite(1.0)
	camera.add_shake(1.0)
	DebugCapture.log_event("GOAL by %s (top_corner=%s)" % [sub, top_corner])
	on_target += 1
	_end_attempt(true, "", UITheme.ACCENT)


func _check_out_of_play(dt: float) -> void:
	if _goal_locked or ball.held_by != null:
		_out_timer = 0.0
		return
	if FieldDims.is_out_of_play(ball.state.position, BallPhysics.RADIUS):
		_out_timer += dt
		if _out_timer > 0.05 and _out_timer - dt <= 0.05:
			var past_goal_line := absf(ball.state.position.x) > FieldDims.HALF_LENGTH
			var text := "WIDE" if past_goal_line and ball.state.position.y < FieldDims.GOAL_HEIGHT else ("OVER THE BAR" if past_goal_line else "OUT OF PLAY")
			if _attempt_open:
				_end_attempt(false, text, UITheme.DANGER)
				if drill == "free":
					hud.toast(text, UITheme.DANGER)
			DebugCapture.log_event("ball out: %s" % text)
		if _out_timer > 1.6 and drill == "free":
			_out_timer = 0.0
			_restart_free_play()
	else:
		_out_timer = 0.0


# ------------------------------------------------------------------ events
func _on_kicked(p: Node3D, kind: int, power: float) -> void:
	AudioBank.play("kick_hard" if power > 0.7 else "kick", -2.0 - (1.0 - power) * 6.0, _rng.randf_range(0.92, 1.08))
	var fp := p as FootballPlayer
	if fp == null or fp.team_id != 0:
		return
	if kind == KickRequest.Kind.SHOT or kind == KickRequest.Kind.FINESSE_SHOT:
		shots += 1
		if drill == "free":
			_attempt_open = true  # drills open attempts themselves at each restart
		DebugCapture.log_event("shot by %s kind=%s power=%.2f" % [fp.display_name, KickRequest.kind_name(kind), power])
	elif kind in [KickRequest.Kind.GROUND_PASS, KickRequest.Kind.THROUGH_PASS, KickRequest.Kind.LOB_PASS]:
		if fp == human:
			passes_made += 1
			_pending_pass = true
	_update_stats()


func _on_possession(new_holder: Node3D, _old: Node3D) -> void:
	var p := new_holder as FootballPlayer
	if _pending_pass and p != null:
		_pending_pass = false
		if p.team_id == 0 and p != ball.last_kicker:
			passes_done += 1
			hud.toast("PASS COMPLETE", UITheme.ACCENT2)
		elif p.team_id != 0:
			hud.toast("PASS INTERCEPTED", UITheme.DANGER)
		_update_stats()


func _on_save(_k: Node3D, caught: bool) -> void:
	if _goal_locked:
		return
	on_target += 1
	AudioBank.play("groan", -6.0)
	stadium.excite(0.4)
	DebugCapture.log_event("keeper %s" % ("catch" if caught else "parry"))
	if caught:
		_end_attempt(false, "SAVED!", UITheme.ACCENT2)
		if drill == "free":
			hud.toast("SAVED!", UITheme.ACCENT2)
	else:
		hud.toast("PARRIED!", UITheme.ACCENT2)
	_update_stats()


func _on_contact(flags: int, speed: float) -> void:
	if flags & BallPhysics.HIT_POST:
		AudioBank.play("post", -2.0)
		AudioBank.play("groan", -4.0)
		hud.toast("OFF THE WOODWORK!", UITheme.ACCENT2)
		camera.add_shake(0.4)
		DebugCapture.log_event("woodwork")
	elif flags & BallPhysics.HIT_NET and not _goal_locked:
		AudioBank.play("net", -10.0)
	elif flags & BallPhysics.HIT_GROUND and speed > 2.5:
		AudioBank.play("bounce", linear_to_db(clampf(speed / 18.0, 0.05, 1.0)) - 4.0)
	elif flags & BallPhysics.HIT_BOARD:
		AudioBank.play("bounce", -6.0, 0.7)


func _on_tackle(tackler: Node3D, _victim: Node3D, success: bool) -> void:
	DebugCapture.log_event("tackle %s" % ("won" if success else "missed"))
	if success:
		AudioBank.play("kick", -8.0, 0.8)
	if tackler == human:
		hud.toast("TACKLE WON" if success else "MISSED TACKLE", UITheme.ACCENT if success else UITheme.DANGER)


# ------------------------------------------------------------------ input / HUD
func _process(_dt: float) -> void:
	hud.set_player(human)
	var hc := _human_ctl as HumanController
	if hc != null:
		hud.set_charge(hc.charging_kind(), hc.charge, hc.is_charging())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and not _finished:
		pause_menu.open()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("camera_toggle"):
		camera.toggle_mode()
		hud.toast("CAMERA: " + GameSettings.CAMERA_NAMES[camera.mode].to_upper())
	elif event.is_action_pressed("toggle_help"):
		hud.toggle_help()
	elif event.is_action_pressed("reset_ball") and drill == "free":
		_restart_free_play()
		hud.toast("BALL RESET")
	elif event.is_action_pressed("switch_player") and teammate != null:
		_switch_player()


func _switch_player() -> void:
	var other := teammate
	var old := human
	old.controller = SupportAI.new()
	old.is_human = false
	other.controller = _human_ctl
	other.is_human = true
	teammate = old
	_set_human(other)
	hud.toast("SWITCHED TO %s" % other.display_name.to_upper(), UITheme.ACCENT)
