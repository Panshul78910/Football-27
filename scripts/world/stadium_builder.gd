class_name StadiumBuilder
extends Node3D
## Builds the whole stadium procedurally: lighting + sky, pitch, goals with
## nets, LED boards, four stands with a painted animated crowd, roofs,
## floodlight towers and corner flags. Reacts to GameSettings quality.

var environment: Environment
var sun: DirectionalLight3D
var _crowd_mats: Array[ShaderMaterial] = []
var _excitement := 0.0
var _excitement_target := 0.0


func _ready() -> void:
	_build_environment()
	_build_ground()
	for side in [-1, 1]:
		_build_goal(side)
	_build_boards()
	_build_stands()
	_build_floodlights()
	_build_corner_flags()
	var gs := get_node_or_null("/root/GameSettings")
	if gs != null:
		gs.changed.connect(_apply_quality)
	_apply_quality()


func _process(dt: float) -> void:
	_excitement = move_toward(_excitement, _excitement_target, dt * (2.5 if _excitement_target > _excitement else 0.4))
	for m in _crowd_mats:
		m.set_shader_parameter("excitement", _excitement)
	if _excitement_target > 0.0 and _excitement >= _excitement_target - 0.01:
		_excitement_target = 0.0


## Crowd celebration (0..1); decays back automatically.
func excite(amount: float) -> void:
	_excitement_target = clampf(amount, 0.0, 1.0)


func _apply_quality() -> void:
	var gs := get_node_or_null("/root/GameSettings")
	var q: int = 2 if gs == null else int(gs.quality)
	sun.shadow_enabled = q >= 1
	sun.directional_shadow_max_distance = [60.0, 90.0, 130.0, 170.0][q]
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if q == 0 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	environment.ssao_enabled = q >= 2
	environment.ssil_enabled = q >= 3
	environment.glow_enabled = q >= 1
	environment.sdfgi_enabled = false
	environment.volumetric_fog_enabled = false


# --------------------------------------------------------------- lighting
func _build_environment() -> void:
	var we := WorldEnvironment.new()
	environment = Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.16, 0.32, 0.62)
	sm.sky_horizon_color = Color(0.72, 0.72, 0.78)
	sm.ground_bottom_color = Color(0.1, 0.11, 0.13)
	sm.ground_horizon_color = Color(0.55, 0.55, 0.6)
	sm.sun_angle_max = 20.0
	sm.sky_cover_modulate = Color(1, 1, 1)
	sky.sky_material = sm
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.9
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 1.05
	environment.tonemap_white = 6.0
	environment.glow_enabled = true
	environment.glow_intensity = 0.35
	environment.glow_bloom = 0.04
	environment.glow_hdr_threshold = 1.2
	environment.ssao_enabled = true
	environment.ssao_radius = 1.2
	environment.ssao_intensity = 1.6
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.62, 0.68, 0.78)
	environment.fog_density = 0.0016
	environment.fog_sky_affect = 0.1
	environment.adjustment_enabled = true
	environment.adjustment_saturation = 1.08
	environment.adjustment_contrast = 1.04
	we.environment = environment
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 1.35
	# High sun from behind the far (main) stand: stand shadows fall outward,
	# player shadows fall toward the broadcast camera.
	sun.rotation = Vector3(deg_to_rad(-62.0), deg_to_rad(200.0), 0.0)
	sun.shadow_enabled = true
	sun.shadow_blur = 1.2
	sun.directional_shadow_max_distance = 130.0
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.2
	add_child(sun)


# --------------------------------------------------------------- geometry helpers
func _mesh(mesh: Mesh, mat: Material, xf: Transform3D, shadows := true, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = xf
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent != null else self).add_child(mi)
	return mi


static func _std(c: Color, rough := 0.8, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


static func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


static func _cyl(r: float, h: float, segs := 16) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = segs
	return c


# --------------------------------------------------------------- pitch
func _build_ground() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(FieldDims.LENGTH + 24.0, FieldDims.WIDTH + 24.0)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/pitch.gdshader")
	var g := _mesh(pm, mat, Transform3D.IDENTITY, false)
	g.name = "Pitch"
	# Concourse / surround
	var surround := PlaneMesh.new()
	surround.size = Vector2(320, 260)
	_mesh(surround, _std(Color(0.16, 0.17, 0.19), 0.95), Transform3D(Basis.IDENTITY, Vector3(0, -0.02, 0)), false)


func _build_goal(side: int) -> void:
	var root := Node3D.new()
	root.name = "Goal%s" % ("R" if side > 0 else "L")
	add_child(root)
	var white := _std(Color(0.96, 0.96, 0.97), 0.35, 0.1)
	var r := FieldDims.POST_RADIUS
	var gh := FieldDims.GOAL_HEIGHT
	var gw := FieldDims.GOAL_WIDTH
	var gd := FieldDims.GOAL_DEPTH
	var top := gh + r
	for post in [-1, 1]:
		var base := FieldDims.post_base(side, post)
		_mesh(_cyl(r, top + r), white, Transform3D(Basis.IDENTITY, base + Vector3(0, (top + r) * 0.5, 0)), true, root)
		# Rear stanchions
		var back := Vector3(side * (FieldDims.HALF_LENGTH + gd), 0, base.z)
		var grey := _std(Color(0.75, 0.76, 0.78), 0.4, 0.5)
		_mesh(_cyl(0.025, gh), grey, Transform3D(Basis.IDENTITY, back + Vector3(0, gh * 0.5, 0)), true, root)
		var a := base + Vector3(0, top, 0)
		var b := back + Vector3(0, gh, 0)
		var mid := (a + b) * 0.5
		var dir := (b - a)
		var bas := Basis(Quaternion(Vector3.UP, dir.normalized()))
		_mesh(_cyl(0.025, dir.length()), grey, Transform3D(bas, mid), true, root)
		var g1 := Vector3(back.x, 0.02, base.z)
		_mesh(_cyl(0.02, absf(back.x - base.x)), grey, Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), (g1 + Vector3(base.x, 0.02, base.z)) * 0.5), true, root)
	# Crossbar
	var cb_len := gw + 4.0 * r
	_mesh(_cyl(r, cb_len), white, Transform3D(Basis(Vector3(1, 0, 0), PI * 0.5), Vector3(side * (FieldDims.HALF_LENGTH - r), top, 0)), true, root)
	# Nets
	var half_gw := gw * 0.5 + r
	_net(root, Vector2(half_gw * 2.0, gh), Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(side * (FieldDims.HALF_LENGTH + gd), gh * 0.5, 0)))
	for post in [-1, 1]:
		_net(root, Vector2(gd, gh), Transform3D(Basis.IDENTITY, Vector3(side * (FieldDims.HALF_LENGTH + gd * 0.5), gh * 0.5, post * half_gw)))
	_net(root, Vector2(gd, half_gw * 2.0), Transform3D(Basis(Vector3(1, 0, 0), -PI * 0.5), Vector3(side * (FieldDims.HALF_LENGTH + gd * 0.5), gh, 0)))


func _net(parent: Node3D, size: Vector2, xf: Transform3D) -> void:
	var q := QuadMesh.new()
	q.size = size
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/net.gdshader")
	m.set_shader_parameter("size", size)
	_mesh(q, m, xf, true, parent)


func _build_boards() -> void:
	var bx := FieldDims.HALF_LENGTH + FieldDims.BOARD_OFFSET
	var bz := FieldDims.HALF_WIDTH + FieldDims.BOARD_OFFSET
	var h := 0.9
	var specs := [
		[Vector3(0, h * 0.5, -bz), 0.0, bx * 2.0],
		[Vector3(0, h * 0.5, bz), PI, bx * 2.0],
		[Vector3(-bx, h * 0.5, 0), PI * 0.5, bz * 2.0],
		[Vector3(bx, h * 0.5, 0), -PI * 0.5, bz * 2.0],
	]
	for s in specs:
		var pos: Vector3 = s[0]
		var yaw: float = s[1]
		var length: float = s[2]
		var basis := Basis(Vector3.UP, yaw)
		_mesh(_box(Vector3(length, h, 0.12)), _std(Color(0.05, 0.05, 0.07), 0.6), Transform3D(basis, pos))
		var q := QuadMesh.new()
		q.size = Vector2(length, h * 0.92)
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/led_board.gdshader")
		m.set_shader_parameter("length_m", length)
		# Quad faces +Z locally; offset toward the pitch.
		_mesh(q, m, Transform3D(basis, pos + basis * Vector3(0, 0, 0.065)), false)


func _build_stands() -> void:
	var gap := FieldDims.BOARD_OFFSET + 4.0
	var rise := 20.0
	var run := 30.0
	var palette := [Color(0.85, 0.12, 0.18), Color(0.14, 0.45, 0.95)]
	var sides := [
		[Vector3(0, 0, 1), FieldDims.HALF_WIDTH + gap, FieldDims.LENGTH + 2.0 * gap],
		[Vector3(0, 0, -1), FieldDims.HALF_WIDTH + gap, FieldDims.LENGTH + 2.0 * gap],
		[Vector3(1, 0, 0), FieldDims.HALF_LENGTH + gap, FieldDims.WIDTH + 2.0 * gap],
		[Vector3(-1, 0, 0), FieldDims.HALF_LENGTH + gap, FieldDims.WIDTH + 2.0 * gap],
	]
	var concrete := _std(Color(0.42, 0.43, 0.46), 0.9)
	var dark := _std(Color(0.08, 0.09, 0.12), 0.7)
	var roof_mat := _std(Color(0.86, 0.88, 0.92), 0.5, 0.3)
	var idx := 0
	for s in sides:
		var out: Vector3 = s[0]
		var dist: float = s[1]
		var length: float = s[2]
		var h0 := 1.4
		var slope := Vector3(out.x * run, rise, out.z * run)
		var slope_len := slope.length()
		var y_axis := slope.normalized()
		var n := (-out * rise + Vector3.UP * run).normalized()
		var x_axis := y_axis.cross(n)
		var start := out * dist + Vector3(0, h0, 0)
		var centre := start + y_axis * slope_len * 0.5
		var q := QuadMesh.new()
		q.size = Vector2(length, slope_len)
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/crowd.gdshader")
		m.set_shader_parameter("seats", Vector2(length / 0.55, slope_len / 0.85))
		m.set_shader_parameter("home_color", palette[0])
		m.set_shader_parameter("away_color", palette[1] if idx == 2 else Color(0.95, 0.95, 0.97))
		m.set_shader_parameter("seat_color", Color(0.06, 0.1, 0.24) if idx % 2 == 0 else Color(0.1, 0.1, 0.12))
		_crowd_mats.append(m)
		_mesh(q, m, Transform3D(Basis(x_axis, y_axis, n), centre), false)
		var along := x_axis.abs()
		# Front wall below the first row
		_mesh(_box(along * length + Vector3(0, h0, 0) + out.abs() * 0.4), concrete, Transform3D(Basis.IDENTITY, out * (dist - 0.2) + Vector3(0, h0 * 0.5, 0)))
		# Back wall
		var back := out * (dist + run + 1.0)
		_mesh(_box(along * length + Vector3(0, rise + h0 + 8.0, 0) + out.abs() * 1.0), dark, Transform3D(Basis.IDENTITY, back + Vector3(0, (rise + h0 + 8.0) * 0.5, 0)))
		# Under-stand fill (so you can't see through the slope)
		var under_basis := Basis(x_axis, y_axis, n)
		_mesh(_box(Vector3(length, slope_len, 0.3)), dark, Transform3D(under_basis, centre - n * 0.2), true)
		# Roof
		var roof_y := h0 + rise + 8.0
		var roof_depth := run + 10.0
		var roof_pos := out * (dist + run + 1.0 - roof_depth * 0.5) + Vector3(0, roof_y, 0)
		_mesh(_box(along * (length + 6.0) + Vector3(0, 0.5, 0) + out.abs() * roof_depth), roof_mat, Transform3D(Basis.IDENTITY, roof_pos))
		# Roof-edge light strip (emissive)
		var strip := _std(Color(1, 1, 1), 0.3)
		strip.emission_enabled = true
		strip.emission = Color(1.0, 0.97, 0.9)
		strip.emission_energy_multiplier = 2.2
		_mesh(_box(along * (length - 4.0) + Vector3(0, 0.25, 0) + out.abs() * 0.4), strip, Transform3D(Basis.IDENTITY, out * (dist + run + 1.0 - roof_depth) + Vector3(0, roof_y - 0.4, 0)), false)
		# Fascia with the arena name on the main stand
		if idx == 1:
			var label := Label3D.new()
			label.text = "FOOTBALL 27  ARENA"
			label.font_size = 256
			label.pixel_size = 0.02
			label.outline_size = 24
			label.modulate = Color(0.78, 1.0, 0.24)
			label.outline_modulate = Color(0.03, 0.05, 0.12)
			label.position = out * (dist + run + 1.0 - roof_depth - 0.3) + Vector3(0, roof_y - 1.6, 0)
			label.rotation.y = 0.0  # faces +Z (toward the pitch from the -Z stand)
			add_child(label)
		idx += 1
	# Corner fillers
	for cx in [-1, 1]:
		for cz in [-1, 1]:
			var c := Vector3(cx * (FieldDims.HALF_LENGTH + gap + 14.0), 12.0, cz * (FieldDims.HALF_WIDTH + gap + 14.0))
			_mesh(_box(Vector3(28, 24, 28)), dark, Transform3D(Basis.IDENTITY, c))


func _build_floodlights() -> void:
	var steel := _std(Color(0.55, 0.57, 0.6), 0.4, 0.7)
	var lamp := _std(Color(1, 1, 1), 0.2)
	lamp.emission_enabled = true
	lamp.emission = Color(1.0, 0.98, 0.92)
	lamp.emission_energy_multiplier = 4.0
	for cx in [-1, 1]:
		for cz in [-1, 1]:
			var base := Vector3(cx * (FieldDims.HALF_LENGTH + 30.0), 0, cz * (FieldDims.HALF_WIDTH + 30.0))
			var h := 52.0
			_mesh(_cyl(0.8, h, 12), steel, Transform3D(Basis.IDENTITY, base + Vector3(0, h * 0.5, 0)))
			var head := Node3D.new()
			head.position = base + Vector3(0, h + 2.0, 0)
			add_child(head)
			head.look_at(Vector3(0, 0, 0), Vector3.UP)
			_mesh(_box(Vector3(9, 5, 0.6)), steel, Transform3D.IDENTITY, true, head)
			_mesh(_box(Vector3(8.4, 4.4, 0.1)), lamp, Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.36)), false, head)


func _build_corner_flags() -> void:
	var pole := _std(Color(0.95, 0.95, 0.95), 0.5)
	var flag := _std(Color(0.78, 1.0, 0.24), 0.7)
	flag.cull_mode = BaseMaterial3D.CULL_DISABLED
	for cx in [-1, 1]:
		for cz in [-1, 1]:
			var p := Vector3(cx * FieldDims.HALF_LENGTH, 0, cz * FieldDims.HALF_WIDTH)
			_mesh(_cyl(0.02, 1.5, 8), pole, Transform3D(Basis.IDENTITY, p + Vector3(0, 0.75, 0)))
			var q := QuadMesh.new()
			q.size = Vector2(0.45, 0.32)
			_mesh(q, flag, Transform3D(Basis.IDENTITY, p + Vector3(0.23 * -cx, 1.33, 0)))
