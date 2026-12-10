extends Node
## Command-line automation for testing (user args after `--`):
##   --scene=menu|training      start directly in a scene
##   --drill=free|shooting|1v1  drill for --scene=training
##   --bot                      the user's player is driven by AttackerBot
##   --capture=PATH             save a PNG of the viewport, then quit
##   --capture-frames=N         frame to capture on (default 180)
##   --quit-frames=N            quit after N frames (soak tests)
##   --log-events               print gameplay events to stdout

var args := {}
var bot := false
var log_events := false
var _frames := 0
var _capture_path := ""
var _capture_frame := 180
var _quit_frame := -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		var s: String = a.trim_prefix("--")
		var kv := s.split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "true"
	bot = args.has("bot")
	log_events = args.has("log-events") or bot
	_capture_path = args.get("capture", "")
	_capture_frame = int(args.get("capture-frames", "180"))
	_quit_frame = int(args.get("quit-frames", "-1"))
	if args.get("scene", "") == "training":
		SceneRouter.drill_id = args.get("drill", "free")
		get_tree().change_scene_to_file.call_deferred(SceneRouter.TRAINING)


func log_event(text: String) -> void:
	if log_events:
		print("[EVENT t=%d] %s" % [_frames, text])


func _process(_dt: float) -> void:
	_frames += 1
	if _capture_path != "" and _frames == _capture_frame:
		if DisplayServer.get_name() == "headless":
			print("[DebugCapture] headless: no image to capture")
		else:
			var img := get_viewport().get_texture().get_image()
			var path := _capture_path
			if not path.is_absolute_path() and not path.begins_with("res://") and not path.begins_with("user://"):
				path = ProjectSettings.globalize_path("res://").path_join(path)
			var err := img.save_png(path)
			print("[DebugCapture] saved %s (%s)" % [path, error_string(err)])
		if _quit_frame < 0:
			get_tree().quit()
	if _quit_frame > 0 and _frames >= _quit_frame:
		print("[DebugCapture] quitting after %d frames" % _frames)
		get_tree().quit()
