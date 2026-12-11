extends CanvasLayer
## Scene transitions with a fade, plus parameters for the next scene.

const MENU := "res://scenes/main_menu.tscn"
const TRAINING := "res://scenes/training.tscn"
const MATCH := "res://scenes/match.tscn"
const INSPECT := "res://scenes/player_inspect.tscn"

var drill_id := "free"
## Exhibition match settings: home / away club index, format, formation,
## real seconds per half, which team the user controls (-1 = watch AI vs AI).
var match_config := {"home": 0, "away": 1, "format": "11v11", "formation": "club",
	"away_formation": "club", "half_seconds": 300.0, "human_team": 0}
## Squad Viewer start (team index, squad index), set by the squad screen.
var inspect_club := -1
var inspect_player := -1
var _fade: ColorRect
var _busy := false


func _exit_tree() -> void:
	FootballerAvatar.release_caches()


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_fade = ColorRect.new()
	_fade.color = Color(0.043, 0.063, 0.125, 0.0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)


func goto_menu() -> void:
	_go(MENU)


func goto_training(drill: String) -> void:
	drill_id = drill
	_go(TRAINING)


func goto_inspect(club := -1, player := -1) -> void:
	inspect_club = club
	inspect_player = player
	_go(INSPECT)


func goto_match(config: Dictionary) -> void:
	for k in config:
		match_config[k] = config[k]
	_go(MATCH)


func _go(path: String) -> void:
	if _busy:
		return
	_busy = true
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.25)
	await tw.finished
	get_tree().paused = false
	var err := get_tree().change_scene_to_file(path)
	if err != OK:
		push_error("Scene change to %s failed: %s" % [path, error_string(err)])
	await get_tree().process_frame
	await get_tree().process_frame
	var tw2 := create_tween()
	tw2.tween_property(_fade, "color:a", 0.0, 0.35)
	await tw2.finished
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy = false
