extends Node
## Persistent user settings (user://settings.cfg), input map and records.
## apply() pushes display / audio settings to the engine; scenes listen to
## `changed` for graphics quality and camera preferences.

signal changed

const PATH := "user://settings.cfg"
const QUALITY_NAMES := ["Low", "Medium", "High", "Ultra"]
const DIFFICULTY_NAMES := ["Amateur", "Professional", "World Class"]
const CAMERA_NAMES := ["Broadcast", "Pro (behind player)"]
const ZOOM_NAMES := ["Near", "Normal", "Far"]

var fullscreen := false
var vsync := true
var quality := 2
var camera_mode := 0
var camera_zoom := 1
var master_volume := 0.8
var crowd_volume := 0.6
var difficulty := 1
var show_help := true
var best_shooting := 0
var best_one_v_one := 0


func _ready() -> void:
	setup_input_map()
	load_settings()
	apply()


func keeper_skill_scale() -> float:
	return [0.72, 1.0, 1.22][clampi(difficulty, 0, 2)]


func defender_aggression() -> float:
	return [0.35, 0.6, 0.9][clampi(difficulty, 0, 2)]


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	fullscreen = cfg.get_value("display", "fullscreen", fullscreen)
	vsync = cfg.get_value("display", "vsync", vsync)
	quality = cfg.get_value("display", "quality", quality)
	camera_mode = cfg.get_value("gameplay", "camera_mode", camera_mode)
	camera_zoom = cfg.get_value("gameplay", "camera_zoom", camera_zoom)
	difficulty = cfg.get_value("gameplay", "difficulty", difficulty)
	show_help = cfg.get_value("gameplay", "show_help", show_help)
	master_volume = cfg.get_value("audio", "master", master_volume)
	crowd_volume = cfg.get_value("audio", "crowd", crowd_volume)
	best_shooting = cfg.get_value("records", "shooting", best_shooting)
	best_one_v_one = cfg.get_value("records", "one_v_one", best_one_v_one)


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("display", "fullscreen", fullscreen)
	cfg.set_value("display", "vsync", vsync)
	cfg.set_value("display", "quality", quality)
	cfg.set_value("gameplay", "camera_mode", camera_mode)
	cfg.set_value("gameplay", "camera_zoom", camera_zoom)
	cfg.set_value("gameplay", "difficulty", difficulty)
	cfg.set_value("gameplay", "show_help", show_help)
	cfg.set_value("audio", "master", master_volume)
	cfg.set_value("audio", "crowd", crowd_volume)
	cfg.set_value("records", "shooting", best_shooting)
	cfg.set_value("records", "one_v_one", best_one_v_one)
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
func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	return e


func _joy_button(b: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	return e


func _joy_axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = value
	return e


func _add(action: String, events: Array, deadzone: float = 0.3) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, deadzone)
	for e in events:
		InputMap.action_add_event(action, e)


func setup_input_map() -> void:
	_add("move_up", [_key(KEY_W), _key(KEY_UP), _joy_axis(JOY_AXIS_LEFT_Y, -1.0)], 0.2)
	_add("move_down", [_key(KEY_S), _key(KEY_DOWN), _joy_axis(JOY_AXIS_LEFT_Y, 1.0)], 0.2)
	_add("move_left", [_key(KEY_A), _key(KEY_LEFT), _joy_axis(JOY_AXIS_LEFT_X, -1.0)], 0.2)
	_add("move_right", [_key(KEY_D), _key(KEY_RIGHT), _joy_axis(JOY_AXIS_LEFT_X, 1.0)], 0.2)
	_add("sprint", [_key(KEY_SHIFT), _joy_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)])
	_add("pass", [_key(KEY_J), _joy_button(JOY_BUTTON_A)])
	_add("shoot", [_key(KEY_K), _joy_button(JOY_BUTTON_B)])
	_add("through_pass", [_key(KEY_L), _joy_button(JOY_BUTTON_Y)])
	_add("lob_pass", [_key(KEY_I), _joy_button(JOY_BUTTON_X)])
	_add("finesse_shot", [_key(KEY_U), _joy_button(JOY_BUTTON_RIGHT_SHOULDER)])
	_add("knock_on", [_key(KEY_SPACE), _joy_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)])
	_add("tackle", [_key(KEY_E)])
	_add("switch_player", [_key(KEY_Q), _joy_button(JOY_BUTTON_LEFT_SHOULDER)])
	_add("camera_toggle", [_key(KEY_V), _joy_button(JOY_BUTTON_BACK)])
	_add("reset_ball", [_key(KEY_R), _joy_button(JOY_BUTTON_DPAD_UP)])
	_add("toggle_help", [_key(KEY_H), _joy_button(JOY_BUTTON_DPAD_DOWN)])
	_add("pause", [_key(KEY_ESCAPE), _key(KEY_P), _joy_button(JOY_BUTTON_START)])
