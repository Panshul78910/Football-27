extends Node
## Procedurally synthesised sound effects (no external audio assets):
## kicks, bounces, post, net, whistle, crowd bed and cheers, UI blips.
## All streams are generated once at startup as 16-bit mono PCM.

const RATE := 22050
const POOL_SIZE := 10

var streams: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _pool_i := 0
var _crowd: AudioStreamPlayer
var _crowd_target_db := -80.0
var _crowd_active := false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.seed = 2027
	var t0 := Time.get_ticks_msec()
	streams["kick"] = _make_kick(0.13, 150.0, 55.0, 0.9)
	streams["kick_hard"] = _make_kick(0.2, 170.0, 50.0, 1.0)
	streams["bounce"] = _make_kick(0.08, 110.0, 70.0, 0.45)
	streams["post"] = _make_post()
	streams["net"] = _make_net()
	streams["whistle"] = _make_whistle(0.45)
	streams["whistle_long"] = _make_whistle(1.1)
	streams["cheer"] = _make_cheer(3.2)
	streams["groan"] = _make_groan(1.8)
	streams["crowd"] = _make_crowd_loop(6.0)
	streams["ui_click"] = _make_blip(1250.0, 0.05, 0.35)
	streams["ui_hover"] = _make_blip(880.0, 0.025, 0.15)
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_crowd = AudioStreamPlayer.new()
	_crowd.stream = streams["crowd"]
	_crowd.volume_db = -80.0
	add_child(_crowd)
	print("[AudioBank] synthesised %d sounds in %d ms" % [streams.size(), Time.get_ticks_msec() - t0])


func play(sound: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if not streams.has(sound):
		push_warning("Unknown sound '%s'" % sound)
		return
	var p := _pool[_pool_i]
	_pool_i = (_pool_i + 1) % POOL_SIZE
	p.stream = streams[sound]
	var gs := get_node_or_null("/root/GameSettings")
	var lin := 1.0
	if gs != null:
		lin = float(gs.menu_volume) if sound.begins_with("ui_") else float(gs.effects_volume)
	if lin <= 0.001:
		return
	p.volume_db = volume_db + linear_to_db(lin)
	p.pitch_scale = pitch
	p.play()


func set_crowd(active: bool) -> void:
	_crowd_active = active
	var settings := get_node_or_null("/root/GameSettings")
	var vol := 0.6 if settings == null else float(settings.crowd_volume)
	_crowd_target_db = linear_to_db(maxf(vol, 0.0001)) - 8.0 if active else -80.0
	if active and not _crowd.playing:
		_crowd.play()


## Re-reads the crowd volume setting.
func refresh_crowd_volume() -> void:
	set_crowd(_crowd_active)


func _process(dt: float) -> void:
	if _crowd == null:
		return
	_crowd.volume_db = move_toward(_crowd.volume_db, _crowd_target_db, dt * 30.0)
	if _crowd.volume_db <= -79.0 and _crowd.playing and _crowd_target_db <= -80.0:
		_crowd.stop()


# ------------------------------------------------------------ synthesis
func _to_stream(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = data
	if loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = samples.size()
	return s


func _make_kick(dur: float, f0: float, f1: float, amp: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var f := lerpf(f0, f1, minf(t / dur, 1.0))
		ph += TAU * f / RATE
		var env := exp(-t * 32.0)
		var click := _rng.randf_range(-1.0, 1.0) * exp(-t * 400.0) * 0.6
		out[i] = (sin(ph) * env + click) * amp
	return _to_stream(out)


func _make_post() -> AudioStreamWAV:
	var dur := 0.9
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var partials := [[520.0, 1.0], [1337.0, 0.6], [2290.0, 0.35], [3410.0, 0.2]]
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		for pr in partials:
			v += sin(TAU * pr[0] * t) * pr[1] * exp(-t * (6.0 + pr[0] / 800.0))
		v += _rng.randf_range(-1.0, 1.0) * exp(-t * 300.0) * 0.5
		out[i] = v * 0.35
	return _to_stream(out)


func _make_net() -> AudioStreamWAV:
	var dur := 0.45
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var env := minf(t / 0.01, 1.0) * exp(-t * 9.0)
		lp += (_rng.randf_range(-1.0, 1.0) - lp) * 0.25
		out[i] = lp * env * 1.6
	return _to_stream(out)


func _make_whistle(dur: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var f := 2850.0 + sin(TAU * 38.0 * t) * 110.0
		ph += TAU * f / RATE
		var env := minf(t / 0.02, 1.0) * minf((dur - t) / 0.05, 1.0)
		var breath := _rng.randf_range(-1.0, 1.0) * 0.12
		out[i] = (sin(ph) * 0.5 + sin(ph * 2.0) * 0.12 + breath) * env * 0.6
	return _to_stream(out)


func _crowd_noise(n: int, brightness: float, out: PackedFloat32Array, gain_fn: Callable) -> void:
	var lp1 := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var w := _rng.randf_range(-1.0, 1.0)
		lp1 += (w - lp1) * brightness
		lp2 += (lp1 - lp2) * brightness
		# "Voices": slow random amplitude modulations at several rates.
		var mod := 0.75 + 0.15 * sin(TAU * 0.7 * t + 1.3) + 0.1 * sin(TAU * 2.3 * t)
		out[i] += (lp1 - lp2 * 0.5) * mod * float(gain_fn.call(t))


func _make_cheer(dur: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	_crowd_noise(n, 0.18, out, func(t: float) -> float:
		return minf(t / 0.25, 1.0) * clampf((dur - t) / 1.6, 0.0, 1.0) * 2.4)
	# Add a rising "roar" formant.
	for i in n:
		var t := float(i) / RATE
		out[i] += sin(TAU * (180.0 + 40.0 * minf(t, 1.0)) * t) * 0.05 * minf(t / 0.3, 1.0) * clampf((dur - t) / 1.6, 0.0, 1.0)
	return _to_stream(out)


func _make_groan(dur: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	_crowd_noise(n, 0.07, out, func(t: float) -> float:
		return minf(t / 0.15, 1.0) * clampf((dur - t) / 1.2, 0.0, 1.0) * 3.0)
	return _to_stream(out)


func _make_crowd_loop(dur: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	_crowd_noise(n, 0.11, out, func(_t: float) -> float: return 1.0)
	# Crossfade the tail into the head so the loop is seamless.
	var xf := int(0.5 * RATE)
	for i in xf:
		var a := float(i) / xf
		out[i] = out[i] * a + out[n - xf + i] * (1.0 - a)
	out = out.slice(0, n - xf)
	return _to_stream(out, true)


func _make_blip(freq: float, dur: float, amp: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		out[i] = sin(TAU * freq * t) * exp(-t * 60.0) * amp
	return _to_stream(out)
