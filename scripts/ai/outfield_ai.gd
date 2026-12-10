class_name OutfieldAI
extends PlayerController
## Match outfield player. Uses its TeamBrain for team roles and decides:
##  * on the ball: shoot / chip / cross / pass (ground, through, lofted) /
##    dribble / clear, from distance, angle, pressure, lanes and offside;
##  * ball loose: the brain's chaser intercepts (headers on aerial balls,
##    first-time clearances in our box); the rest hold shape;
##  * defending: presser jockeys and tackles (standing or slide), cover sits
##    goal-side, the rest mark and keep the block;
##  * attacking without the ball: shape + support runs that stay onside;
##  * dead ball: walk to the set-piece target, take the restart if the taker.

var brain: TeamBrain
var _def := DefenderAI.new()
var _decide_cd := 0.0
var _restart_wait := -1.0
var _slide_cd := 0.0
var _header_cd := 0.0
var _support_offset := Vector3.ZERO
var _support_timer := 0.0


func _init(b: TeamBrain = null) -> void:
	brain = b


func update(p: FootballPlayer, ctx: SimContext, dt: float) -> void:
	_slide_cd = maxf(0.0, _slide_cd - dt)
	_header_cd = maxf(0.0, _header_cd - dt)
	look_at_ball(p, ctx)
	p.walk_intent = false
	var rules := ctx.rules
	if rules != null and not rules.is_live():
		_dead_ball(p, ctx, dt)
		return
	_restart_wait = -1.0
	if p.has_ball():
		_on_ball(p, ctx, dt)
		return
	var holder := ctx.possession.holder
	if ctx.ball.held_by != null:
		var keeper_team := (ctx.ball.held_by as FootballPlayer).team_id
		_hold_shape(p, ctx, keeper_team == p.team_id)
		return
	if holder == null:
		if brain.chaser == p:
			_chase(p, ctx)
		else:
			_hold_shape(p, ctx, brain.in_possession())
		return
	if holder.team_id != p.team_id:
		if p == brain.presser:
			_press(p, ctx, dt, holder)
		elif p == brain.cover:
			var goal := brain.own_goal()
			var spot := holder.position + (goal - holder.position).normalized() * 7.0
			steer_to(p, spot, 0.5, 6.0)
		else:
			_hold_shape(p, ctx, false)
		return
	_support(p, ctx, holder, dt)


# ------------------------------------------------------------------ loose ball
func _chase(p: FootballPlayer, ctx: SimContext) -> void:
	var h := brain.intercept_height()
	var ic: Array = ctx.intercept_for(p, h)
	var pt: Vector3 = ic[0]
	steer_to(p, pt, 0.1, 2.5)
	p.sprint_intent = true
	var b := ctx.ball.state.position
	var horiz := Vector2(b.x - p.position.x, b.z - p.position.z).length()
	if p.is_busy() or p.buffered_kick != null:
		return
	var side := brain.side()
	var goal := FieldDims.goal_centre(side)
	# Aerial ball at head height: head it when contested or in either box,
	# otherwise let it drop and control it.
	if b.y > 1.5 and b.y < 2.6 and horiz < 2.2 and _header_cd <= 0.0:
		var own_box := FieldDims.is_inside_penalty_area(p.position, -side)
		var att_box := FieldDims.is_inside_penalty_area(p.position, side)
		var contested := ctx.nearest_opponent_distance(p) < 3.0
		if own_box or att_box or contested:
			_header_cd = 0.6
			var kind := KickRequest.Kind.GROUND_PASS
			if att_box:
				kind = KickRequest.Kind.SHOT
			elif own_box or p.position.x * side < -FieldDims.HALF_LENGTH * 0.4:
				kind = KickRequest.Kind.CLEARANCE
			var req := KickRequest.make(kind, 0.8, (goal - p.position).normalized())
			if kind == KickRequest.Kind.SHOT:
				req.direction = Vector3.ZERO
			p.request_kick(req)
			return
	# First-time clearance from our own box when under pressure.
	var own := -side
	if FieldDims.is_inside_penalty_area(p.position, own) and horiz < 1.6 and b.y < 1.2:
		if ctx.nearest_opponent_distance(p) < 4.0:
			p.request_kick(KickRequest.make(KickRequest.Kind.CLEARANCE, 0.85, Vector3(side, 0, -signf(p.position.z) * 0.5)))
			return
	# Volley at goal when the ball drops in the box.
	if b.y > 0.35 and b.y < 1.2 and horiz < 1.5 and (goal - p.position).length() < 16.0:
		var vreq := KickRequest.make(KickRequest.Kind.SHOT, 0.75, Vector3.ZERO)
		p.request_kick(vreq)


# ------------------------------------------------------------------ defending
func _press(p: FootballPlayer, ctx: SimContext, dt: float, holder: FootballPlayer) -> void:
	_def.aggression = 0.55
	_def.update(p, ctx, dt)
	p.sprint_intent = p.sprint_intent or (holder.position - p.position).length() > 6.0
	# Slide tackle: carrier escaping, chasing from the side / front at close range.
	if _slide_cd > 0.0 or p.is_busy():
		return
	var to_ball := ctx.ball.state.position - p.position
	to_ball.y = 0.0
	var d := to_ball.length()
	if d < 2.4 and d > 1.1 and p.velocity.length() > 4.0 and p.facing.dot(to_ball / d) > 0.85:
		var loose := Vector2(ctx.ball.state.position.x - holder.control_point().x, ctx.ball.state.position.z - holder.control_point().z).length()
		var escaping := holder.velocity.length() > 4.5
		if (loose > 0.9 or escaping) and ctx.rng.randf() < 1.2 * dt:
			p.start_slide()
			_slide_cd = 3.5


func _hold_shape(p: FootballPlayer, ctx: SimContext, attacking: bool) -> void:
	var t := brain.base_position(p)
	var d := (t - p.position).length()
	steer_to(p, t, 0.8, 10.0 if attacking else 7.0)
	if d < 4.0 and not attacking:
		p.has_look_target = true
		p.look_target = ctx.ball.state.position


# ------------------------------------------------------------------ attacking
func _support(p: FootballPlayer, ctx: SimContext, holder: FootballPlayer, dt: float) -> void:
	var base := brain.base_position(p)
	var to_holder := holder.position - p.position
	to_holder.y = 0.0
	var dist := to_holder.length()
	_support_timer -= dt
	if _support_timer <= 0.0:
		_support_timer = ctx.rng.randf_range(1.2, 2.5)
		var s := brain.side()
		_support_offset = Vector3(s * ctx.rng.randf_range(-2.0, 6.0), 0, ctx.rng.randf_range(-5.0, 5.0))
	var target := base + _support_offset * 0.5
	# Nearby players offer a short option at an angle.
	if dist < 18.0:
		var lateral := signf(p.position.z - holder.position.z)
		if lateral == 0.0:
			lateral = 1.0
		var angle_spot := holder.position + Vector3(brain.side() * 4.0, 0, lateral * 10.0)
		target = target.lerp(angle_spot, 0.45)
	# Never run offside.
	var line := maxf(brain.offside_line(), ctx.ball.state.position.x * brain.side()) - 0.8
	if target.x * brain.side() > line:
		target.x = brain.side() * line
	steer_to(p, FieldDims.clamp_to_pitch(target, 1.5), 0.8, 9.0)


# ------------------------------------------------------------------ on the ball
func _on_ball(p: FootballPlayer, ctx: SimContext, dt: float) -> void:
	var side := brain.side()
	var goal := FieldDims.goal_centre(side)
	var to_goal := goal - p.position
	to_goal.y = 0.0
	var dist := to_goal.length()
	var pressure := ctx.nearest_opponent_distance(p)
	var dir := _carry_direction(p, ctx, to_goal / maxf(dist, 0.01))
	var space := _space_ahead(p, ctx, dir)
	p.move_intent = dir * (1.0 if space > 6.0 else 0.7)
	p.sprint_intent = space > 12.0 and dist > 22.0 and p.stamina > 0.3
	_decide_cd -= dt
	if p.is_busy() or p.buffered_kick != null:
		return
	var holding := ctx.possession.holder_time
	if holding < 0.25:
		return
	if _decide_cd > 0.0 and pressure > 2.2:
		return
	_decide_cd = ctx.rng.randf_range(0.2, 0.5)

	# --- shoot
	var angle_q := clampf(1.0 - absf(p.position.z) / maxf(dist, 1.0), 0.0, 1.0)
	var lane := lane_clear(ctx, p, p.position, goal, 1.0)
	var xg := clampf(1.0 - dist / 30.0, 0.0, 1.0) * (0.4 + 0.6 * angle_q) * (1.0 if lane else 0.6)
	var long_range := dist < 26.0 and pressure > 2.5 and lane and angle_q > 0.5 and ctx.rng.randf() < 0.35
	if dist < 30.0 and (xg > 0.3 or long_range or (dist < 14.0 and ctx.rng.randf() < 0.8)):
		_shoot(p, ctx, dist)
		return
	# --- cross from wide in the final third
	if absf(p.position.z) > 19.0 and p.position.x * side > FieldDims.HALF_LENGTH - 24.0:
		var in_box := 0
		for m in ctx.teammates_of(p):
			if FieldDims.is_inside_penalty_area(m.position, side):
				in_box += 1
		if in_box >= 1 and ctx.rng.randf() < 0.75:
			p.request_kick(KickRequest.make(KickRequest.Kind.CROSS, ctx.rng.randf_range(0.45, 0.85), Vector3.ZERO))
			return
	# --- pass
	var best := _best_pass(p, ctx)
	var best_mate: FootballPlayer = best[0]
	var best_score: float = best[1]
	var dribble_value := clampf(space / 8.0, 0.0, 1.5) - (0.9 if pressure < 2.0 else 0.0)
	var forced := pressure < 1.6 and best_score > -0.8
	if best_mate != null and (forced or (best_score > 0.0 and best_score > dribble_value + 0.2)):
		_pass_to(p, ctx, best_mate, best[2])
		return
	# --- clear our lines under pressure in our own third
	if p.position.x * side < -FieldDims.HALF_LENGTH * 0.45 and pressure < 2.0:
		p.request_kick(KickRequest.make(KickRequest.Kind.CLEARANCE, 0.85, Vector3(side, 0, 0)))
		return
	# --- carry: knock it into space when there is room to run
	if space > 14.0 and p.velocity.length() > 5.0 and ctx.rng.randf() < 0.15:
		p.request_kick(KickRequest.make(KickRequest.Kind.KNOCK_ON, 0.5, dir))


func _carry_direction(p: FootballPlayer, ctx: SimContext, to_goal: Vector3) -> Vector3:
	var dir := to_goal
	var side := brain.side()
	# Far from goal, carry mostly straight up the pitch.
	if p.position.x * side < FieldDims.HALF_LENGTH - 30.0:
		dir = (Vector3(side, 0, 0) * 0.8 + to_goal * 0.2).normalized()
	for q in ctx.opponents_of(p):
		var away := p.position - q.position
		away.y = 0.0
		var d := away.length()
		if d < 5.0 and d > 0.01:
			dir = (dir + away / d * (5.0 - d) * 0.22).normalized()
	# Stay away from the touchline.
	if absf(p.position.z) > FieldDims.HALF_WIDTH - 3.0:
		dir.z -= signf(p.position.z) * 0.6
	return Vector3(dir.x, 0, dir.z).normalized()


## Distance to the nearest opponent inside a forward cone.
func _space_ahead(p: FootballPlayer, ctx: SimContext, dir: Vector3) -> float:
	var best := 30.0
	for q in ctx.opponents_of(p):
		var to := q.position - p.position
		to.y = 0.0
		var d := to.length()
		if d < 0.01:
			return 0.0
		if dir.dot(to / d) > 0.5:
			best = minf(best, d)
	return best


## Time margin (s) by which the ball beats every opponent along a ground pass
## from `from` to `to` (negative = likely intercepted).
static func ground_pass_margin(ctx: SimContext, p: FootballPlayer, from: Vector3, to: Vector3) -> float:
	var seg := to - from
	seg.y = 0.0
	var dist := seg.length()
	if dist < 0.5:
		return 1.0
	var dir := seg / dist
	var avg_speed := 7.0 + dist * 0.12
	var worst := INF
	for q in ctx.opponents_of(p):
		var rel := q.position - from
		rel.y = 0.0
		var along := clampf(rel.dot(dir), 0.0, dist)
		var off := (rel - dir * along).length()
		# Standing in the lane (within leg reach): the ball simply runs into
		# him, no reaction needed.
		if off < 1.0 and rel.dot(dir) > -0.3 and rel.dot(dir) < dist + 0.5:
			return -1.0
		var t_ball := along / avg_speed
		var q_speed := q.attributes.sprint_speed() * 0.85
		var t_opp := q.attributes.reaction_time() + maxf(off - 1.1, 0.0) / q_speed
		worst = minf(worst, t_opp - t_ball)
	return worst


## Margin by which `mate` reaches `spot` before any opponent (lofted / through balls).
static func race_margin(ctx: SimContext, p: FootballPlayer, mate: FootballPlayer, spot: Vector3, flight: float) -> float:
	var t_mate := maxf((spot - mate.position).length() - 0.8, 0.0) / (mate.attributes.sprint_speed() * 0.9)
	var best_opp := INF
	for q in ctx.opponents_of(p):
		var t := q.attributes.reaction_time() + maxf((spot - q.position).length() - 0.8, 0.0) / (q.attributes.sprint_speed() * 0.9)
		best_opp = minf(best_opp, t)
	return best_opp - maxf(t_mate, flight)


## Best pass: [receiver, score, kind, target point or Vector3.INF].
func _best_pass(p: FootballPlayer, ctx: SimContext) -> Array:
	var side := brain.side()
	var best: FootballPlayer = null
	var best_score := -INF
	var best_kind := KickRequest.Kind.GROUND_PASS
	var bp := ctx.ball.state.position
	for mate in ctx.teammates_of(p):
		var to := mate.position - p.position
		to.y = 0.0
		var d := to.length()
		if d < 5.0 or d > 50.0:
			continue
		if ctx.rules != null and ctx.rules.is_offside_position(mate, bp):
			continue
		var progress := (mate.position.x - p.position.x) * side
		var open := minf(ctx.nearest_opponent_distance(mate), 8.0)
		var kind := KickRequest.Kind.GROUND_PASS
		var aim := mate.position + mate.velocity * clampf(d / 15.0, 0.3, 1.5)
		var margin := ground_pass_margin(ctx, p, bp, aim)
		# Through ball into the space ahead of a forward run.
		var run := mate.velocity
		run.y = 0.0
		if run.x * side > 3.0 and progress > 2.0:
			var spot := mate.position + (run.normalized() * 0.6 + Vector3(side, 0, 0) * 0.4).normalized() * 8.0
			if absf(spot.z) < FieldDims.HALF_WIDTH - 2.0 and spot.x * side < FieldDims.HALF_LENGTH - 6.0:
				var tm := minf(ground_pass_margin(ctx, p, bp, spot), race_margin(ctx, p, mate, spot, (spot - bp).length() / 12.0))
				if tm > 0.25 and tm > margin - 0.2:
					kind = KickRequest.Kind.THROUGH_PASS
					margin = tm
					progress += 6.0
		if kind == KickRequest.Kind.GROUND_PASS and margin < 0.15 and d > 14.0:
			# Lane blocked: chip it over if he wins the race to the landing spot.
			var lm := race_margin(ctx, p, mate, aim, 0.7 + d * 0.045)
			if lm > 0.3:
				kind = KickRequest.Kind.LOB_PASS
				margin = lm - 0.25  # lofted balls are harder to control
		var safety := clampf(margin, -1.0, 0.6)
		var into_final := mate.position.x * side > FieldDims.HALF_LENGTH - 35.0 and progress > 0.0
		# A pass has to gain something over keeping the ball (baseline cost).
		var score := progress * 0.07 + open * 0.1 + safety * 1.5 - d * 0.012 - 1.2 + (0.4 if into_final else 0.0)
		if margin < 0.0:
			score -= 2.0
		if mate.role == FootballPlayer.Role.GOALKEEPER:
			score -= 1.0
		if score > best_score:
			best_score = score
			best = mate
			best_kind = kind
	return [best, best_score, best_kind]


func _pass_to(p: FootballPlayer, ctx: SimContext, mate: FootballPlayer, kind: int = KickRequest.Kind.GROUND_PASS) -> void:
	var to := mate.position - p.position
	to.y = 0.0
	var d := to.length()
	var power := clampf(d / 40.0, 0.25, 0.85)
	p.request_kick(KickRequest.make(kind, power, to / maxf(d, 0.01)).with_receiver(mate))


func _shoot(p: FootballPlayer, ctx: SimContext, dist: float) -> void:
	var side := brain.side()
	var keeper := ctx.goalkeeper_defending(side)
	var kind := KickRequest.Kind.SHOT
	var off_line := 0.0
	if keeper != null:
		off_line = FieldDims.HALF_LENGTH - keeper.position.x * side
	if dist < 20.0 and off_line > 4.0 and ctx.rng.randf() < 0.4:
		kind = KickRequest.Kind.CHIP_SHOT
	elif absf(p.position.z) > 6.0 and ctx.rng.randf() < 0.45:
		kind = KickRequest.Kind.FINESSE_SHOT
	var power := clampf(0.45 + dist / 40.0, 0.5, 0.92)
	if kind == KickRequest.Kind.CHIP_SHOT:
		power = 0.5
	p.request_kick(KickRequest.make(kind, power, Vector3.ZERO))


# ------------------------------------------------------------------ dead ball
func _dead_ball(p: FootballPlayer, ctx: SimContext, dt: float) -> void:
	var rules := ctx.rules
	if rules.is_taker(p):
		p.move_intent = Vector3.ZERO
		p.sprint_intent = false
		if rules.phase != MatchRules.Phase.WAIT_RESTART:
			return
		if _restart_wait < 0.0:
			_restart_wait = ctx.rng.randf_range(0.7, 1.6)
			if rules.restart == MatchRules.Restart.PENALTY:
				_restart_wait = 1.6
		_restart_wait -= dt
		if _restart_wait <= 0.0 and not p.is_busy() and p.buffered_kick == null:
			take_restart(p, ctx)
			_restart_wait = 1.5  # retry later if the kick could not start
		return
	_restart_wait = -1.0
	if p.has_set_piece_target:
		var t := p.set_piece_target
		var d := (t - p.position).length()
		steer_to(p, t, 0.3, 6.0)
		p.sprint_intent = d > 10.0
	else:
		p.move_intent = Vector3.ZERO
		p.sprint_intent = false


## Chooses and requests the restart kick for the taker (also used for the
## human team's taker in automated runs).
func take_restart(p: FootballPlayer, ctx: SimContext) -> void:
	var rules := ctx.rules
	var side := ctx.attack_side(p.team_id)
	var goal := FieldDims.goal_centre(side)
	match rules.restart:
		MatchRules.Restart.KICK_OFF:
			var back := _nearest_mate(p, ctx, func(m: FootballPlayer) -> bool: return m.position.x * side < -2.0 and m.role == FootballPlayer.Role.OUTFIELD)
			if back != null:
				p.request_kick(KickRequest.make(KickRequest.Kind.GROUND_PASS, 0.35, back.position - p.position).with_receiver(back))
			else:
				p.request_kick(KickRequest.make(KickRequest.Kind.GROUND_PASS, 0.3, Vector3(-side, 0, 0.3)))
		MatchRules.Restart.THROW_IN:
			var mate := _nearest_mate(p, ctx, func(m: FootballPlayer) -> bool:
				return m.role == FootballPlayer.Role.OUTFIELD and (m.position - p.position).length() < 22.0 and ctx.nearest_opponent_distance(m) > 2.5)
			if mate == null:
				mate = _nearest_mate(p, ctx, func(m: FootballPlayer) -> bool: return m.role == FootballPlayer.Role.OUTFIELD)
			var dirv := (mate.position - p.position) if mate != null else Vector3(side, 0, -signf(p.position.z))
			var req := KickRequest.make(KickRequest.Kind.THROW, 0.6, dirv)
			if mate != null:
				req.with_receiver(mate)
			p.request_kick(req)
		MatchRules.Restart.CORNER:
			if ctx.rng.randf() < 0.85:
				p.request_kick(KickRequest.make(KickRequest.Kind.CROSS, ctx.rng.randf_range(0.5, 0.8), Vector3.ZERO))
			else:
				_pass_any(p, ctx)
		MatchRules.Restart.PENALTY:
			var z := ctx.rng.randf_range(1.6, 3.1) * (1.0 if ctx.rng.randf() < 0.5 else -1.0)
			var y := ctx.rng.randf_range(0.3, 1.7)
			var preq := KickRequest.make(KickRequest.Kind.SHOT, 0.78, Vector3.ZERO).with_target(Vector3(goal.x, y, z))
			p.request_kick(preq)
		MatchRules.Restart.FREE_KICK:
			var d := (goal - p.position).length()
			if d < 30.0 and absf(p.position.z) < 20.0 and ctx.rng.randf() < 0.65:
				var kind := KickRequest.Kind.FINESSE_SHOT if ctx.rng.randf() < 0.6 else KickRequest.Kind.SHOT
				p.request_kick(KickRequest.make(kind, 0.8, Vector3.ZERO))
			elif d < 40.0 and ctx.rng.randf() < 0.5:
				p.request_kick(KickRequest.make(KickRequest.Kind.CROSS, 0.6, Vector3.ZERO))
			else:
				_pass_any(p, ctx)
		_:
			_pass_any(p, ctx)


func _pass_any(p: FootballPlayer, ctx: SimContext) -> void:
	var best: Array = _best_pass(p, ctx)
	var mate: FootballPlayer = best[0]
	if mate != null:
		_pass_to(p, ctx, mate, best[2])
	else:
		p.request_kick(KickRequest.make(KickRequest.Kind.LOB_PASS, 0.6, Vector3(brain.side(), 0, 0)))


func _nearest_mate(p: FootballPlayer, ctx: SimContext, ok: Callable) -> FootballPlayer:
	var best: FootballPlayer = null
	var bd := INF
	for m in ctx.teammates_of(p):
		if not ok.call(m):
			continue
		var d := (m.position - p.position).length()
		if d < bd:
			bd = d
			best = m
	return best
