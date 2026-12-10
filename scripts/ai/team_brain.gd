class_name TeamBrain
extends RefCounted
## Team-level decisions shared by a side's OutfieldAI controllers, re-evaluated
## at 10 Hz: who chases a loose ball (earliest interception, including headers),
## who presses the carrier and who covers, the team shape from the formation
## (block shifts with the ball, defensive line, forwards hold the offside line),
## and goal-side marking of dangerous opponents.

const THINK_INTERVAL := 0.1
const HEAD_REACH := 2.35

var ctx: SimContext
var team_id := 0
var formation: Formation
## Earliest own player to a loose ball, and how long it takes him.
var chaser: FootballPlayer = null
var chaser_time := INF
var opponent_best_time := INF
var presser: FootballPlayer = null
var cover: FootballPlayer = null
var marks := {}   # own player -> opponent to mark

var _think := 0.0


func _init(context: SimContext, team: int, f: Formation) -> void:
	ctx = context
	team_id = team
	formation = f


func side() -> int:
	return ctx.attack_side(team_id)


func own_goal() -> Vector3:
	return FieldDims.goal_centre(-side())


func in_possession() -> bool:
	var holder := ctx.possession.holder
	if holder != null:
		return holder.team_id == team_id
	var lt := ctx.possession.last_touch
	return lt != null and lt.team_id == team_id and ctx.ball.state.velocity.length() > 3.0


func ball_aerial() -> bool:
	return ctx.ball.held_by == null and ctx.ball.state.position.y > 1.2


func update(dt: float) -> void:
	_think -= dt
	if _think > 0.0:
		return
	_think = THINK_INTERVAL
	_pick_chaser()
	_pick_pressers()
	_assign_marks()


func _outfield() -> Array[FootballPlayer]:
	var out: Array[FootballPlayer] = []
	for p in ctx.players:
		if p.team_id == team_id and p.role == FootballPlayer.Role.OUTFIELD:
			out.append(p)
	return out


## Players run to where they can control the ball (feet / chest); headers are
## a reaction when an aerial ball is contested (see OutfieldAI._chase).
func intercept_height() -> float:
	return 1.0


func _pick_chaser() -> void:
	chaser = null
	chaser_time = INF
	opponent_best_time = INF
	if ctx.ball.held_by != null or ctx.possession.holder != null:
		return
	var h := intercept_height()
	var receiver := ctx.pass_receiver as FootballPlayer
	for p in ctx.players:
		if p.role == FootballPlayer.Role.GOALKEEPER:
			continue
		var t: float = ctx.intercept_for(p, h)[1]
		if p.team_id == team_id:
			# A pass meant for this player is his to collect.
			if p == receiver and ctx.ball.last_kicker != null and (ctx.ball.last_kicker as FootballPlayer).team_id == team_id:
				t -= 0.35
			if t < chaser_time:
				chaser_time = t
				chaser = p
		else:
			opponent_best_time = minf(opponent_best_time, t)


func _pick_pressers() -> void:
	var holder := ctx.possession.holder
	var carrier: FootballPlayer = holder
	if carrier == null or carrier.team_id == team_id or ctx.ball.held_by != null:
		presser = null
		cover = null
		return
	var goal := own_goal()
	var best: FootballPlayer = null
	var best_score := INF
	var second: FootballPlayer = null
	var second_score := INF
	for p in _outfield():
		var d := (p.position - carrier.position).length()
		# Prefer players already goal-side of the carrier.
		var goal_side := (goal - carrier.position).normalized().dot((p.position - carrier.position).normalized())
		var score := d - goal_side * 3.0
		if p == presser:
			score -= 2.0  # hysteresis
		if score < best_score:
			second = best
			second_score = best_score
			best_score = score
			best = p
		elif score < second_score:
			second_score = score
			second = p
	presser = best
	cover = second


func _assign_marks() -> void:
	marks.clear()
	if in_possession():
		return
	var s := side()
	var dangerous: Array[FootballPlayer] = []
	for q in ctx.players:
		if q.team_id != team_id and q.role == FootballPlayer.Role.OUTFIELD and q != ctx.possession.holder:
			# Opponents in our half are worth marking.
			if q.position.x * s < 8.0:
				dangerous.append(q)
	var free: Array[FootballPlayer] = []
	for p in _outfield():
		if p != presser and p != cover:
			free.append(p)
	for q in dangerous:
		var best: FootballPlayer = null
		var bd := 11.0
		for p in free:
			var base := base_position(p, false)
			var d := (base - q.position).length()
			if d < bd:
				bd = d
				best = p
		if best != null:
			marks[best] = q
			free.erase(best)


## Second-last opponent's x (in attack-direction coordinates) — the offside line.
func offside_line() -> float:
	var s := side()
	var xs: Array[float] = []
	for q in ctx.players:
		if q.team_id != team_id:
			xs.append(q.position.x * s)
	xs.sort()
	if xs.size() >= 2:
		return xs[xs.size() - 2]
	return FieldDims.HALF_LENGTH


## Shape position for `p` (formation slot, shifted with the ball).
func base_position(p: FootballPlayer, with_marking: bool = true) -> Vector3:
	if formation == null or p.formation_slot < 0:
		return p.position
	var s := side()
	var poss := in_possession()
	var bp := ctx.ball.ground_position()
	var t := formation.world_position(p.formation_slot, s, bp, poss)
	var depth: float = formation.slots[p.formation_slot].x
	if poss:
		# Forwards stretch the defence but stay onside.
		var line := maxf(offside_line(), bp.x * s) - 0.8
		if t.x * s > line:
			t.x = s * line
		if depth > 0.55:
			t.x = s * minf(maxf(t.x * s, line - 4.0), line)
	else:
		# Defensive block stays compact behind the ball.
		var ball_x := bp.x * s
		if depth > 0.3 and t.x * s > ball_x - 2.0:
			t.x = s * (ball_x - 2.0)
		if with_marking and marks.has(p):
			var q: FootballPlayer = marks[p]
			var goal := own_goal()
			var goal_side := q.position + (goal - q.position).normalized() * 1.8
			t = t.lerp(goal_side, 0.65)
	return FieldDims.clamp_to_pitch(t, 1.0)
