class_name HumanController
extends PlayerController
## Maps keyboard / gamepad input (camera-relative) to player intents and
## charged kicks. Exposes charge state for the HUD power bar.

const CHARGE_TIME := 0.95
const KICK_ACTIONS := {
	"pass": KickRequest.Kind.GROUND_PASS,
	"shoot": KickRequest.Kind.SHOT,
	"through_pass": KickRequest.Kind.THROUGH_PASS,
	"lob_pass": KickRequest.Kind.LOB_PASS,
	"finesse_shot": KickRequest.Kind.FINESSE_SHOT,
}

var charging_action := ""
var charge := 0.0
var last_kind := -1


func is_charging() -> bool:
	return charging_action != ""


func charging_kind() -> int:
	return KICK_ACTIONS.get(charging_action, -1)


func update(p: FootballPlayer, ctx: SimContext, dt: float) -> void:
	var v := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var b := ctx.camera_basis
	var fwd := -b.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3(0, 0, -1)
	var right := b.x
	right.y = 0.0
	right = right.normalized() if right.length() > 0.01 else Vector3(1, 0, 0)
	var dir := right * v.x + fwd * (-v.y)
	p.move_intent = dir.limit_length(1.0)
	p.sprint_intent = Input.is_action_pressed("sprint")
	p.has_look_target = not p.has_ball() and dir.length() < 0.2
	p.look_target = ctx.ball.state.position

	var near_ball := p.has_ball() or _ball_coming(p, ctx)

	if charging_action == "":
		for action: String in KICK_ACTIONS:
			if Input.is_action_just_pressed(action):
				if action == "shoot" and not near_ball and not p.is_holding_ball_in_hands():
					p.start_tackle()
				else:
					charging_action = action
					charge = 0.0
				break
	else:
		charge = minf(1.0, charge + dt / CHARGE_TIME)
		if not Input.is_action_pressed(charging_action):
			var req := KickRequest.make(KICK_ACTIONS[charging_action], maxf(charge, 0.15), dir)
			last_kind = req.kind
			p.request_kick(req)
			charging_action = ""
			charge = 0.0

	if Input.is_action_just_pressed("knock_on") and p.has_ball():
		var kdir := dir if dir.length() > 0.2 else p.facing
		p.request_kick(KickRequest.make(KickRequest.Kind.KNOCK_ON, 0.6 if p.sprint_intent else 0.35, kdir))


func _ball_coming(p: FootballPlayer, ctx: SimContext) -> bool:
	var to := p.position - ctx.ball.state.position
	to.y = 0.0
	var d := to.length()
	if d < 3.0:
		return true
	var v := ctx.ball.state.velocity
	v.y = 0.0
	return d < 18.0 and v.length() > 2.0 and v.normalized().dot(to / d) > 0.85
