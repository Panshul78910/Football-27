class_name KeeperAI
extends PlayerController
## Goalkeeper brain:
##  * Angle play: stands on the ball-goal bisector, deeper/shallower with range.
##  * Reacts to every strike after his reaction time, predicts where the ball
##    crosses his plane with the real ball physics and either sets, shuffles or
##    dives (dive reach and speed from attributes).
##  * Catches or parries depending on ball speed vs. handling.
##  * Rushes out to smother 1v1s and claims loose balls in his box.
##  * Distributes (throw / roll) to a teammate, or to `return_target` in training.

var return_target: FootballPlayer = null
## Multiplier on reaction time and reach (difficulty).
var skill_scale := 1.0

var _last_serial := -1
var _react_left := 0.0
var _planned := true
var _shuffle_to := Vector3.ZERO
var _has_shuffle := false
var _parry_cd := 0.0
var _restart_wait := -1.0


func update(p: FootballPlayer, ctx: SimContext, dt: float) -> void:
	_parry_cd = maxf(0.0, _parry_cd - dt)
	look_at_ball(p, ctx)
	var own_side := -ctx.attack_side(p.team_id)
	var goal := FieldDims.goal_centre(own_side)

	var rules := ctx.rules
	if rules != null and not rules.is_live():
		_dead_ball(p, ctx, dt)
		return
	_restart_wait = -1.0
	if p.is_holding_ball_in_hands():
		_distribute(p, ctx)
		return
	if p.is_diving():
		p.move_intent = Vector3.ZERO
		_try_handle(p, ctx)
		return

	if ctx.ball.kick_serial != _last_serial:
		_last_serial = ctx.ball.kick_serial
		_react_left = p.attributes.reaction_time() / skill_scale
		_planned = false
		_has_shuffle = false
	if _react_left > 0.0:
		_react_left -= dt
	elif not _planned:
		_planned = true
		_plan_save(p, ctx, own_side)

	_try_handle(p, ctx)
	if p.is_diving():
		return

	if _has_shuffle:
		steer_to(p, _shuffle_to, 0.08, 0.5)
		if (_shuffle_to - p.position).length() < 0.1:
			_has_shuffle = false
		return

	var b := ctx.ball.ground_position()
	var holder := ctx.possession.holder
	# 1v1: rush the attacker to narrow the angle / smother.
	if holder != null and holder.team_id != p.team_id:
		var hd := (holder.position - goal).length()
		if hd < 15.0 and FieldDims.is_inside_penalty_area(holder.position, own_side):
			var to_goal := (goal - holder.position).normalized()
			steer_to(p, holder.position + to_goal * lerpf(1.2, 4.0, hd / 15.0), 0.2, 2.0)
			return
	# Loose ball in the box that I can reach first: claim it.
	if holder == null and ctx.ball.held_by == null and FieldDims.is_inside_penalty_area(b, own_side):
		var ic: Array = ctx.intercept_for(p, 2.2)
		var ipt: Vector3 = ic[0]
		if FieldDims.is_inside_penalty_area(ipt, own_side) and is_first_to_ball(p, ctx):
			var close := true
			for q in ctx.opponents_of(p):
				if float(ctx.intercept_for(q)[1]) < float(ic[1]) - 0.1:
					close = false
			if close:
				steer_to(p, ipt, 0.1, 2.0)
				return
	# Angle play.
	var to_ball := b - goal
	to_ball.y = 0.0
	var dist := to_ball.length()
	var depth := clampf(0.8 + dist * 0.075, 0.8, 5.0) * clampf(p.attributes.gk_positioning / 70.0, 0.7, 1.15)
	var target := goal + to_ball.normalized() * depth if dist > 0.1 else goal + Vector3(-own_side, 0, 0)
	target.z = clampf(target.z, -FieldDims.GOAL_WIDTH * 0.5 + 0.3, FieldDims.GOAL_WIDTH * 0.5 - 0.3)
	if own_side * target.x > FieldDims.HALF_LENGTH - 0.4:
		target.x = own_side * (FieldDims.HALF_LENGTH - 0.4)
	steer_to(p, target, 0.15, 6.0)


func _plan_save(p: FootballPlayer, ctx: SimContext, own_side: int) -> void:
	var v := ctx.ball.state.velocity
	if v.x * own_side < 3.0 or ctx.ball.held_by != null:
		return
	var pred := ctx.ball_prediction()
	var plane_x := p.position.x
	var crossing := Vector3.ZERO
	var t_cross := -1.0
	for i in range(1, pred.size()):
		var a: Vector3 = pred[i - 1]
		var c: Vector3 = pred[i]
		if (a.x - plane_x) * own_side < 0.0 and (c.x - plane_x) * own_side >= 0.0:
			var f := (plane_x - a.x) / (c.x - a.x)
			crossing = a.lerp(c, f)
			t_cross = (i - 1 + f) * SimContext.PRED_DT
			break
	if t_cross < 0.0:
		return
	# Penalty: the keeper must commit early and may guess the wrong way.
	var rules := ctx.rules
	if rules != null and rules.last_restart == MatchRules.Restart.PENALTY and rules.phase_time < 1.2:
		if ctx.rng.randf() < 0.42:
			crossing.z = -crossing.z
		p.start_dive(crossing, clampf(t_cross, 0.25, 0.5))
		return
	# Would it be on target? Check the goal-line crossing too.
	var on_target := false
	var line_x := own_side * FieldDims.HALF_LENGTH
	for i in range(1, pred.size()):
		var a2: Vector3 = pred[i - 1]
		var c2: Vector3 = pred[i]
		if (a2.x - line_x) * own_side < 0.0 and (c2.x - line_x) * own_side >= 0.0:
			var f2 := (line_x - a2.x) / (c2.x - a2.x)
			var g := a2.lerp(c2, f2)
			on_target = absf(g.z) < FieldDims.GOAL_WIDTH * 0.5 + 0.35 and g.y < FieldDims.GOAL_HEIGHT + 0.3
			break
	var lateral := Vector2(crossing.x - p.position.x, crossing.z - p.position.z).length()
	if not on_target and lateral > 1.2:
		return
	var shuffle_speed := 4.0
	if lateral < 0.55 and crossing.y < 2.0:
		_shuffle_to = Vector3(crossing.x, 0, crossing.z)
		_has_shuffle = true
	elif lateral / shuffle_speed < t_cross - 0.15 and crossing.y < 1.9:
		_shuffle_to = Vector3(crossing.x, 0, crossing.z)
		_has_shuffle = true
	else:
		var dive_t := clampf(t_cross, 0.18, 0.6) / clampf(skill_scale, 0.6, 1.4)
		p.start_dive(crossing, dive_t)


func _try_handle(p: FootballPlayer, ctx: SimContext) -> void:
	var ball := ctx.ball
	if ball.held_by != null or _parry_cd > 0.0:
		return
	if ctx.rules != null and not ctx.rules.is_live():
		return
	var bp := ball.state.position
	if not p.can_use_hands(bp) or p.kick_ignore_time > 0.0:
		return
	# Never re-gather a ball he just released unless it comes back toward goal.
	var own := -ctx.attack_side(p.team_id)
	if ball.last_kicker == p and ball.state.velocity.x * own <= 0.5:
		return
	var reach := 0.38 + PlayerAttributes.n(p.attributes.gk_diving) * 0.16 * skill_scale
	var hands := p.hand_position()
	var near_hands := bp.distance_to(hands) < reach
	var body_rel := bp - p.position
	var near_body := not p.is_diving() and Vector2(body_rel.x, body_rel.z).length() < 0.65 and bp.y < 2.25
	if not near_hands and not near_body:
		return
	var speed := ball.state.velocity.length()
	var handling := PlayerAttributes.n(p.attributes.gk_handling) * skill_scale
	var limit := lerpf(13.0, 25.0, clampf(handling, 0.0, 1.0)) + (6.0 if near_body else 0.0)
	if p.is_diving():
		limit *= 0.8
	if speed < limit and ctx.rng.randf() < 0.72 + 0.25 * handling:
		ball.held_by = p
		ball.state.velocity = Vector3.ZERO
		ball.state.spin = Vector3.ZERO
		ball.last_kicker = p
		ctx.possession.force_holder(p)
		ctx.events.keeper_save.emit(p, true)
	else:
		var own_side := -ctx.attack_side(p.team_id)
		var v := ball.state.velocity
		var out := Vector3(-absf(v.x) * own_side * 0.35, absf(v.y) * 0.3 + 1.5, v.z * 0.45)
		out = out.rotated(Vector3.UP, ctx.rng.randfn(0.0, 0.35))
		if out.x * own_side > -2.0:
			out.x = -own_side * 3.0
		ball.kick(out, Vector3.ZERO, p)
		ctx.possession.force_holder(null)
		_parry_cd = 0.45
		p.kick_ignore_time = 0.45
		ctx.events.keeper_save.emit(p, false)


func _dead_ball(p: FootballPlayer, ctx: SimContext, dt: float) -> void:
	var rules := ctx.rules
	look_at_ball(p, ctx)
	if rules.is_taker(p):
		p.move_intent = Vector3.ZERO
		if rules.phase != MatchRules.Phase.WAIT_RESTART:
			return
		if _restart_wait < 0.0:
			_restart_wait = ctx.rng.randf_range(1.0, 2.0)
		_restart_wait -= dt
		if _restart_wait <= 0.0 and not p.is_busy() and p.buffered_kick == null:
			_restart_wait = 1.5
			_goal_kick(p, ctx)
		return
	_restart_wait = -1.0
	if p.has_set_piece_target:
		steer_to(p, p.set_piece_target, 0.2, 8.0)
	else:
		p.move_intent = Vector3.ZERO


## Goal kick: short to a free defender, otherwise long to a midfielder / forward.
func _goal_kick(p: FootballPlayer, ctx: SimContext) -> void:
	var side := ctx.attack_side(p.team_id)
	var short: FootballPlayer = null
	var long_t: FootballPlayer = null
	var best_long := -INF
	for mate in ctx.teammates_of(p):
		var d := (mate.position - p.position).length()
		var free := ctx.nearest_opponent_distance(mate)
		if d < 25.0 and free > 6.0 and (short == null or free > ctx.nearest_opponent_distance(short)):
			short = mate
		var adv := mate.position.x * side
		if d > 30.0 and d < 60.0 and free + adv * 0.05 > best_long:
			best_long = free + adv * 0.05
			long_t = mate
	if short != null and ctx.rng.randf() < 0.55:
		p.request_kick(KickRequest.make(KickRequest.Kind.GROUND_PASS, 0.45, short.position - p.position).with_receiver(short))
	elif long_t != null:
		p.request_kick(KickRequest.make(KickRequest.Kind.LOB_PASS, 0.8, long_t.position - p.position).with_receiver(long_t))
	else:
		p.request_kick(KickRequest.make(KickRequest.Kind.CLEARANCE, 0.85, Vector3(side, 0, 0)))


func _distribute(p: FootballPlayer, ctx: SimContext) -> void:
	p.move_intent = Vector3.ZERO
	if ctx.possession.holder_time < 1.4 or p.is_busy():
		return
	var target: FootballPlayer = null
	var best := INF
	for mate in ctx.teammates_of(p):
		var d := (mate.position - p.position).length()
		var free := ctx.nearest_opponent_distance(mate)
		if free > 4.0 and d < best:
			best = d
			target = mate
	if target == null:
		target = return_target
	if target == null:
		var own_side := -ctx.attack_side(p.team_id)
		p.request_kick(KickRequest.make(KickRequest.Kind.CLEARANCE, 0.9, Vector3(-own_side, 0, 0)))
		return
	p.look_target = target.position
	var req := KickRequest.make(KickRequest.Kind.THROW, 0.6, target.position - p.position)
	req.with_target(target.position + (target.position - p.position).normalized() * -1.0)
	p.request_kick(req)
