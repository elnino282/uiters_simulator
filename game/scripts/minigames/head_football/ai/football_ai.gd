class_name FootballAI
extends RefCounted
## The computer player of a head-football match (PD-066), modelled on BasketballAI. Each tick decide() turns what it
## sees of the FootballMatch into the button mask for its seat, like a person's keys. It sees the ball as it was
## `reaction_ticks` ago and reconsiders where to stand every `think_ticks`: guarding its goal (goal-side of where the
## ball will be) when the ball is on its half or coming at it, otherwise getting behind the ball to strike it toward
## the rival's goal, mostly standing back so a dropping ball comes to its boot (volley_preference). It shoots first
## when the match's own kick preview says the shot would go forward, else jumps for balls coming over at head
## height; it stands still for a moment after each kick, and does not flip between plans more than five times a
## second. Its seeded RNG keeps a match repeatable. Difficulty is only FootballAIParams.

const Keys = FootballPlayer.Action
## Plan changes allowed within this many ticks before the plan is held for HOLD_TICKS.
const CHANGE_WINDOW := 60
const HOLD_TICKS := 30
## Ticks between two jumps.
const JUMP_COOLDOWN := 40
## Ticks a careful player waits for a shot at the goal before it shoots anyway.
const PATIENCE := 45
## How far behind where the ball comes down it stands: right under it for a header, or further back so the ball drops
## into the reach of its boot (a volley; volley_preference of its thoughts). Goal-side of it to defend.
const HEADER_GAP := 22.0
const VOLLEY_GAP := 40.0
const DEFEND_GAP := 26.0
## When the rival gets to the ball first, it waits this far goal-side of it instead of running in under it: a ball flicked
## over its head there would leave the goal open.
const COVER_GAP := 78.0
## A ball this close ahead at jumping height, with the rival this close to it, is worth going up for.
const CHALLENGE_REACH := 46.0
const CHALLENGE_RIVAL := 62.0

enum Plan { ATTACK, DEFEND }

var params: FootballAIParams
var seat: int
## +1 when it attacks the right goal.
var side: int
var rng := RandomNumberGenerator.new()
var plan := Plan.ATTACK
var target_x: float
var _seen: Array[PackedVector2Array] = []
var _think_left: int = 0
var _recover_left: int = 0
var _jump_wait: int = 0
var _move_budget: float = 0.0
## This thought it shoots only at the goal (kick_accuracy); otherwise at anything forward.
var _picky: bool = true
## Ticks it has had the ball in reach without a shot at the goal.
var _waited: int = 0
var _willing_jump: bool = true
## This thought it covers its goal when the rival is first to the ball (cover_chance).
var _cover: bool = false
var _careless: bool = false
## This thought it goes for an overhead kick when the chance comes (bicycle_rate).
var _bicycle: bool = false
## This thought it sets up to volley the ball rather than head it (volley_preference).
var _volley: bool = false
## The run held through the current swing.
var _swing_move: int = 0
## Thoughts left in which it goes right up to the ball for a chip.
var _blocked: int = 0
## Ticks the rival has stood in its way to a ball beyond them.
var _held: int = 0
var _changes: Array[int] = []
var _hold_left: int = 0
var _tick: int = 0
var _was_live: bool = false


func _init(ai_params: FootballAIParams, ai_seat: int, rng_seed: int) -> void:
	params = ai_params
	seat = ai_seat
	side = 1 if seat == 0 else -1
	rng.seed = rng_seed
	target_x = FootballMatch.WIDTH * 0.5


func decide(sim: FootballMatch) -> int:
	_tick += 1
	if sim.phase != FootballMatch.Phase.LIVE:
		_was_live = false
		_seen.clear()
		_think_left = 0
		_recover_left = 0
		_held = 0
		return 0
	if not _was_live:
		_was_live = true
		_seen.clear()
	_seen.append(PackedVector2Array([sim.ball, sim.velocity]))
	if _seen.size() > params.reaction_ticks + 1:
		_seen.remove_at(0)
	var me := sim.players[seat]
	_jump_wait = maxi(_jump_wait - 1, 0)
	_hold_left = maxi(_hold_left - 1, 0)
	if me.swing > 0 or me.stun > 0:
		# Keep the run the kick preview assumed, so the swing meets the ball where it said.
		return _swing_move
	if _recover_left > 0:
		_recover_left -= 1
		return 0
	_think_left -= 1
	if _think_left <= 0:
		_think_left = params.think_ticks
		_think(sim, me)
	var keys := _move(sim, me)
	_swing_move = keys
	# A shot first: it only goes up for a header when it has no kick at the ball.
	var strike := _strike(sim, me, keys)
	if strike != 0:
		return keys | strike
	var jump := _jump(sim, me)
	_held = _held + 1 if _rival_blocks(sim, me) else 0
	if jump == 0 and (_must_hop(sim, me) or _held > params.reaction_ticks and me.ground_ticks >= sim.params.hop_rest):
		jump = Keys.JUMP
		_jump_wait = JUMP_COOLDOWN
	return keys | jump


func _think(sim: FootballMatch, me: FootballPlayer) -> void:
	var seen := _seen[0]
	var ball := seen[0]
	var velocity := seen[1]
	var landing := predict_x(sim, ball, velocity, me)
	var own_half := (landing - FootballMatch.WIDTH * 0.5) * side < 0
	var coming := velocity.x * side < -30.0
	var next := Plan.ATTACK
	if (own_half or coming) and rng.randf() < params.defense_priority:
		next = Plan.DEFEND
	if next != plan and _hold_left == 0:
		_changes.append(_tick)
		while not _changes.is_empty() and _changes[0] < _tick - CHANGE_WINDOW:
			_changes.remove_at(0)
		if _changes.size() > 5:
			_hold_left = HOLD_TICKS
		plan = next
	_cover = rng.randf() < params.cover_chance
	if _wrong_side(me, ball):
		# The ball is between it and its own goal: get back round it first (hopping over it, see decide).
		target_x = ball.x - side * 30.0
	elif _cover and _rival_first(sim, landing, me):
		target_x = landing - side * COVER_GAP
	elif plan == Plan.DEFEND:
		target_x = landing - side * DEFEND_GAP
	elif _blocked > 0:
		# The last shot it lined up would have hit a body: step right up to the ball to chip it instead.
		target_x = ball.x - side * 8.0
	else:
		target_x = landing - side * (VOLLEY_GAP if _volley else HEADER_GAP)
	target_x = clampf(target_x, 38.0, FootballMatch.WIDTH - 38.0)
	_blocked = maxi(_blocked - 1, 0)
	_picky = rng.randf() < params.kick_accuracy
	_bicycle = rng.randf() < params.bicycle_rate
	_volley = rng.randf() < params.volley_preference
	_willing_jump = rng.randf() < params.jump_chance * params.header_aggression
	# A careless swing at a ball that is not in reach yet.
	_careless = rng.randf() < params.mistake_chance * params.think_ticks / 60.0 and absf(ball.x - me.feet.x) < 90.0


func _move(sim: FootballMatch, me: FootballPlayer) -> int:
	var dx := target_x - me.feet.x
	if absf(dx) < 5.0:
		return 0
	if dx * side < 0 and _in_the_way(me, sim.ball):
		# Running back into a ball at body or head height would push it toward its own goal: let it pass or drop.
		return 0
	_move_budget += params.speed
	if _move_budget < 1.0:
		return 0
	_move_budget -= 1.0
	return Keys.RIGHT if dx > 0 else Keys.LEFT


func _jump(sim: FootballMatch, me: FootballPlayer) -> int:
	if _jump_wait > 0 or me.feet.y < FootballMatch.FLOOR or not _willing_jump:
		return 0
	if _wrong_side(me, _seen[0][0]):
		# A header from the wrong side of the ball would turn it toward its own goal.
		return 0
	# What it saw, carried forward to now as if nothing touched the ball since.
	var ball := _seen[0][0]
	var velocity := _seen[0][1]
	for t in range(1, _seen.size()):
		velocity = _fly(sim, ball, velocity)
		ball += velocity * FootballMatch.DT
	var rival := sim.players[1 - seat]
	var reach := CHALLENGE_REACH if _cover and absf(rival.feet.x - ball.x) < CHALLENGE_RIVAL else 24.0
	for t in range(1, 21):
		velocity = _fly(sim, ball, velocity)
		ball += velocity * FootballMatch.DT
		if t < 4:
			continue
		var over := absf(ball.x - me.feet.x) < reach and (ball.x - me.feet.x) * side >= -4.0
		var height := ball.y >= me.head().y - 60.0 and ball.y <= me.head().y + 6.0
		if over and height:
			_jump_wait = JUMP_COOLDOWN
			return Keys.JUMP
	return 0


## One tick of free flight (gravity and air), for the AI's guesses.
func _fly(sim: FootballMatch, ball: Vector2, velocity: Vector2) -> Vector2:
	if ball.y < FootballMatch.FLOOR - FootballMatch.BALL:
		velocity.y += sim.params.ball_gravity * FootballMatch.DT
	velocity *= 1.0 - sim.params.air_drag * FootballMatch.DT
	return velocity


func _strike(sim: FootballMatch, me: FootballPlayer, movement: int) -> int:
	if _careless:
		_careless = false
		_recover_left = params.recover_ticks
		return Keys.KICK
	if me.feet.y < FootballMatch.FLOOR - 8.0 and me.kick_move(sim.ball, sim.params) == &"bicycle":
		# Up in the air under a ball above its head: an overhead kick always goes toward the rival's goal.
		if not _bicycle:
			return 0
		_bicycle = false
		_recover_left = params.recover_ticks
		return Keys.KICK
	var mine := movement & (Keys.LEFT | Keys.RIGHT)
	var left := mine if seat == 0 else 0
	var right := mine if seat == 1 else 0
	var guide := sim.preview_kick(seat, left, right)
	if guide == null or guide.direction.x * side < 0.2:
		return 0
	var own_half := (sim.ball.x - FootballMatch.WIDTH * 0.5) * side < 0
	if _picky and not own_half and _waited < PATIENCE:
		# Up the pitch a careful player shoots only when the whole flight ends in the goal. A shot that would hit
		# a body sends it right up to the ball for a chip; any other shot it lets go by while it waits.
		var flight := sim.preview_kick(seat, left, right, true, 700.0, 150)
		if flight == null or flight.impact != FootballMatch.Impact.GOAL:
			_waited += 1
			if flight != null and flight.impact == FootballMatch.Impact.PLAYER:
				_blocked = 3
			return 0
	_blocked = 0
	_waited = 0
	_recover_left = params.recover_ticks
	if me.super_available and rng.randf() < params.super_rate and _set_up(sim, me):
		return Keys.SUPER
	return Keys.KICK


func _wrong_side(me: FootballPlayer, ball: Vector2) -> bool:
	return (me.feet.x - ball.x) * side > 6.0


## The rival is nearer to where the ball comes down, on the far side of it.
func _rival_first(sim: FootballMatch, landing: float, me: FootballPlayer) -> bool:
	var rival := sim.players[1 - seat]
	return absf(rival.feet.x - landing) + 12.0 < absf(me.feet.x - landing) and (rival.feet.x - landing) * side > -20.0


## Going back toward its own goal, the ball just ahead at body or head height (it waits for such a ball). A ball
## higher than the head is run under; one on the grass is hopped over (_must_hop).
func _in_the_way(me: FootballPlayer, ball: Vector2) -> bool:
	var gap := (me.feet.x - ball.x) * side
	var height := FootballMatch.FLOOR - ball.y
	return gap > -10.0 and gap < 50.0 and height > 24.0 and height < 100.0


## Running back past a ball on the grass near its feet would push it into its own goal: it jumps over it.
func _must_hop(sim: FootballMatch, me: FootballPlayer) -> bool:
	var gap := (me.feet.x - sim.ball.x) * side
	return (me.feet.y >= FootballMatch.FLOOR and _jump_wait == 0 and gap > 6.0 and gap < 40.0
			and FootballMatch.FLOOR - sim.ball.y <= 24.0 and (target_x - me.feet.x) * side < 0)


## The rival stands right in its way, with the ball beyond: the two would push each other in place while the ball lies
## there, so it goes over them, with rested legs.
func _rival_blocks(sim: FootballMatch, me: FootballPlayer) -> bool:
	var rival := sim.players[1 - seat]
	var way := signf(sim.ball.x - me.feet.x)
	var gap := (rival.feet.x - me.feet.x) * way
	return (me.feet.y >= FootballMatch.FLOOR and _jump_wait == 0 and gap > 0.0 and gap < 2.0 * FootballMatch.HEAD + 4.0
			and (sim.ball.x - rival.feet.x) * way > 0.0)


## A slow ball on the grass just in front of it: worth the Super's long wind-up.
func _set_up(sim: FootballMatch, me: FootballPlayer) -> bool:
	var ahead := (sim.ball.x - me.feet.x) * side
	return (ahead > 8.0 and ahead < 40.0 and sim.ball.y >= FootballMatch.FLOOR - FootballMatch.BALL - 3.0
			and sim.velocity.length() < 60.0)


## Where along x the AI goes for the ball, by its level of prediction.
func predict_x(sim: FootballMatch, ball: Vector2, velocity: Vector2, me: FootballPlayer) -> float:
	if params.prediction == FootballAIParams.Prediction.NONE:
		return ball.x
	var grounded := ball.y >= FootballMatch.FLOOR - FootballMatch.BALL - 1.0 and absf(velocity.y) < 1.0
	if grounded:
		var roll := velocity.x * absf(velocity.x) / (2.0 * maxf(sim.params.rolling_drag, 1.0))
		return clampf(ball.x + clampf(roll, -200.0, 200.0), FootballMatch.BALL, FootballMatch.WIDTH - FootballMatch.BALL)
	var reach := sim.params.run_speed * params.speed / 60.0
	for t in range(1, 240):
		velocity.y += sim.params.ball_gravity * FootballMatch.DT
		velocity *= 1.0 - sim.params.air_drag * FootballMatch.DT
		ball += velocity * FootballMatch.DT
		if ball.x < FootballMatch.BALL or ball.x > FootballMatch.WIDTH - FootballMatch.BALL:
			ball.x = clampf(ball.x, FootballMatch.BALL, FootballMatch.WIDTH - FootballMatch.BALL)
			velocity.x = -velocity.x * sim.params.rebound
		if (params.prediction == FootballAIParams.Prediction.INTERCEPT and ball.y >= me.head().y - 10.0
				and absf(ball.x - me.feet.x) <= reach * t + 20.0):
			return ball.x
		if ball.y >= FootballMatch.FLOOR - FootballMatch.BALL:
			return ball.x
	return ball.x
