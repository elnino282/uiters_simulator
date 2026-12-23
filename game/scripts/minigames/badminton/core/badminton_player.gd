class_name BadmintonPlayer
extends RefCounted
## One player of a badminton match (PD-074): running, jumping, the swing's phases, the slide and the stamina they
## cost. It reads one button mask a tick, like FootballPlayer; the match decides what the racket meets.

enum Action { LEFT = 1, RIGHT = 2, JUMP = 4, SWING = 8, DASH = 16 }

## The centre of the racket's reach, from the feet.
const CHEST := Vector2(0, -46)
## Where the server holds the shuttle, from the feet, facing right.
const HAND := Vector2(14, -30)
## The body a shuttle can strike: half its width and its height above the feet, from BODY_FROM up; BODY_LOW is its
## height while it gets up from a slide.
const BODY := Vector2(5, 56)
const BODY_FROM := 6.0
const BODY_LOW := 44.0
## Ticks the serving pose stays on show.
const SERVE_SHOW_TICKS := 12

var feet: Vector2
var velocity: Vector2
## +1 on the left half (facing right), -1 on the right half.
var side: int
var previous: int = 0
## The buttons that went down this tick.
var pressed: int = 0
var jump_buffer: int = 0
var swing_buffer: int = 0
## 0 when the racket is at rest, else the tick of the swing (1 is the first of the wind-up).
var swing_tick: int = 0
var swing_total: int = 0
## The swing met the shuttle.
var hit: bool = false
## The swing began out of breath: its stroke is weak and its recovery slow, whatever it has left by the contact.
var worn: bool = false
## What the swing shows (&"over" or &"under" until contact, then the shot; &"serve"; &"slide", then &"save" when the
## slide met the shuttle); the view draws it.
var move: StringName = &""
## What is left of the breath: swings, smashes and slides spend it, rest gives it back.
var stamina: float = 0.0
## Ticks since it last spent any.
var stamina_idle: int = 0
## 0 when it is not sliding, else the tick of the slide (it travels, then gets up).
var slide_tick: int = 0
var slide_total: int = 0
## The way the slide goes along the floor: +1 right, -1 left.
var slide_dir: int = 0
## The slide met the shuttle.
var saved: bool = false
## Set for the one tick on which a swing went through without meeting the shuttle, a slide began, and a slide was
## refused for want of stamina; the match tells them.
var whiffed: bool = false
var slid: bool = false
var refused: bool = false


func _init(direction: int) -> void:
	side = direction


func reset(at: Vector2) -> void:
	feet = at
	velocity = Vector2.ZERO
	jump_buffer = 0
	swing_buffer = 0
	swing_tick = 0
	swing_total = 0
	hit = false
	worn = false
	move = &""
	slide_tick = 0
	slide_total = 0
	slide_dir = 0
	saved = false
	whiffed = false
	slid = false
	refused = false


func chest() -> Vector2:
	return feet + CHEST


func hand() -> Vector2:
	return feet + Vector2(HAND.x * side, HAND.y)


func airborne() -> bool:
	return feet.y < BadmintonMatch.FLOOR - 6.0


## The racket can meet the shuttle on this tick.
func can_strike(params: BadmintonParams) -> bool:
	return not hit and swing_tick > params.windup_ticks and swing_tick <= params.windup_ticks + params.active_ticks


## Its racket is on the way to the shuttle (from the wind-up to the end of the window) or it is sliding for it: what
## reaches it now meets the racket, or slips by, instead of its body.
func guarded(params: BadmintonParams) -> bool:
	return sliding(params) or (not hit and swing_tick > 0 and swing_tick <= params.windup_ticks + params.active_ticks)


## A shuttle at `at` touches its body (upright, or low while it gets up from a slide).
func body_at(at: Vector2) -> bool:
	var up := feet.y - at.y
	return absf(at.x - feet.x) <= BODY.x and up >= BODY_FROM and up <= (BODY_LOW if slide_tick > 0 else BODY.y)


## It is travelling along the floor in a slide (the part that can save a shuttle).
func sliding(params: BadmintonParams) -> bool:
	return slide_tick > 0 and slide_tick <= params.slide_ticks


## Out of breath: weaker strokes, a slower racket, no slide.
func tired(params: BadmintonParams) -> bool:
	return stamina < params.tired_below


func spend(amount: float) -> void:
	stamina = maxf(stamina - amount, 0.0)
	stamina_idle = 0


## One tick between `low` and `high` along the floor. `may_swing` is false while a serve is waiting.
func step(keys: int, params: BadmintonParams, low: float, high: float, may_swing: bool) -> void:
	pressed = keys & ~previous
	previous = keys
	whiffed = false
	slid = false
	refused = false
	var axis := int(bool(keys & Action.RIGHT)) - int(bool(keys & Action.LEFT))
	var on_floor := feet.y >= BadmintonMatch.FLOOR
	if pressed & Action.DASH and may_swing and on_floor and swing_tick == 0 and slide_tick == 0:
		if stamina >= params.slide_cost:
			spend(params.slide_cost)
			slide_tick = 1
			slide_total = params.slide_ticks + params.slide_recover_ticks
			slide_dir = axis if axis != 0 else side
			saved = false
			slid = true
			move = &"slide"
			swing_buffer = 0
			jump_buffer = 0
		else:
			refused = true
	# The tick of the slide counts first: what it says holds for the run, the save and the pose alike.
	var on_slide := slide_tick > 0
	if on_slide and not slid:
		slide_tick += 1
		if slide_tick > slide_total:
			slide_tick = 0
			saved = false
			move = &""
	if sliding(params):
		velocity.x = slide_dir * params.slide_speed
	else:
		var target := axis * params.run_speed * (params.slide_run_share if on_slide else 1.0)
		# Stopping and turning round bite harder than setting off; a slide glides out.
		var braking := not on_slide and (target == 0.0 or target * velocity.x < 0.0)
		velocity.x = move_toward(velocity.x, target, params.run_brake if braking else params.run_accel)
	if not on_slide:
		_step_swing(params, on_floor, may_swing)
	stamina_idle += 1
	if stamina_idle >= params.stamina_delay_ticks:
		stamina = minf(stamina + params.stamina_per_second * BadmintonFlight.DT, params.stamina_max)
	velocity.y += params.player_gravity * BadmintonFlight.DT
	feet = BadmintonFlight.moved(feet, velocity * BadmintonFlight.DT)
	feet.x = clampf(feet.x, low, high)
	if feet.y >= BadmintonMatch.FLOOR:
		feet.y = BadmintonMatch.FLOOR
		velocity.y = 0.0


## The jump and the swing of a player who is not sliding.
func _step_swing(params: BadmintonParams, on_floor: bool, may_swing: bool) -> void:
	if pressed & Action.JUMP:
		jump_buffer = params.jump_buffer_ticks
	if jump_buffer > 0:
		jump_buffer -= 1
		if on_floor:
			velocity.y = -params.jump_speed
			jump_buffer = 0
	if pressed & Action.SWING:
		swing_buffer = params.swing_buffer_ticks
	if swing_tick > 0:
		swing_tick += 1
		if not hit and swing_tick == params.windup_ticks + params.active_ticks + 1:
			# Through the air: it costs more breath and the racket takes longer to come back.
			whiffed = true
			spend(params.whiff_cost)
			swing_total += params.whiff_recover_ticks
		if swing_tick > swing_total:
			swing_tick = 0
			hit = false
			move = &""
	if swing_tick == 0 and swing_buffer > 0 and may_swing and stamina < params.swing_cost:
		# No breath left to lift the racket.
		swing_buffer = 0
		refused = true
	if swing_tick == 0 and swing_buffer > 0 and may_swing:
		swing_buffer = 0
		swing_tick = 1
		swing_total = params.windup_ticks + params.active_ticks + params.recover_ticks
		worn = tired(params)
		if worn:
			swing_total += params.tired_recover_ticks
		spend(params.swing_cost)
		move = &"over"
	swing_buffer = maxi(swing_buffer - 1, 0)


## The swing met the shuttle with `shot`.
func connect_shot(shot: StringName) -> void:
	hit = true
	move = shot


## The slide met the shuttle.
func connect_save() -> void:
	saved = true
	move = &"save"


## Shows the serving pose for a moment.
func show_serve() -> void:
	hit = true
	move = &"serve"
	swing_tick = 1
	swing_total = SERVE_SHOW_TICKS
	swing_buffer = 0


func copy_state_from(source: BadmintonPlayer) -> void:
	feet = source.feet
	velocity = source.velocity
	previous = source.previous
	pressed = source.pressed
	jump_buffer = source.jump_buffer
	swing_buffer = source.swing_buffer
	swing_tick = source.swing_tick
	swing_total = source.swing_total
	hit = source.hit
	worn = source.worn
	move = source.move
	stamina = source.stamina
	stamina_idle = source.stamina_idle
	slide_tick = source.slide_tick
	slide_total = source.slide_total
	slide_dir = source.slide_dir
	saved = source.saved
	whiffed = source.whiffed
	slid = source.slid
	refused = source.refused


## The whole state, bit for bit, for a snapshot (PD-101).
func write(buffer: StreamPeerBuffer) -> void:
	for value: Vector2 in [feet, velocity]:
		buffer.put_float(value.x)
		buffer.put_float(value.y)
	for value: int in [previous, pressed, jump_buffer, swing_buffer, swing_tick, swing_total, slide_tick, slide_total,
			slide_dir + 1, stamina_idle]:
		buffer.put_16(value)
	buffer.put_u8(int(hit) | int(worn) << 1 | int(saved) << 2 | int(whiffed) << 3 | int(slid) << 4 | int(refused) << 5)
	buffer.put_double(stamina)
	buffer.put_utf8_string(String(move))


func read(buffer: StreamPeerBuffer) -> void:
	feet = Vector2(buffer.get_float(), buffer.get_float())
	velocity = Vector2(buffer.get_float(), buffer.get_float())
	previous = buffer.get_16()
	pressed = buffer.get_16()
	jump_buffer = buffer.get_16()
	swing_buffer = buffer.get_16()
	swing_tick = buffer.get_16()
	swing_total = buffer.get_16()
	slide_tick = buffer.get_16()
	slide_total = buffer.get_16()
	slide_dir = buffer.get_16() - 1
	stamina_idle = buffer.get_16()
	var flags := buffer.get_u8()
	hit = bool(flags & 1)
	worn = bool(flags & 2)
	saved = bool(flags & 4)
	whiffed = bool(flags & 8)
	slid = bool(flags & 16)
	refused = bool(flags & 32)
	stamina = buffer.get_double()
	move = StringName(buffer.get_utf8_string())
