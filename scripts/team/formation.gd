class_name Formation
extends Resource
## A team shape: 11 slots in normalised pitch space.
##   x: 0 = own goal line, 1 = opponent goal line
##   y: -1 .. 1 across the pitch width
## world_position() maps a slot to world space for a team attacking toward
## `attack_side` (+1 = +X goal), shifting the block with the ball.

@export var display_name := "4-3-3"
@export var slots: Array[Vector2] = []
@export var roles: PackedStringArray = []


static func create(id: String) -> Formation:
	var f := Formation.new()
	match id:
		"5v5":
			f.display_name = "2-1-1 (5-a-side)"
			f.slots = [Vector2(0.02, 0.0), Vector2(0.22, -0.45), Vector2(0.22, 0.45), Vector2(0.45, 0.0), Vector2(0.64, 0.0)]
			f.roles = PackedStringArray(["GK", "DL", "DR", "CM", "ST"])
		"4-4-2":
			f.display_name = "4-4-2"
			f.slots = [Vector2(0.02, 0.0),
				Vector2(0.2, -0.72), Vector2(0.17, -0.25), Vector2(0.17, 0.25), Vector2(0.2, 0.72),
				Vector2(0.42, -0.72), Vector2(0.38, -0.22), Vector2(0.38, 0.22), Vector2(0.42, 0.72),
				Vector2(0.6, -0.18), Vector2(0.6, 0.18)]
			f.roles = PackedStringArray(["GK", "LB", "CB", "CB", "RB", "LM", "CM", "CM", "RM", "ST", "ST"])
		_:
			f.display_name = "4-3-3"
			f.slots = [Vector2(0.02, 0.0),
				Vector2(0.2, -0.72), Vector2(0.17, -0.25), Vector2(0.17, 0.25), Vector2(0.2, 0.72),
				Vector2(0.35, 0.0), Vector2(0.42, -0.38), Vector2(0.42, 0.38),
				Vector2(0.6, -0.7), Vector2(0.64, 0.0), Vector2(0.6, 0.7)]
			f.roles = PackedStringArray(["GK", "LB", "CB", "CB", "RB", "DM", "CM", "CM", "LW", "ST", "RW"])
	return f


## World position of a slot. `ball_x` is the ball's world X; `in_possession`
## pushes the block up when the team has the ball.
func world_position(index: int, attack_side: int, ball_pos: Vector3, in_possession: bool) -> Vector3:
	var s: Vector2 = slots[index]
	var ball_progress := (ball_pos.x * attack_side + FieldDims.HALF_LENGTH) / FieldDims.LENGTH  # 0..1 toward attack
	var shift := (ball_progress - 0.5) * 0.45 + (0.06 if in_possession else -0.04)
	var nx := s.x
	if index != 0:
		nx = clampf(s.x + shift, 0.06, 0.92)
	else:
		nx = clampf(s.x + maxf(0.0, shift) * 0.15, 0.01, 0.12)
	var lateral := ball_pos.z * 0.25
	var x := (nx - 0.5) * FieldDims.LENGTH * attack_side
	var z := s.y * FieldDims.HALF_WIDTH * 0.92 * (1.0 if attack_side > 0 else -1.0) + (lateral if index != 0 else 0.0)
	return FieldDims.clamp_to_pitch(Vector3(x, 0.0, z), 1.0)
