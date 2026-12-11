extends Node
## Command-line automation for testing (user args after `--`):
##   --scene=menu|training|match  start directly in a scene
##   --format=11v11|5v5         match format for --scene=match
##   --half-seconds=S           real seconds per half for --scene=match
##   --drill=free|shooting|1v1  drill for --scene=training
##   --bot                      the user's player is driven by AttackerBot
##   --capture=PATH             save a PNG of the viewport, then quit
##   --capture-frames=N         frame to capture on (default 180)
##   --window=WxH               window size for multi-resolution captures
##   --quit-frames=N            quit after N frames (soak tests)
##   --log-events               print gameplay events to stdout
##   --perf                     FPS / frame timings per 240 frames + every hitch, printed at quit
##   --perf-live                print them as they happen (console printing can itself cause hitches)
##   --stadium=ID --time=day|sunset|night --weather=clear|cloudy|rain|fog
##   --cam=broadcast|pro|pitch|aerial   gameplay camera mode
##   --cam-pos=x,y,z --cam-look=x,y,z [--cam-fov=deg]   pinned inspection camera
##   --no-hud                   hide the match HUD (clean captures)
##   --intro                    force the pre-match intro (skipped in automated runs)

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
	# Multi-resolution inspection: --window=WxH (the project's window-size
	# override takes precedence over Godot's own --resolution flag).
	if args.has("window") and DisplayServer.get_name() != "headless":
		var wh := str(args["window"]).split("x")
		if wh.size() == 2:
			DisplayServer.window_set_size(Vector2i(int(wh[0]), int(wh[1])))
	if args.get("scene", "") == "training":
		SceneRouter.drill_id = args.get("drill", "free")
		get_tree().change_scene_to_file.call_deferred(SceneRouter.TRAINING)
	elif args.get("scene", "") == "inspect":
		get_tree().change_scene_to_file.call_deferred(SceneRouter.INSPECT)
	elif args.get("scene", "") == "match":
		SceneRouter.match_config["format"] = args.get("format", "11v11")
		SceneRouter.match_config["half_seconds"] = float(args.get("half-seconds", "300"))
		get_tree().change_scene_to_file.call_deferred(SceneRouter.MATCH)


## Applies --stadium / --time / --weather to a stadium configuration.
func stadium_overrides(cfg: Dictionary) -> Dictionary:
	var out := cfg.duplicate()
	for k in [["stadium", "stadium"], ["time", "time"], ["weather", "weather"]]:
		if args.has(k[0]):
			out[k[1]] = args[k[0]]
	return out


## Applies --cam / --cam-pos / --cam-look to a CameraRig.
func apply_camera_args(cam: CameraRig) -> void:
	if args.has("cam"):
		var modes := ["broadcast", "pro", "pitch", "aerial"]
		var i := modes.find(str(args["cam"]))
		if i >= 0:
			cam.mode = i as CameraRig.Mode
	if args.has("cam-pos") and args.has("cam-look"):
		cam.pin(_vec(str(args["cam-pos"])), _vec(str(args["cam-look"])), float(args.get("cam-fov", "40")))


static func _vec(s: String) -> Vector3:
	var p := s.split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2])) if p.size() == 3 else Vector3.ZERO


func log_event(text: String) -> void:
	if log_events:
		var line := "[EVENT t=%d] %s" % [_frames, text]
		if args.has("perf") and not args.has("perf-live"):
			_perf_log.append(line)   # keep order with hitch lines, no console I/O mid-run
		else:
			print(line)


var _perf_max := 0.0
var _perf_hitches := 0
## Perf lines are buffered and printed at quit: printing through a piped
## console can itself block a frame and look like a hitch.
var _perf_log: PackedStringArray = []
var _perf_last_us := 0


func _perf_out(line: String) -> void:
	if args.has("perf-live"):
		print(line)
	else:
		_perf_log.append(line)


func _flush_perf() -> void:
	for line in _perf_log:
		print(line)
	_perf_log.clear()


func _process(dt: float) -> void:
	_frames += 1
	if args.has("perf") and _frames == 1:
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	# Wall-clock frame time (dt is fixed under --fixed-fps, which hides hitches).
	var now_us := Time.get_ticks_usec()
	var wall := float(now_us - _perf_last_us) / 1000000.0 if _perf_last_us > 0 else dt
	_perf_last_us = now_us
	if args.has("perf") and _frames > 30:
		dt = wall
		_perf_max = maxf(_perf_max, dt)
		if dt > 1.0 / 30.0:
			_perf_hitches += 1
			var vp := get_viewport().get_viewport_rid()
			_perf_out("[hitch] frame=%d dt_ms=%.1f process_ms=%.1f physics_ms=%.1f render_cpu_ms=%.1f render_gpu_ms=%.1f setup_ms=%.1f objects=%d" % [_frames, dt * 1000.0,
				Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
				RenderingServer.viewport_get_measured_render_time_cpu(vp), RenderingServer.viewport_get_measured_render_time_gpu(vp),
				RenderingServer.get_frame_setup_time_cpu(), Performance.get_monitor(Performance.OBJECT_COUNT)])
		if _frames % 240 == 0:
			_perf_out("[perf] frame=%d fps=%d worst_frame_ms=%.1f hitches(>33ms)=%d draw_calls=%d" % [_frames, Engine.get_frames_per_second(), _perf_max * 1000.0, _perf_hitches, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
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
		_flush_perf()
		print("[DebugCapture] quitting after %d frames" % _frames)
		get_tree().quit()
