extends Node3D
## Front end: live stadium with an orbiting camera behind the menu UI.
## Every button leads to implemented functionality (no placeholders).

const SQUAD_INFO := ["viewer", "SQUAD VIEWER (3D)", "Inspect every footballer up close: rotate the 3D model, look at faces, hair, kits (home / away / keeper), boots and body proportions, and preview the animations."]
const DB_INFO := ["squads", "SQUADS & DATABASE", "18 fictional teams (two leagues and four national sides), 322 players. Pick line-ups, formations, tactics, captains and set-piece takers; transfer players; export or import CSV. Ratings are internal FOOTBALL 27 ratings."]
const MATCH_INFO := ["match", "EXHIBITION MATCH", "Full football match against an AI side: 11 v 11 or 5-a-side, kick-offs, throw-ins, corners, goal kicks, free kicks, penalties, offside, fouls and cards, half-time and full-time. Play or watch AI vs AI."]
const MODES := [
	["free", "TRAINING GROUND", "Free practice with an AI teammate against a reactive goalkeeper. Pass, dribble, shoot, switch players. Tracks goals, shots and pass accuracy."],
	["shooting", "SHOOTING CHALLENGE", "60 seconds. Random spots between 17 and 28 metres. Beat the keeper — top-corner goals count double."],
	["1v1", "1V1 ATTACK", "Ten attempts to beat a pressing AI defender and the goalkeeper. Tackles, jockeying and 1v1 keeper rushes."],
]

var _cam: Camera3D
var _t := 0.0
var _info_title: Label
var _info_body: Label
var _info_best: Label
var _info_panel: Control
var _menu_box: VBoxContainer
var _settings: SettingsPanel
var _match_setup: MatchSetupPanel
var _tagline: Label
var _bindings: KeyBindingsPanel
var _controls: PanelContainer
var _players: Array[FootballPlayer] = []
var _first_button: Button


func _ready() -> void:
	FootballPlayer.use_avatars = GameSettings.player_models == 1
	var stadium := StadiumBuilder.new().configure(DebugCapture.stadium_overrides({
		"stadium": StadiumStyle.IDS[clampi(GameSettings.stadium, 0, StadiumStyle.IDS.size() - 1)],
		"time": Atmosphere.TIMES[clampi(GameSettings.time_of_day, 0, 2)],
		"weather": Atmosphere.WEATHERS[clampi(GameSettings.weather, 0, 3)]}))
	add_child(stadium)
	var ball := Ball.new()
	add_child(ball)
	ball.place(Vector3(0, 0, 0))
	var team := ClubLibrary.make(0)
	var rival := ClubLibrary.make(1)
	var spots := [[team, 9, Vector3(-0.9, 0, 0.4), Vector3(1, 0, -0.3)], [rival, 10, Vector3(1.2, 0, -0.6), Vector3(-1, 0, 0.4)], [team, 10, Vector3(-3.5, 0, -3), Vector3(1, 0, 0.5)]]
	for s in spots:
		var td: TeamData = s[0]
		var p := FootballPlayer.new()
		p.setup(FootballPlayer.Role.OUTFIELD, 0 if td == team else 1, td.attributes[s[1]], td.player_names[s[1]], td.numbers[s[1]])
		p.kit_primary = td.primary_color
		p.kit_shorts = td.shorts_color
		p.kit_socks = td.primary_color
		p.kit_def = td.kit("home")
		MatchFactory.apply_record(p, td.starter_records[s[1]], td)
		p.position = s[2]
		p.facing = (s[3] as Vector3).normalized()
		p.rotation.y = atan2(p.facing.x, p.facing.z)
		add_child(p)
		_players.append(p)

	_cam = Camera3D.new()
	_cam.fov = 40.0
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_cam)
	_cam.make_current()
	_build_ui()
	AudioBank.set_crowd(true)


func _exit_tree() -> void:
	AudioBank.set_crowd(false)


func _process(dt: float) -> void:
	if _info_panel != null:
		_info_panel.visible = _menu_box.visible
	_t += dt
	var a := _t * 0.06 + 0.6
	var r := 15.0 + sin(_t * 0.1) * 3.0
	_cam.position = Vector3(cos(a) * r, 3.2 + sin(_t * 0.13) * 1.0, sin(a) * r)
	_cam.look_at(Vector3(0, 0.9, 0), Vector3.UP)


func _physics_process(dt: float) -> void:
	for p in _players:
		p.post_ball_update(dt)


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UITheme.get_theme()
	layer.add_child(root)

	# Left gradient for legibility
	var grad := TextureRect.new()
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.03, 0.05, 0.11, 0.95))
	g.set_color(1, Color(0.03, 0.05, 0.11, 0.0))
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(1, 0)
	grad.texture = gt
	grad.stretch_mode = TextureRect.STRETCH_SCALE
	grad.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	grad.offset_right = 1150
	grad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(grad)

	var left := VBoxContainer.new()
	left.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	left.offset_left = 96
	left.offset_top = 90
	left.offset_right = 700
	left.offset_bottom = -60
	left.add_theme_constant_override("separation", 10)
	root.add_child(left)

	var logo_small := UITheme.label("F O O T B A L L", 34, UITheme.TEXT, 800)
	logo_small.add_theme_font_override("font", UITheme.display_font())
	left.add_child(logo_small)
	var logo := UITheme.label("27", 168, UITheme.ACCENT, 900)
	logo.add_theme_font_override("font", UITheme.display_font())
	logo.add_theme_constant_override("line_spacing", -40)
	left.add_child(logo)
	var tag := UITheme.label("THE BEAUTIFUL GAME, ENGINEERED.", 18, UITheme.ACCENT2, 700)
	left.add_child(tag)
	_tagline = tag
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 26)
	left.add_child(spacer)

	_menu_box = VBoxContainer.new()
	_menu_box.add_theme_constant_override("separation", 10)
	left.add_child(_menu_box)
	var mb := _menu_button(MATCH_INFO[1], func() -> void:
		_open(_match_setup)
		_match_setup.focus_first())
	mb.focus_entered.connect(_show_info.bind(MATCH_INFO))
	mb.mouse_entered.connect(_show_info.bind(MATCH_INFO))
	_first_button = mb
	for m in MODES:
		var b := _menu_button(m[1], func() -> void: SceneRouter.goto_training(m[0]))
		b.focus_entered.connect(_show_info.bind(m))
		b.mouse_entered.connect(_show_info.bind(m))
		if _first_button == null:
			_first_button = b
	var dbb := _menu_button(DB_INFO[1], func() -> void:
		_open(_squads)
		_squads.focus_first())
	dbb.focus_entered.connect(_show_info.bind(DB_INFO))
	dbb.mouse_entered.connect(_show_info.bind(DB_INFO))
	var sq := _menu_button(SQUAD_INFO[1], func() -> void: SceneRouter.goto_inspect())
	sq.focus_entered.connect(_show_info.bind(SQUAD_INFO))
	sq.mouse_entered.connect(_show_info.bind(SQUAD_INFO))
	_menu_button("CONTROLS", func() -> void: _open(_controls))
	_menu_button("SETTINGS", func() -> void:
		_open(_settings)
		_settings.focus_first())
	_menu_button("QUIT", func() -> void: get_tree().quit())

	var foot := UITheme.label("v%s  ·  Phase 5: football database & squads  ·  original game, fictional clubs and players" % ProjectSettings.get_setting("application/config/version"), 15, UITheme.TEXT_DIM)
	foot.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	foot.offset_left = 96
	foot.offset_top = -48
	foot.offset_right = 1400
	foot.offset_bottom = -20
	root.add_child(foot)

	# Info panel (right)
	var info := PanelContainer.new()
	info.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	info.offset_left = -620
	info.offset_right = -96
	info.offset_top = 40
	info.offset_bottom = 330
	info.add_theme_stylebox_override("panel", UITheme.box(Color(0.05, 0.08, 0.17, 0.82), 16, 1, Color(1, 1, 1, 0.08)))
	root.add_child(info)
	_info_panel = info
	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", 10)
	info.add_child(iv)
	_info_title = UITheme.label("", 34, UITheme.ACCENT, 900)
	_info_title.add_theme_font_override("font", UITheme.display_font())
	iv.add_child(_info_title)
	_info_body = UITheme.label("", 20, UITheme.TEXT)
	_info_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_body.custom_minimum_size = Vector2(480, 0)
	iv.add_child(_info_body)
	_info_best = UITheme.label("", 20, UITheme.ACCENT2, 700)
	iv.add_child(_info_best)

	# Overlays
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.offset_top = 90.0   # keep overlays clear of the logo
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(cc)
	_settings = SettingsPanel.new()
	_settings.visible = false
	_settings.closed.connect(_close_overlays)
	cc.add_child(_settings)
	_squads = SquadScreen.new()
	_squads.visible = false
	_squads.closed.connect(_close_overlays)
	cc.add_child(_squads)
	_match_setup = MatchSetupPanel.new()
	_match_setup.visible = false
	_match_setup.closed.connect(_close_overlays)
	cc.add_child(_match_setup)
	_bindings = KeyBindingsPanel.new()
	_bindings.visible = false
	_bindings.closed.connect(func() -> void:
		_bindings.visible = false
		_controls_body.text = _controls_text()
		_controls.visible = true
		(_controls.get_child(0).get_child(2).get_child(0) as Button).grab_focus())
	cc.add_child(_bindings)
	_controls = PanelContainer.new()
	_controls.visible = false
	cc.add_child(_controls)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 12)
	_controls.add_child(cv)
	var ct := UITheme.label("CONTROLS", 40, UITheme.TEXT, 900)
	ct.add_theme_font_override("font", UITheme.display_font())
	cv.add_child(ct)
	_controls_body = UITheme.label(_controls_text(), 18, UITheme.TEXT)
	_controls_body.add_theme_font_override("font", HUD._mono())
	cv.add_child(_controls_body)
	var ch := HBoxContainer.new()
	ch.add_theme_constant_override("separation", 12)
	cv.add_child(ch)
	var custom := Button.new()
	custom.text = "CUSTOMISE"
	custom.custom_minimum_size = Vector2(220, 52)
	custom.pressed.connect(func() -> void:
		_controls.visible = false
		_bindings.visible = true
		_bindings.focus_first())
	ch.add_child(custom)
	var back := Button.new()
	back.text = "BACK"
	back.custom_minimum_size = Vector2(220, 52)
	back.pressed.connect(_close_overlays)
	ch.add_child(back)

	_show_info(MATCH_INFO)
	_first_button.grab_focus()
	# Visual-inspection hook: --menu-panel=match|bindings|controls|settings
	match str(DebugCapture.args.get("menu-panel", "")):
		"match":
			_open(_match_setup)
		"bindings":
			_menu_box.visible = false
			_bindings.visible = true
		"controls":
			_open(_controls)
		"settings":
			_open(_settings)
		"squads":
			_open(_squads)


var _controls_body: Label
var _squads: SquadScreen


func _controls_text() -> String:
	return GameSettings.help_lines() + "\n\nHold a kick button to charge power; release to strike. Aim with the movement direction.\nNear a dropping ball any kick button heads or volleys it. Lob from wide in the final third = cross.\nWithout the ball: Shoot = standing tackle, Lob = slide tackle. Keyboard and Xbox-style pads supported."


func _menu_button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(460, 62)
	b.add_theme_font_size_override("font_size", 26)
	b.add_theme_font_override("font", UITheme.font(800))
	b.pressed.connect(func() -> void:
		AudioBank.play("ui_click", -4.0)
		cb.call())
	b.mouse_entered.connect(func() -> void: AudioBank.play("ui_hover", -14.0))
	b.focus_entered.connect(func() -> void:
		var tw := b.create_tween()
		tw.tween_property(b, "position:x", 14.0, 0.12))
	b.focus_exited.connect(func() -> void:
		var tw := b.create_tween()
		tw.tween_property(b, "position:x", 0.0, 0.12))
	_menu_box.add_child(b)
	return b


func _show_info(m: Array) -> void:
	_info_title.text = m[1]
	_info_body.text = m[2]
	match m[0]:
		"match":
			_info_best.text = "Match length: %d minutes · Difficulty: %s" % [GameSettings.MATCH_LENGTHS[GameSettings.match_length], GameSettings.DIFFICULTY_NAMES[GameSettings.difficulty]]
		"shooting":
			_info_best.text = "Personal best: %d" % GameSettings.best_shooting
		"1v1":
			_info_best.text = "Personal best: %d / 10" % GameSettings.best_one_v_one
		_:
			_info_best.text = "Difficulty: %s" % GameSettings.DIFFICULTY_NAMES[GameSettings.difficulty]


func _open(panel: Control) -> void:
	_menu_box.visible = false
	_tagline.visible = false
	panel.visible = true
	if panel == _controls:
		_controls_body.text = _controls_text()
		(_controls.get_child(0).get_child(2).get_child(1) as Button).grab_focus()


func _close_overlays() -> void:
	_settings.visible = false
	_controls.visible = false
	_match_setup.visible = false
	_squads.visible = false
	_bindings.visible = false
	_menu_box.visible = true
	_tagline.visible = true
	_first_button.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if _bindings.is_listening():
		return
	if event.is_action_pressed("pause") and not _menu_box.visible:
		_close_overlays()
		get_viewport().set_input_as_handled()
