extends Node
## Persistent user settings (user://settings.cfg), input map and records.
## apply() pushes display / audio settings to the engine; scenes listen to
## `changed` for graphics quality and camera preferences.

signal changed

const PATH := "user://settings.cfg"
const QUALITY_NAMES := ["Low", "Medium", "High", "Ultra"]
## AI difficulty = decision quality (see AIProfile), never physical advantages.
const DIFFICULTY_NAMES := ["Beginner", "Amateur", "Professional", "World Class", "Legendary"]
const CAMERA_NAMES := ["Broadcast", "Pro (behind player)", "Pitch-side", "Aerial"]
const ZOOM_NAMES := ["Near", "Normal", "Far"]
## Real minutes per match (two halves); the clock always shows 90 minutes.
const MATCH_LENGTHS := [4, 6, 10, 16, 20, 30, 90]

var fullscreen := false
var vsync := true
var quality := 2
## 1 = rigged MakeHuman-based footballers, 0 = light primitive bodies.
var player_models := 1
var camera_mode := 0
var camera_zoom := 1
var master_volume := 0.8
var crowd_volume := 0.6
var difficulty := 2
var show_help := true
var best_shooting := 0
var best_one_v_one := 0
var match_length := 2          # index into MATCH_LENGTHS
var auto_switch := true
var stadium := 0               # index into StadiumStyle.IDS
var time_of_day := 0           # index into Atmosphere.TIMES
var weather := 0               # index into Atmosphere.WEATHERS
var show_intro := true
## Per-action binding overrides: action -> {"key": physical keycode, "joy": encoded pad input}
var bindings := {}


func _ready() -> void:
	setup_input_map()
	load_settings()
	apply()


## Training-drill keeper: scales his reaction / dive commitment (not his reach).
func keeper_skill_scale() -> float:
	return [0.75, 0.88, 1.0, 1.1, 1.2][clampi(difficulty, 0, 4)]


func defender_aggression() -> float:
	return [0.3, 0.45, 0.6, 0.75, 0.9][clampi(difficulty, 0, 4)]


func half_real_seconds() -> float:
	return MATCH_LENGTHS[clampi(match_length, 0, MATCH_LENGTHS.size() - 1)] * 30.0


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	fullscreen = cfg.get_value("display", "fullscreen", fullscreen)
	vsync = cfg.get_value("display", "vsync", vsync)
	quality = cfg.get_value("display", "quality", quality)
	player_models = cfg.get_value("display", "player_models", player_models)
	camera_mode = cfg.get_value("gameplay", "camera_mode", camera_mode)
	camera_zoom = cfg.get_value("gameplay", "camera_zoom", camera_zoom)
	if cfg.has_section_key("gameplay", "difficulty_level"):
		difficulty = clampi(int(cfg.get_value("gameplay", "difficulty_level", difficulty)), 0, 4)
	elif cfg.has_section_key("gameplay", "difficulty"):
		# Settings from before the five-level scale (Amateur / Professional / World Class).
		difficulty = clampi(int(cfg.get_value("gameplay", "difficulty", 1)) + 1, 0, 4)
	show_help = cfg.get_value("gameplay", "show_help", show_help)
	master_volume = cfg.get_value("audio", "master", master_volume)
	crowd_volume = cfg.get_value("audio", "crowd", crowd_volume)
	best_shooting = cfg.get_value("records", "shooting", best_shooting)
	best_one_v_one = cfg.get_value("records", "one_v_one", best_one_v_one)
	match_length = cfg.get_value("gameplay", "match_length", match_length)
	auto_switch = cfg.get_value("gameplay", "auto_switch", auto_switch)
	stadium = cfg.get_value("match", "stadium", stadium)
	time_of_day = cfg.get_value("match", "time_of_day", time_of_day)
	weather = cfg.get_value("match", "weather", weather)
	show_intro = cfg.get_value("match", "show_intro", show_intro)
	bindings = cfg.get_value("input", "bindings", {})
	if typeof(bindings) != TYPE_DICTIONARY:
		bindings = {}
	rebuild_input_map()


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("display", "fullscreen", fullscreen)
	cfg.set_value("display", "vsync", vsync)
	cfg.set_value("display", "quality", quality)
	cfg.set_value("display", "player_models", player_models)
	cfg.set_value("gameplay", "camera_mode", camera_mode)
	cfg.set_value("gameplay", "camera_zoom", camera_zoom)
	cfg.set_value("gameplay", "difficulty_level", difficulty)
	cfg.set_value("gameplay", "show_help", show_help)
	cfg.set_value("audio", "master", master_volume)
	cfg.set_value("audio", "crowd", crowd_volume)
	cfg.set_value("records", "shooting", best_shooting)
	cfg.set_value("records", "one_v_one", best_one_v_one)
	cfg.set_value("gameplay", "match_length", match_length)
	cfg.set_value("gameplay", "auto_switch", auto_switch)
	cfg.set_value("match", "stadium", stadium)
	cfg.set_value("match", "time_of_day", time_of_day)
	cfg.set_value("match", "weather", weather)
	cfg.set_value("match", "show_intro", show_intro)
	cfg.set_value("input", "bindings", bindings)
	var err := cfg.save(PATH)
	if err != OK:
		push_error("Could not save settings: %s" % error_string(err))


func apply() -> void:
	if DisplayServer.get_name() != "headless":
		if fullscreen:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		elif DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	var vp := get_viewport()
	if vp != null:
		vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_4X][clampi(quality, 0, 3)]
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if quality <= 1 else Viewport.SCREEN_SPACE_AA_DISABLED
		vp.scaling_3d_scale = 0.8 if quality == 0 else 1.0
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(master_volume, 0.0001)))
	changed.emit()


func set_record(key: String, value: int) -> bool:
	var dc := get_node_or_null("/root/DebugCapture")
	if dc != null and dc.bot:
		return false  # automated test runs never touch the player's records
	var improved := false
	if key == "shooting" and value > best_shooting:
		best_shooting = value
		improved = true
	elif key == "one_v_one" and value > best_one_v_one:
		best_one_v_one = value
		improved = true
	if improved:
		save_settings()
	return improved


# ------------------------------------------------------------------ input map
## Rebindable actions: [action, label, default key, alt key, default pad input].
## Pad inputs are encoded: 0..99 = JoyButton index, 100 + axis*2 (+1 for
## positive direction) = an axis half (sticks / triggers), -1 = none.
const ACTIONS := [
	["move_up", "Move up", KEY_W, KEY_UP, 100 + JOY_AXIS_LEFT_Y * 2],
	["move_down", "Move down", KEY_S, KEY_DOWN, 101 + JOY_AXIS_LEFT_Y * 2],
	["move_left", "Move left", KEY_A, KEY_LEFT, 100 + JOY_AXIS_LEFT_X * 2],
	["move_right", "Move right", KEY_D, KEY_RIGHT, 101 + JOY_AXIS_LEFT_X * 2],
	["sprint", "Sprint", KEY_SHIFT, 0, 101 + JOY_AXIS_TRIGGER_RIGHT * 2],
	["walk", "Walk / jockey", KEY_CTRL, 0, JOY_BUTTON_LEFT_STICK],
	["pass", "Short pass", KEY_J, 0, JOY_BUTTON_A],
	["shoot", "Shoot / tackle", KEY_K, 0, JOY_BUTTON_B],
	["through_pass", "Through ball", KEY_L, 0, JOY_BUTTON_Y],
	["lob_pass", "Lob / cross / slide", KEY_I, 0, JOY_BUTTON_X],
	["finesse_shot", "Finesse shot", KEY_U, 0, JOY_BUTTON_RIGHT_SHOULDER],
	["chip_shot", "Chip shot", KEY_O, 0, JOY_BUTTON_RIGHT_STICK],
	["knock_on", "Knock-on", KEY_SPACE, 0, 101 + JOY_AXIS_TRIGGER_LEFT * 2],
	["tackle", "Standing tackle", KEY_E, 0, -1],
	["slide_tackle", "Slide tackle", KEY_C, 0, -1],
	["switch_player", "Switch player", KEY_Q, 0, JOY_BUTTON_LEFT_SHOULDER],
	["camera_toggle", "Camera", KEY_V, 0, JOY_BUTTON_BACK],
	["reset_ball", "Reset ball (training)", KEY_R, 0, JOY_BUTTON_DPAD_UP],
	["toggle_help", "Controls panel", KEY_H, 0, JOY_BUTTON_DPAD_DOWN],
	["pause", "Pause", KEY_ESCAPE, KEY_P, JOY_BUTTON_START],
]


func _key(code: int) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code as Key
	return e


static func pad_event(code: int) -> InputEvent:
	if code < 0:
		return null
	if code < 100:
		var b := InputEventJoypadButton.new()
		b.button_index = code as JoyButton
		return b
	var m := InputEventJoypadMotion.new()
	m.axis = ((code - 100) / 2) as JoyAxis
	m.axis_value = 1.0 if (code - 100) % 2 == 1 else -1.0
	return m


## Encodes a pad event (button or axis half) or returns -1.
static func encode_pad(e: InputEvent) -> int:
	if e is InputEventJoypadButton:
		return (e as InputEventJoypadButton).button_index
	if e is InputEventJoypadMotion:
		var m := e as InputEventJoypadMotion
		if absf(m.axis_value) < 0.5:
			return -1
		return 100 + m.axis * 2 + (1 if m.axis_value > 0.0 else 0)
	return -1


static func pad_name(code: int) -> String:
	if code < 0:
		return "—"
	if code < 100:
		var names := {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
			JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB", JOY_BUTTON_BACK: "Back",
			JOY_BUTTON_START: "Start", JOY_BUTTON_LEFT_STICK: "LS click", JOY_BUTTON_RIGHT_STICK: "RS click",
			JOY_BUTTON_DPAD_UP: "D-pad up", JOY_BUTTON_DPAD_DOWN: "D-pad down", JOY_BUTTON_DPAD_LEFT: "D-pad left",
			JOY_BUTTON_DPAD_RIGHT: "D-pad right", JOY_BUTTON_GUIDE: "Guide"}
		return names.get(code, "Button %d" % code)
	var axis := (code - 100) / 2
	var pos := (code - 100) % 2 == 1
	match axis:
		JOY_AXIS_LEFT_X:
			return "Left stick " + ("right" if pos else "left")
		JOY_AXIS_LEFT_Y:
			return "Left stick " + ("down" if pos else "up")
		JOY_AXIS_RIGHT_X:
			return "Right stick " + ("right" if pos else "left")
		JOY_AXIS_RIGHT_Y:
			return "Right stick " + ("down" if pos else "up")
		JOY_AXIS_TRIGGER_LEFT:
			return "LT"
		JOY_AXIS_TRIGGER_RIGHT:
			return "RT"
	return "Axis %d" % axis


func default_binding(action: String) -> Dictionary:
	for a in ACTIONS:
		if a[0] == action:
			return {"key": a[2], "joy": a[4]}
	return {"key": 0, "joy": -1}


func binding(action: String) -> Dictionary:
	var d := default_binding(action)
	if bindings.has(action):
		var o: Dictionary = bindings[action]
		d["key"] = int(o.get("key", d["key"]))
		d["joy"] = int(o.get("joy", d["joy"]))
	return d


## Sets the primary key or pad input of an action. If another action already
## uses that input, the two swap so no input ends up bound twice.
func set_binding(action: String, field: String, value: int) -> void:
	var mine := binding(action)
	var old: int = mine[field]
	for a in ACTIONS:
		var other: String = a[0]
		if other == action:
			continue
		var ob := binding(other)
		var conflict := int(ob[field]) == value and (value > 0 if field == "key" else value >= 0)
		if conflict:
			ob[field] = old
			bindings[other] = ob
	mine[field] = value
	bindings[action] = mine
	rebuild_input_map()


func reset_bindings() -> void:
	bindings = {}
	rebuild_input_map()


func key_name(code: int) -> String:
	if code <= 0:
		return "—"
	return OS.get_keycode_string(code as Key)


func rebuild_input_map() -> void:
	for a in ACTIONS:
		var action: String = a[0]
		var dz := 0.2 if action.begins_with("move_") else 0.3
		if InputMap.has_action(action):
			InputMap.action_erase_events(action)
		else:
			InputMap.add_action(action, dz)
		var b := binding(action)
		if int(b["key"]) > 0:
			InputMap.action_add_event(action, _key(int(b["key"])))
		var alt: int = a[3]
		if alt > 0 and alt != int(b["key"]):
			InputMap.action_add_event(action, _key(alt))
		var pe := pad_event(int(b["joy"]))
		if pe != null:
			InputMap.action_add_event(action, pe)


func setup_input_map() -> void:
	rebuild_input_map()


## Controls summary generated from the live bindings.
func help_lines(match_mode: bool = false) -> String:
	var rows := []
	for a in ACTIONS:
		var action: String = a[0]
		if action in ["move_down", "move_left", "move_right"]:
			continue
		if action == "reset_ball" and match_mode:
			continue
		var b := binding(action)
		var label: String = a[1]
		var keys := key_name(int(b["key"]))
		if action == "move_up":
			label = "Move"
			keys = "%s%s%s%s" % [key_name(int(binding("move_up")["key"])), key_name(int(binding("move_left")["key"])),
				key_name(int(binding("move_down")["key"])), key_name(int(binding("move_right")["key"]))] + " / Arrows"
			rows.append("%-21s%s · Left stick" % [label.to_upper(), keys])
			continue
		rows.append("%-21s%s · %s" % [label.to_upper(), keys, pad_name(int(b["joy"]))])
	return "\n".join(rows)
