class_name PlayerAttributes
extends Resource
## Footballing attributes on a 1..99 scale. Every gameplay system reads from
## here, so player quality has real, testable consequences.

@export_range(1, 99) var pace := 70
@export_range(1, 99) var acceleration := 70
@export_range(1, 99) var stamina := 70
@export_range(1, 99) var strength := 65
@export_range(1, 99) var ball_control := 70
@export_range(1, 99) var dribbling := 70
@export_range(1, 99) var short_passing := 70
@export_range(1, 99) var long_passing := 65
@export_range(1, 99) var finishing := 65
@export_range(1, 99) var shot_power := 70
@export_range(1, 99) var curve := 60
@export_range(1, 99) var tackling := 55
@export_range(1, 99) var positioning := 60
@export_range(1, 99) var reactions := 68
@export_range(1, 99) var heading := 62
# Goalkeeping
@export_range(1, 99) var gk_diving := 40
@export_range(1, 99) var gk_handling := 40
@export_range(1, 99) var gk_reflexes := 40
@export_range(1, 99) var gk_positioning := 40


static func n(v: int) -> float:
	return clampf(v / 99.0, 0.0, 1.0)


func sprint_speed() -> float:
	return 6.8 + n(pace) * 2.7


func jog_speed() -> float:
	return sprint_speed() * 0.62


func accel_rate() -> float:
	return 5.0 + n(acceleration) * 4.0


func reaction_time() -> float:
	return lerpf(0.32, 0.12, n(reactions))


func max_trap_speed() -> float:
	return lerpf(16.0, 32.0, n(ball_control))


func overall() -> int:
	return int(round((pace + dribbling + short_passing + finishing + ball_control + reactions) / 6.0))


static func make_outfield(rng: RandomNumberGenerator, quality: float) -> PlayerAttributes:
	var a := PlayerAttributes.new()
	var q := clampf(quality, 30.0, 95.0)
	for prop in ["pace", "acceleration", "stamina", "strength", "ball_control", "dribbling",
			"short_passing", "long_passing", "finishing", "shot_power", "curve", "tackling",
			"positioning", "reactions", "heading"]:
		a.set(prop, clampi(int(round(rng.randfn(q, 7.0))), 20, 99))
	return a


static func make_keeper(rng: RandomNumberGenerator, quality: float) -> PlayerAttributes:
	var a := make_outfield(rng, quality - 20.0)
	for prop in ["gk_diving", "gk_handling", "gk_reflexes", "gk_positioning"]:
		a.set(prop, clampi(int(round(rng.randfn(quality, 5.0))), 30, 99))
	a.reactions = clampi(int(round(rng.randfn(quality, 5.0))), 30, 99)
	return a
