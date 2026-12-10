class_name CameraRig
extends Camera3D
## Gameplay camera with two modes:
##  * BROADCAST: elevated side-on TV camera that pans with play, framing ball +
##    controlled player, with look-ahead in the direction of the ball's travel.
##  * PRO: behind the controlled player, facing the attacking goal.
## Uses interpolated transforms so motion stays smooth at any frame rate.

enum Mode { BROADCAST, PRO }

var mode: Mode = Mode.BROADCAST
var zoom := 1
var ball: Ball
var focus_player: Node3D
var attack_side := 1
var shake := 0.0

var _focus := Vector3.ZERO
var _initialised := false
const ZOOMS := [[13.0, 33.0, 30.0], [17.0, 43.0, 30.0], [23.0, 55.0, 30.0]]   # height, distance, fov


func _ready() -> void:
	near = 0.1
	far = 800.0
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var gs := get_node_or_null("/root/GameSettings")
	if gs != null:
		mode = gs.camera_mode as Mode
		zoom = gs.camera_zoom
		gs.changed.connect(func() -> void:
			mode = gs.camera_mode as Mode
			zoom = gs.camera_zoom)


func toggle_mode() -> void:
	mode = Mode.PRO if mode == Mode.BROADCAST else Mode.BROADCAST
	var gs := get_node_or_null("/root/GameSettings")
	if gs != null:
		gs.camera_mode = mode
		gs.save_settings()


func add_shake(amount: float) -> void:
	shake = maxf(shake, amount)


func _process(dt: float) -> void:
	if ball == null:
		return
	var bpos := ball.get_global_transform_interpolated().origin
	var ppos := focus_player.get_global_transform_interpolated().origin if focus_player != null else bpos
	var vel := ball.state.velocity
	var target_focus := bpos.lerp(ppos, 0.3) + Vector3(vel.x, 0, vel.z) * 0.25
	target_focus.y = 0.0
	if not _initialised:
		_focus = target_focus
	_focus = _focus.lerp(target_focus, 1.0 - exp(-3.0 * dt))

	var desired_pos: Vector3
	var look: Vector3
	var z: Array = ZOOMS[clampi(zoom, 0, 2)]
	if mode == Mode.BROADCAST:
		var cx := clampf(_focus.x * 0.9, -FieldDims.HALF_LENGTH + 8.0, FieldDims.HALF_LENGTH - 8.0)
		desired_pos = Vector3(cx, z[0], FieldDims.HALF_WIDTH + z[1] - 34.0 + _focus.z * 0.25)
		look = Vector3(_focus.x, 0.0, _focus.z * 0.85)
		fov = lerpf(fov, z[2], 1.0 - exp(-2.0 * dt))
	else:
		var dir := Vector3(attack_side, 0, 0)
		var dist: float = 9.0 + zoom * 3.0
		desired_pos = ppos - dir * dist + Vector3(0, 4.0 + zoom * 1.5, 0)
		desired_pos.z = lerpf(desired_pos.z, ppos.z * 0.85, 0.3)
		look = ppos + dir * 14.0
		fov = lerpf(fov, 58.0, 1.0 - exp(-2.0 * dt))
	if not _initialised:
		global_position = desired_pos
		_initialised = true
	global_position = global_position.lerp(desired_pos, 1.0 - exp(-4.0 * dt))
	var t := global_transform.looking_at(look, Vector3.UP)
	global_transform.basis = global_transform.basis.slerp(t.basis, 1.0 - exp(-6.0 * dt)).orthonormalized()
	if shake > 0.0:
		shake = maxf(0.0, shake - dt * 1.5)
		h_offset = sin(Time.get_ticks_msec() * 0.05) * shake * 0.15
		v_offset = cos(Time.get_ticks_msec() * 0.043) * shake * 0.1
	else:
		h_offset = 0.0
		v_offset = 0.0
