extends Node
## Command-line automation for testing (user args after `--`):
##   --scene=menu|training|match  start directly in a scene
##   --format=11v11|5v5         match format for --scene=match
##   --half-seconds=S           real seconds per half for --scene=match
##   --drill=free|shooting|1v1  drill for --scene=training
##   --bot                      the user's player is driven by AttackerBot
##   --capture=PATH             save a PNG of the viewport, then quit
##   --capture-frames=N         frame to capture on (default 180)
##   --quit-frames=N            quit after N frames (soak tests)
##   --log-events               print gameplay events to stdout
##   --perf                     print FPS / frame timings every 120 frames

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
	elif args.get("scene", "") == "inspect":
		get_tree().change_scene_to_file.call_deferred(SceneRouter.INSPECT)
	elif args.get("scene", "") == "match":
		SceneRouter.match_config["format"] = args.get("format", "11v11")
		SceneRouter.match_config["half_seconds"] = float(args.get("half-seconds", "300"))
		get_tree().change_scene_to_file.call_deferred(SceneRouter.MATCH)


func log_event(text: String) -> void:
	if log_events:
		print("[EVENT t=%d] %s" % [_frames, text])


var _perf_max := 0.0
var _perf_hitches := 0


func _process(dt: float) -> void:
	_frames += 1
	if args.has("perf") and _frames > 30:
		_perf_max = maxf(_perf_max, dt)
		if dt > 1.0 / 30.0:
			_perf_hitches += 1
		if _frames % 240 == 0:
			print("[perf] frame=%d fps=%d worst_frame_ms=%.1f hitches(>33ms)=%d draw_calls=%d" % [_frames, Engine.get_frames_per_second(), _perf_max * 1000.0, _perf_hitches, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
			_perf_max = 0.0
			_perf_hitches = 0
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
