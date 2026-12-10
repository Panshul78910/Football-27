class_name Minimap
extends Control
## Radar: pitch outline, players as team-coloured dots, ball in white.

var ctx: SimContext
var team_colors := [UITheme.ACCENT, UITheme.DANGER]
var human: FootballPlayer


func _process(_dt: float) -> void:
	queue_redraw()


func _to_map(p: Vector3) -> Vector2:
	var s := size
	return Vector2((p.x / FieldDims.LENGTH + 0.5) * s.x, (p.z / FieldDims.WIDTH + 0.5) * s.y)


func _draw() -> void:
	var s := size
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.03, 0.08, 0.06, 0.88))
	var line := Color(1, 1, 1, 0.45)
	draw_rect(Rect2(Vector2.ZERO, s), line, false, 1.5)
	draw_line(Vector2(s.x * 0.5, 0), Vector2(s.x * 0.5, s.y), line, 1.0)
	draw_arc(s * 0.5, FieldDims.CENTRE_CIRCLE_RADIUS / FieldDims.LENGTH * s.x, 0, TAU, 32, line, 1.0)
	for side in [-1, 1]:
		var pa_w := FieldDims.PENALTY_AREA_WIDTH / FieldDims.WIDTH * s.y
		var pa_d := FieldDims.PENALTY_AREA_DEPTH / FieldDims.LENGTH * s.x
		var x0 := 0.0 if side < 0 else s.x - pa_d
		draw_rect(Rect2(Vector2(x0, (s.y - pa_w) * 0.5), Vector2(pa_d, pa_w)), line, false, 1.0)
	if ctx == null:
		return
	for p in ctx.players:
		var c: Color = team_colors[p.team_id % 2]
		if p.role == FootballPlayer.Role.GOALKEEPER:
			c = c.lerp(Color.WHITE, 0.4)
		var mp := _to_map(p.position)
		if p == human:
			draw_circle(mp, 7.0, Color(1, 1, 1, 0.9))
		draw_circle(mp, 5.0, c)
	draw_circle(_to_map(ctx.ball.state.position), 3.5, Color.WHITE)
