class_name BadmintonMatch
extends RefCounted
## A badminton match of two seats (PD-074). A tick consumes exactly one button mask per seat; there is no clock, RNG
## or presentation here. Seat 0 plays the left half and faces right, seat 1 the right half. One swing button: where
## the shuttle is around the chest when the racket meets it decides the shot (the tangent of the racket's arc plus a
## forward-and-up bias; a shuttle below the chest is lifted), holding toward the net makes it a touch that dies just past
## the net, and holding away from it a high clear to the back. Rally-point scoring, the winner of a point serves, and the floor has lines: a shuttle that
## comes down past the far line is out. The net is a real one: mesh from the tape down to NET_DEPTH and open below, so
## a shuttle that goes under it is a fault; and a serve is struck standing still inside the service court and must
## reach the far service line. A shuttle that touches a player who has no racket on the way to it falls dead there: that
## player's fault. Players stop short of the net and rackets never cross it, so neither can touch it. Within a tick
## things happen in the order the shuttle meets them along its flight: a racket, a body, the net, the floor; on the same
## instant the floor comes first.

enum Phase { COUNTDOWN, SERVE, RALLY, POINT, FINISHED }
## How the racket met the shuttle: jammed against the body (pressed late), on the tip (pressed early), on the strings,
## or on the sweet band.
enum Grade { LATE, EARLY, GOOD, PERFECT }

## &"swing", &"serve", &"hit", &"net", &"tape", &"under", &"floor", &"point", &"match"; &"whiff" (a swing through the
## air), &"body" (the shuttle touched the seat's player), &"slide" (a slide begins), &"tired" (out of breath, or a slide
## refused for want of it) and &"forfeit" (the seat gave the match up; &"match" follows). They are told within step(), so `ticks` is their tick. The fields below
## say the rest.
signal event(kind: StringName, seat: int)

const PARAMS: BadmintonParams = preload("res://data/minigames/badminton/match.tres")
const Keys = BadmintonPlayer.Action
const WIDTH := 640.0
const FLOOR := 316.0
const NET_X := 320.0
const NET_TOP := 246.0
## The mesh hangs this far down from the tape (0.76 m of a 1.55 m net); below it the net is open.
const NET_DEPTH := 34.0
## The short service lines, this far from the net (1.98 m of a 13.40 m court).
const SERVICE_LINE := 76.0
## The back lines of the two halves.
const LINE_LEFT := 64.0
const LINE_RIGHT := 576.0
## How close to the net and to the screen's edge a player may stand, and where it waits for a serve.
const NET_GAP := 24.0
const EDGE := 28.0
const HOME := 170.0
const DT := BadmintonFlight.DT
## The stretch of a tick's flight is tested against rackets and bodies at least every SAMPLE_STEP px, and at SAMPLES
## points or more.
const SAMPLE_STEP := 4.0
const SAMPLES := 4
## A shuttle further than this from a chest all through a tick meets neither its racket nor its body (px).
const NEAR := 110.0
## A stroke turned upward to clear the tape turns by this much at a time (degrees), then back to within an eighth.
const TURN := 6.0
## A stroke gains `clear_power` as its rise goes from CLEAR_FROM to CLEAR_FULL of its way forward; one that rises more
## than CLEAR_RISE of it is a clear.
const CLEAR_FROM := 0.2
const CLEAR_FULL := 0.7
const CLEAR_RISE := 0.5
## The most a placed stroke, and a touch, is struck upward to clear the tape from right under it (px/s).
const STEEPEST := 2400.0
const TOUCH_STEEPEST := 950.0
## Struck at least this high above the floor and downward, by this much of its way forward or more, it is a smash.
const SMASH_HEIGHT := 84.0
const SMASH_FALL := 0.12
## A touch from below the chest this close to the net is a net shot.
const NET_PLAY := 110.0
## A slide still saves a shuttle this far behind the chest (px).
const SLIDE_BEHIND := 10.0
## A swing that met nothing was late when the shuttle was in the racket's reach at most this many ticks before it ended,
## and early when the shuttle will be there within this many ticks.
const LATE_TICKS := 18
const EARLY_TICKS := 40
const STAT_KEYS: Array[StringName] = [&"hits", &"perfects", &"smashes", &"perfect_smashes", &"saves", &"winners",
		&"errors", &"swings", &"whiffs", &"slides", &"tired"]

var params: BadmintonParams
var players: Array[BadmintonPlayer] = []
var shuttle: Vector2
var velocity: Vector2
var score := PackedInt32Array([0, 0])
var phase := Phase.SERVE
var server: int = 0
## Who struck the shuttle last (-1: nobody yet); it cannot strike it twice in a row.
var last_hitter: int = -1
var rally_hits: int = 0
var longest_rally: int = 0
## The shuttle met the net in this rally.
var net_touched: bool = false
## The shuttle went under the net: the rally is dead and nobody may strike it.
var under_net: bool = false
## The seat whose player the shuttle touched, or -1: the rally is dead too.
var touched_body: int = -1
## For a copy played ahead of the server (BadmintonMatchClient): a shuttle that comes down rests on the floor
## (`grounded`) and nobody has a point yet, while the players play on. Neither is part of a snapshot.
var await_verdict: bool = false
var grounded: bool = false
## In such a copy, the seat whose newest keys are not here yet, or -1: whether it struck or was touched is not known, so
## the shuttle is not stopped on its body before the server says so. Not part of a snapshot either.
var unseen_seat: int = -1
## The serve has not been struck back yet.
var serve_live: bool = false
var countdown_left: int = 0
var point_left: int = 0
var serve_ticks: int = 0
var ticks: int = 0
## The last stroke: &"serve", &"smash", &"jump_smash", &"clear", &"drive", &"drop", &"net_shot", &"lift" or &"save", its
## grade, where the racket met the shuttle and how fast it left (px/s; not part of a snapshot).
var last_shot: StringName = &""
var last_grade := Grade.GOOD
var hit_at: Vector2
var hit_speed: float = 0.0
## The last point: who won it, why (&"in", &"out", &"net", &"short", &"under": it went under the net, &"fault": the
## serve fell before the service line, &"body": it touched the loser) and where the shuttle came down.
var point_winner: int = -1
var point_reason: StringName = &""
var landed_at: Vector2
var winner: int = -1
## Why the last swing met nothing: &"early", &"late", &"reach" (the shuttle never comes near enough), &"miss" (no
## telling), or &"" when there was nothing to meet. The view shows it.
var whiff_why: StringName = &""
## Per seat: ticks since the shuttle was last where its racket could meet it.
var reach_ago := PackedInt32Array([1000, 1000])
## Per seat: the count of each of STAT_KEYS.
var stats: Array[Dictionary] = []


func _init(tuning: BadmintonParams = PARAMS, first_server: int = 0, countdown: bool = false) -> void:
	params = tuning
	for side: int in [1, -1]:
		var player := BadmintonPlayer.new(side)
		player.stamina = params.stamina_max
		players.append(player)
		var counts := {}
		for key in STAT_KEYS:
			counts[key] = 0
		stats.append(counts)
	server = first_server
	_set_up_point()
	if countdown and params.countdown_ticks > 0:
		phase = Phase.COUNTDOWN
		countdown_left = params.countdown_ticks


func _set_up_point() -> void:
	players[0].reset(Vector2(HOME, FLOOR))
	players[1].reset(Vector2(WIDTH - HOME, FLOOR))
	velocity = Vector2.ZERO
	last_hitter = -1
	rally_hits = 0
	net_touched = false
	under_net = false
	touched_body = -1
	grounded = false
	serve_live = false
	serve_ticks = 0
	reach_ago = PackedInt32Array([1000, 1000])
	phase = Phase.SERVE
	shuttle = BadmintonFlight.snap(players[server].hand())


## Puts the shuttle in play at `at` with `speed`, as if `hitter` had just struck it (drills and tests).
func put_in_play(at: Vector2, speed: Vector2, hitter: int = -1) -> void:
	shuttle = BadmintonFlight.snap(at)
	velocity = BadmintonFlight.snap(speed)
	last_hitter = hitter
	net_touched = false
	under_net = false
	touched_body = -1
	grounded = false
	serve_live = false
	phase = Phase.RALLY


func step(left_keys: int, right_keys: int) -> void:
	if phase == Phase.FINISHED:
		return
	ticks += 1
	var keys := PackedInt32Array([left_keys, right_keys])
	if phase == Phase.COUNTDOWN:
		# The 3-2-1: nobody moves. Held keys do not fire on the first live tick.
		for seat in 2:
			players[seat].previous = keys[seat]
		countdown_left -= 1
		if countdown_left <= 0:
			phase = Phase.SERVE
		return
	if phase == Phase.POINT:
		# Between points the players only come down from a jump and finish their swing.
		for seat in 2:
			_step_player(seat, 0, false, NET_GAP)
			players[seat].previous = keys[seat]
		point_left -= 1
		if point_left <= 0:
			_set_up_point()
		return
	var serving := phase == Phase.SERVE
	for seat in 2:
		# A serve is struck standing still, and the receiver waits behind its service line.
		var held := keys[seat] & Keys.SWING if serving and seat == server else keys[seat]
		_step_player(seat, held, not serving, SERVICE_LINE if serving else NET_GAP)
		if players[seat].swing_tick == 1 and not players[seat].hit:
			players[seat].move = &"under" if shuttle.y > players[seat].chest().y else &"over"
			stats[seat][&"swings"] += 1
			event.emit(&"swing", seat)
	if serving:
		_step_serve(keys[server])
		# What the server holds besides the swing must not fire once the shuttle is on its way.
		players[server].previous = keys[server]
	else:
		_step_rally()


## One tick of a player, kept `gap` from the net; tells its whiff, its slide and its running out of breath.
func _step_player(seat: int, keys: int, may_swing: bool, gap: float) -> void:
	var p := players[seat]
	var was_tired := p.tired(params)
	if seat == 0:
		p.step(keys, params, EDGE, NET_X - gap, may_swing)
	else:
		p.step(keys, params, NET_X + gap, WIDTH - EDGE, may_swing)
	if p.whiffed:
		stats[seat][&"whiffs"] += 1
		whiff_why = _why_missed(seat)
		event.emit(&"whiff", seat)
	if p.slid:
		stats[seat][&"slides"] += 1
		event.emit(&"slide", seat)
	if not _tell_tired(seat, was_tired) and p.refused:
		event.emit(&"tired", seat)


## Tells that `seat` has run out of breath, if it has and had not before.
func _tell_tired(seat: int, was_tired: bool) -> bool:
	if was_tired or not players[seat].tired(params):
		return false
	stats[seat][&"tired"] += 1
	event.emit(&"tired", seat)
	return true


## The rally is lost already, though the shuttle is not down yet: nobody may strike it.
func is_dead() -> bool:
	return under_net or touched_body >= 0


## What to say of `seat`'s swing that met nothing.
func _why_missed(seat: int) -> StringName:
	if phase != Phase.RALLY or is_dead() or grounded or last_hitter == seat:
		return &""
	if reach_ago[seat] <= LATE_TICKS:
		return &"late"
	var flight := forecast(EARLY_TICKS)
	for at: Vector2 in flight.points:
		if in_reach(seat, at):
			return &"early"
	if flight.dead:
		return &""
	return &"reach" if (shuttle.x - NET_X) * players[seat].side < 0.0 else &"miss"


func _step_serve(keys: int) -> void:
	var p := players[server]
	shuttle = BadmintonFlight.snap(p.hand())
	serve_ticks += 1
	if p.pressed & Keys.SWING:
		var toward := Keys.RIGHT if p.side > 0 else Keys.LEFT
		_serve(bool(keys & toward))
	elif serve_ticks >= params.serve_timeout_ticks:
		_serve(false)


## The serve: high to the back of the far half, or short just past the net when the server holds toward it.
func _serve(short: bool) -> void:
	if short:
		_send(NET_X + params.serve_short, params.serve_short_speed)
	else:
		_send(LINE_RIGHT - params.serve_deep, params.serve_high_speed)


## The server sends a high shuttle down at `target_x`, anywhere on the far half (the drill; not bound by the service line).
func feed(target_x: float) -> void:
	_send(_to_left(server, Vector2(target_x, FLOOR)).x, params.serve_high_speed)
	serve_live = false


## The server puts the shuttle in play, upward at `rise`, to come down at `target` (in the left player's frame).
func _send(target: float, rise: float) -> void:
	var p := players[server]
	var speed := _placed(_to_left(server, shuttle), target, rise, params.net_clearance)
	velocity = BadmintonFlight.snap(Vector2(speed.x * p.side, speed.y))
	hit_speed = velocity.length()
	last_hitter = server
	serve_live = true
	rally_hits = 1
	last_shot = &"serve"
	last_grade = Grade.GOOD
	hit_at = shuttle
	phase = Phase.RALLY
	p.show_serve()
	event.emit(&"serve", server)


func _step_rally() -> void:
	if grounded:
		return
	var from := shuttle
	var next := BadmintonFlight.tick(shuttle, velocity, params)
	var to := next[0]
	var down := to.y >= FLOOR
	if down:
		to = _floor_point(from, to)
	velocity = next[1]
	var start := from
	var row := _net_row(from, to)
	if row != INF:
		# The stretch before the net, then what the net does, then the stretch past it.
		start = Vector2(NET_X, row)
		if _meet_players(from, start, false):
			return
		shuttle = to
		if _meet_net(from, row):
			return
	if _meet_players(start, to, down):
		return
	shuttle = to
	for seat in 2:
		reach_ago[seat] = 0 if last_hitter != seat and in_reach(seat, shuttle) else reach_ago[seat] + 1
	if down:
		velocity = Vector2.ZERO
		if await_verdict:
			grounded = true
		else:
			_award(from.x)


## Where a tick's flight that ends below the floor comes down on it.
static func _floor_point(from: Vector2, to: Vector2) -> Vector2:
	var share := 1.0 if to.y <= from.y else clampf((FLOOR - from.y) / (to.y - from.y), 0.0, 1.0)
	return BadmintonFlight.moved(Vector2(from.x, FLOOR), Vector2((to.x - from.x) * share, 0.0))


## The row at which a stretch of flight meets the net's line, or INF. Ending on the line meets it, starting on it does
## not (it was met on the way there), and neither does coming down right under it.
static func _net_row(from: Vector2, to: Vector2) -> float:
	var side := signf(from.x - NET_X)
	if side == 0.0 or signf(to.x - NET_X) == side or (to.x == NET_X and to.y >= FLOOR):
		return INF
	return lerpf(from.y, to.y, (NET_X - from.x) / (to.x - from.x))


## The shuttle meets a racket or a body somewhere between `from` and `to`: a swing in its window, a slide that comes
## under a low shuttle ahead of it, or a player with neither on the way (BadmintonPlayer.guarded), whom it touches. With
## `down`, `to` is on the floor: too late there.
func _meet_players(from: Vector2, to: Vector2, down: bool) -> bool:
	if is_dead():
		return false
	var count := maxi(ceili(maxf(absf(to.x - from.x), absf(to.y - from.y)) / SAMPLE_STEP), SAMPLES)
	for seat in 2:
		if seat == last_hitter:
			continue
		var p := players[seat]
		var chest := p.chest()
		if minf(from.x, to.x) - chest.x > NEAR or chest.x - maxf(from.x, to.x) > NEAR or chest.y - maxf(from.y, to.y) > NEAR:
			continue
		var slide := p.sliding(params) and not p.saved
		var racket := slide or p.can_strike(params)
		var guarded := p.guarded(params)
		if not racket and guarded:
			continue
		# From where the shuttle is: a racket that comes round this tick meets one already inside its ring.
		for i in range(0, count if down else count + 1):
			# On the grid, so both seats work from the same numbers and mirrored play stays mirrored.
			var at := BadmintonFlight.moved(from, (to - from) * (float(i) / count))
			if (at.x - NET_X) * p.side >= 0.0:
				continue
			if not guarded:
				if seat != unseen_seat and p.body_at(at):
					_touch_body(seat, at)
					return true
				continue
			var rel := Vector2((at.x - chest.x) * p.side, at.y - chest.y)
			if slide:
				if rel.y > 0.0 and rel.length() <= params.slide_reach and (at.x - chest.x) * p.slide_dir > -SLIDE_BEHIND:
					_hit(seat, at, rel, true)
					return true
			elif _in_ring(rel):
				_hit(seat, at, rel, false)
				return true
	return false


## The shuttle touches `seat`'s player at `at`: it drops off the body, and the rally is dead.
func _touch_body(seat: int, at: Vector2) -> void:
	touched_body = seat
	shuttle = BadmintonFlight.snap(at)
	velocity = BadmintonFlight.snap(Vector2(-velocity.x * params.net_rebound, velocity.y * params.net_fall))
	event.emit(&"body", seat)


## Where a racket meets the shuttle (`rel` from the chest, facing right).
func _in_ring(rel: Vector2) -> bool:
	var reach := rel.length()
	return reach >= params.reach_min and reach <= params.reach_max and not _behind(rel)


## The racket of `seat` could meet a shuttle at `at` from where it stands.
func in_reach(seat: int, at: Vector2) -> bool:
	var p := players[seat]
	var chest := p.chest()
	return (at.x - NET_X) * p.side < 0.0 and _in_ring(Vector2((at.x - chest.x) * p.side, at.y - chest.y))


## In the wedge behind the back, where no racket reaches (`rel` from the chest, facing right).
func _behind(rel: Vector2) -> bool:
	var half := params.back_wedge_deg
	if rel.y < 0.0 and rel.length() < params.late_max:
		half = params.back_wedge_near_deg
	return rel.x < 0.0 and absf(rel.y) < -rel.x * tan(deg_to_rad(half))


func _hit(seat: int, at: Vector2, rel: Vector2, save: bool) -> void:
	var p := players[seat]
	var reach := rel.length()
	var grade := Grade.GOOD
	if not save:
		if reach < params.late_max:
			grade = Grade.LATE
		elif reach > params.sweet_max:
			grade = Grade.EARLY
		elif reach >= params.sweet_min:
			grade = Grade.PERFECT
	var under := save or rel.y > 0.0
	var in_air := p.airborne()
	var left := _to_left(seat, at)
	var held := p.previous & (Keys.LEFT | Keys.RIGHT)
	var toward := Keys.RIGHT if p.side > 0 else Keys.LEFT
	var aimed := params.touch_enabled and not save and not in_air and (held == Keys.LEFT or held == Keys.RIGHT)
	var touch := aimed and held == toward
	var deep := aimed and held != toward and not under
	# Facing right: the racket's arc turns clockwise over the top, so a shuttle in front is struck down and one
	# behind the head up.
	var speed := Vector2(params.lift_speed.x, -params.lift_speed.y)
	if deep:
		speed = Vector2(params.clear_speed.x, -params.clear_speed.y)
	elif not under:
		speed = Vector2(-rel.y, rel.x) / reach * params.hit_speed + Vector2(params.hit_forward, -params.hit_up)
		speed *= lerpf(1.0, params.clear_power, clampf((-speed.y / speed.x - CLEAR_FROM) / (CLEAR_FULL - CLEAR_FROM), 0.0, 1.0))
	var smashed := last_shot == &"smash" or last_shot == &"jump_smash"
	var was_tired := p.tired(params)
	if touch:
		speed = _touch(left, under, grade)
	elif under and smashed and grade != Grade.PERFECT and grade != Grade.LATE:
		speed = _placed(left, NET_X + params.block_depth, params.block_rise, params.net_clearance)
	else:
		var power := 1.0
		if save:
			power = params.save_power
		elif grade == Grade.PERFECT:
			power = params.perfect_power
		elif grade == Grade.LATE:
			power = params.late_power
		# A swing is tired or not from its start, a save from the moment it is made.
		var worn := was_tired if save else p.worn
		if in_air and speed.y > 0.0:
			if not worn:
				power *= params.jump_smash_power
			p.spend(params.smash_cost)
		if worn:
			power *= params.tired_power
		speed *= power
		if grade != Grade.LATE:
			speed = _assisted(left, speed, grade != Grade.EARLY or params.early_depth_assist)
		elif not under and rel.x >= 0.0:
			# Jammed in front of the face: the arc sends it flat or down. Weak as it is, it is turned up to clear the
			# tape where it has the length to, or every late swing at a flat drive near the net would die in it.
			var raised := _raised(left, speed)
			speed = raised if raised != Vector2.ZERO else speed
	var land := BadmintonFlight.landing(left, speed, params, FLOOR)
	last_shot = _classify(left, speed, land.x, under, save, in_air, touch)
	last_grade = grade
	hit_at = BadmintonFlight.snap(at)
	shuttle = hit_at
	velocity = BadmintonFlight.snap(Vector2(speed.x * p.side, speed.y))
	hit_speed = velocity.length()
	last_hitter = seat
	serve_live = false
	reach_ago = PackedInt32Array([1000, 1000])
	rally_hits += 1
	if save:
		p.connect_save()
	else:
		p.connect_shot(last_shot)
	var counts := stats[seat]
	counts[&"hits"] += 1
	var smash := last_shot == &"smash" or last_shot == &"jump_smash"
	if grade == Grade.PERFECT:
		counts[&"perfects"] += 1
	if smash:
		counts[&"smashes"] += 1
		if grade == Grade.PERFECT:
			counts[&"perfect_smashes"] += 1
	if save:
		counts[&"saves"] += 1
	event.emit(&"hit", seat)
	_tell_tired(seat, was_tired)


## The name of a stroke, from where it was struck and where it goes (in the left player's frame).
func _classify(at: Vector2, speed: Vector2, land_x: float, under: bool, save: bool, in_air: bool, touch: bool) -> StringName:
	if save:
		return &"save"
	if touch:
		return &"net_shot" if under and NET_X - at.x <= NET_PLAY else &"drop"
	if under:
		return &"lift"
	if speed.y > speed.x * SMASH_FALL and FLOOR - at.y >= SMASH_HEIGHT:
		return &"jump_smash" if in_air else &"smash"
	if land_x > NET_X and land_x - NET_X <= 110.0:
		return &"drop"
	if -speed.y > speed.x * CLEAR_RISE:
		return &"clear"
	return &"drive"


## A touch from the left half: placed just past the net by its grade; a Late one is too soft to be placed.
func _touch(at: Vector2, under: bool, grade: Grade) -> Vector2:
	var past := params.touch_good
	if grade == Grade.PERFECT:
		past = params.touch_perfect
	elif grade == Grade.EARLY:
		past = params.touch_early
	var rise := params.touch_under_rise if under else params.touch_over_rise
	if grade == Grade.LATE:
		return _aimed(at, NET_X + past, rise) * params.late_power
	return _placed(at, NET_X + past, rise, params.touch_clearance, TOUCH_STEEPEST)


## The speed that brings a shuttle leaving `at` upward at `rise` down at `target_x` (no net in the way): the sideways
## speed is found by trying, as the drag ties it to the rise.
func _aimed(at: Vector2, target_x: float, rise: float) -> Vector2:
	var low := Vector2(0.0, at.x - target_x)
	var guess := maxf((target_x - at.x) * 1.8, 1.0)
	for i in 8:
		var miss := BadmintonFlight.trace(at, Vector2(guess, -rise), params, FLOOR).x - target_x
		if absf(miss) < 0.5:
			break
		var slope := maxf((miss - low.y) / (guess - low.x), 0.001) if guess != low.x else 0.1
		low = Vector2(guess, miss)
		guess = clampf(guess - miss / slope, 1.0, 9000.0)
	return Vector2(guess, -rise)


## The same, started steeper until it clears the tape by `clearance`, up to `steepest`. So low and close to the net that
## no such flight to the target clears it, it goes as far past the net as one that does.
func _placed(at: Vector2, target_x: float, rise: float, clearance: float, steepest: float = STEEPEST) -> Vector2:
	var limit := NET_TOP - clearance
	var speed := _aimed(at, target_x, rise)
	for i in 12:
		var short := BadmintonFlight.trace(at, speed, params, FLOOR, NET_X).z - limit
		if short <= 0.0:
			return speed
		if rise >= steepest:
			break
		# As much more rise as lifts the top of the flight by what is missing, or a good step when it fell before the net.
		rise = minf(sqrt(rise * rise + 2.6 * params.shuttle_gravity * minf(short, 60.0)) + 6.0, steepest)
		speed = _aimed(at, target_x, rise)
	var low := 0.0
	var high := speed.x
	for i in 10:
		var middle := (low + high) * 0.5
		var row := BadmintonFlight.trace(at, Vector2(middle, -rise), params, FLOOR, NET_X).z
		if row <= limit:
			speed = Vector2(middle, -rise)
		if row <= limit or row == INF:
			low = middle
		else:
			high = middle
	return speed


## A stroke from the left half raised until it clears the tape (one that cannot is lifted instead) and, with
## `depth`, softened until it lands inside the far line.
func _assisted(at: Vector2, speed: Vector2, depth: bool) -> Vector2:
	var far := LINE_RIGHT - params.depth_margin
	for attempt in 3:
		var flown := BadmintonFlight.trace(at, speed, params, FLOOR, NET_X)
		if flown.z > NET_TOP - params.net_clearance:
			speed = _raised(at, speed)
			if speed == Vector2.ZERO:
				speed = Vector2(params.lift_speed.x, -params.lift_speed.y) * params.save_power
			flown = BadmintonFlight.trace(at, speed, params, FLOOR, NET_X)
		if not depth or flown.x <= far:
			break
		speed = _softened(at, speed, far)
	if BadmintonFlight.trace(at, speed, params, FLOOR, NET_X).z > NET_TOP - params.net_clearance:
		# Low and close to the net neither turning it up nor softening it brings it over: it goes up steeper instead.
		speed = _placed(at, far, -speed.y, params.net_clearance)
	return speed


## A stroke from the left half turned upward until it clears the tape; Vector2.ZERO when it cannot (too weak, too far
## back).
func _raised(at: Vector2, speed: Vector2) -> Vector2:
	var row := NET_TOP - params.net_clearance
	var turned := speed
	for i in 14:
		if BadmintonFlight.trace(at, turned, params, FLOOR, NET_X).z <= row:
			# It cleared somewhere within the last turn: no more than it needs.
			var back := deg_to_rad(TURN * 0.5) if i > 0 else 0.0
			var best := turned
			for step in 3 if i > 0 else 0:
				turned = turned.rotated(back)
				if BadmintonFlight.trace(at, turned, params, FLOOR, NET_X).z <= row:
					best = turned
					back = absf(back) * 0.5
				else:
					back = -absf(back) * 0.5
			return best
		if -turned.y > turned.x * 3.0:
			break
		turned = turned.rotated(deg_to_rad(-TURN))
	return Vector2.ZERO


## A stroke from the left half struck as much softer as brings it down at `far`.
func _softened(at: Vector2, speed: Vector2, far: float) -> Vector2:
	var low := 0.1
	var high := 1.0
	for i in 8:
		var middle := (low + high) * 0.5
		if BadmintonFlight.trace(at, speed * middle, params, FLOOR).x > far:
			high = middle
		else:
			low = middle
	return speed * low


## The shuttle, coming from `from`, crosses the net's line at `row`: under the mesh (a fault, it flies on), into it
## (true), over the tape, or clear.
func _meet_net(from: Vector2, row: float) -> bool:
	if row > NET_TOP + NET_DEPTH:
		if not is_dead():
			under_net = true
			event.emit(&"under", last_hitter)
		return false
	if row >= NET_TOP:
		shuttle = _off_mesh(from, row)
		velocity = _off_net(velocity)
		net_touched = true
		event.emit(&"net", last_hitter)
		return true
	if row >= NET_TOP - params.tape_height:
		velocity = BadmintonFlight.snap(velocity * params.tape_keep)
		event.emit(&"tape", last_hitter)
	return false


## What the mesh leaves of a shuttle's speed: it drops down the net.
func _off_net(speed: Vector2) -> Vector2:
	return BadmintonFlight.snap(Vector2(-speed.x * params.net_rebound, speed.y * params.net_fall))


## Where a shuttle coming from `from` is after the mesh stopped it at `row`.
static func _off_mesh(from: Vector2, row: float) -> Vector2:
	return BadmintonFlight.snap(Vector2(NET_X - 1.0 if from.x < NET_X else NET_X + 1.0, minf(row, FLOOR - 1.0)))


## The flight from here if nobody strikes the shuttle, with the net and the floor in its way: {points: its place on each
## of the next ticks (at most `limit`; the last is on the floor when it gets there), dead: the mesh stops it, it goes
## under the net or it touched a player, now or on the way}. The players themselves are not in its way.
func forecast(limit: int = 600) -> Dictionary:
	var points := PackedVector2Array()
	var dead := is_dead() or net_touched
	var at := shuttle
	var speed := velocity
	for t in limit:
		var next := BadmintonFlight.tick(at, speed, params)
		var to := next[0]
		speed = next[1]
		var down := to.y >= FLOOR
		if down:
			to = _floor_point(at, to)
		var row := _net_row(at, to)
		if row != INF:
			if row > NET_TOP + NET_DEPTH:
				dead = true
			elif row >= NET_TOP:
				dead = true
				down = false
				to = _off_mesh(at, row)
				speed = _off_net(speed)
			elif row >= NET_TOP - params.tape_height:
				speed = BadmintonFlight.snap(speed * params.tape_keep)
		at = to
		points.append(at)
		if down:
			break
	return {"points": points, "dead": dead}


## The shuttle is down: inside a half the other seat wins the point; outside, the seat that did not strike it last.
## One that touched a player is that player's fault; one that went under the net, or a serve that fell before the far
## service line, is the striker's.
## Right under the net it counts for the half it came from (`from_x`), or for its striker's when it fell straight down.
func _award(from_x: float) -> void:
	var half := 0 if shuttle.x < NET_X else 1
	if shuttle.x == NET_X:
		half = (0 if from_x < NET_X else 1) if from_x != NET_X else (last_hitter if last_hitter >= 0 else server)
	landed_at = shuttle
	var short_serve := serve_live and half != last_hitter and absf(shuttle.x - NET_X) < SERVICE_LINE
	if touched_body >= 0:
		point_winner = 1 - touched_body
		point_reason = &"body"
	elif last_hitter >= 0 and (under_net or short_serve):
		point_winner = 1 - last_hitter
		point_reason = &"under" if under_net else &"fault"
	elif shuttle.x >= LINE_LEFT and shuttle.x <= LINE_RIGHT:
		point_winner = 1 - half
		point_reason = &"in" if last_hitter == point_winner else (&"net" if net_touched else &"short")
	else:
		point_winner = 1 - last_hitter if last_hitter >= 0 else 1 - half
		point_reason = &"out"
	score[point_winner] += 1
	var won := point_reason == &"in" or point_reason == &"body"
	stats[point_winner if won else 1 - point_winner][&"winners" if won else &"errors"] += 1
	longest_rally = maxi(longest_rally, rally_hits)
	server = point_winner
	event.emit(&"floor", half)
	event.emit(&"point", point_winner)
	if params.decides(score[point_winner], score[1 - point_winner]):
		winner = point_winner
		phase = Phase.FINISHED
		event.emit(&"match", winner)
	else:
		phase = Phase.POINT
		point_left = params.point_pause_ticks


## Whether the next point decides the match for `seat`.
func match_point(seat: int) -> bool:
	return params.decides(score[seat] + 1, score[1 - seat])


## A point of seat `seat`'s half seen as the left player sees its own (mirrored about the net for seat 1).
static func _to_left(seat: int, point: Vector2) -> Vector2:
	return point if seat == 0 else Vector2(WIDTH - point.x, point.y)


func copy_state_from(source: BadmintonMatch) -> void:
	for seat in 2:
		players[seat].copy_state_from(source.players[seat])
		stats[seat] = source.stats[seat].duplicate()
	shuttle = source.shuttle
	velocity = source.velocity
	score = source.score.duplicate()
	phase = source.phase
	server = source.server
	last_hitter = source.last_hitter
	rally_hits = source.rally_hits
	longest_rally = source.longest_rally
	net_touched = source.net_touched
	under_net = source.under_net
	touched_body = source.touched_body
	grounded = source.grounded
	hit_speed = source.hit_speed
	serve_live = source.serve_live
	countdown_left = source.countdown_left
	point_left = source.point_left
	serve_ticks = source.serve_ticks
	ticks = source.ticks
	last_shot = source.last_shot
	last_grade = source.last_grade
	hit_at = source.hit_at
	point_winner = source.point_winner
	point_reason = source.point_reason
	landed_at = source.landed_at
	winner = source.winner
	whiff_why = source.whiff_why
	reach_ago = source.reach_ago.duplicate()


## `seat` gives the match up (an online player who left, PD-101): the other seat wins with the score as it stands.
func forfeit(seat: int) -> void:
	if phase == Phase.FINISHED:
		return
	winner = 1 - seat
	phase = Phase.FINISHED
	velocity = Vector2.ZERO
	event.emit(&"forfeit", seat)
	event.emit(&"match", winner)


## The whole state, bit for bit (PD-101): a match restored from it steps exactly as this one does.
func snapshot() -> PackedByteArray:
	var buffer := StreamPeerBuffer.new()
	for seat in 2:
		players[seat].write(buffer)
		for key in STAT_KEYS:
			buffer.put_32(int(stats[seat][key]))
		buffer.put_32(score[seat])
		buffer.put_32(reach_ago[seat])
	for value: Vector2 in [shuttle, velocity, hit_at, landed_at]:
		buffer.put_float(value.x)
		buffer.put_float(value.y)
	for value: int in [phase, server, last_hitter, rally_hits, longest_rally, countdown_left, point_left, serve_ticks, ticks,
			last_grade, point_winner, winner]:
		buffer.put_32(value)
	buffer.put_u8(int(net_touched) | int(under_net) << 1 | int(serve_live) << 2 | (touched_body + 1) << 3)
	for value: StringName in [last_shot, point_reason, whiff_why]:
		buffer.put_utf8_string(String(value))
	return buffer.data_array


func restore(bytes: PackedByteArray) -> void:
	var buffer := StreamPeerBuffer.new()
	buffer.data_array = bytes
	for seat in 2:
		players[seat].read(buffer)
		for key in STAT_KEYS:
			stats[seat][key] = buffer.get_32()
		score[seat] = buffer.get_32()
		reach_ago[seat] = buffer.get_32()
	shuttle = Vector2(buffer.get_float(), buffer.get_float())
	velocity = Vector2(buffer.get_float(), buffer.get_float())
	hit_at = Vector2(buffer.get_float(), buffer.get_float())
	landed_at = Vector2(buffer.get_float(), buffer.get_float())
	phase = buffer.get_32() as Phase
	server = buffer.get_32()
	last_hitter = buffer.get_32()
	rally_hits = buffer.get_32()
	longest_rally = buffer.get_32()
	countdown_left = buffer.get_32()
	point_left = buffer.get_32()
	serve_ticks = buffer.get_32()
	ticks = buffer.get_32()
	last_grade = buffer.get_32() as Grade
	point_winner = buffer.get_32()
	winner = buffer.get_32()
	var flags := buffer.get_u8()
	net_touched = bool(flags & 1)
	under_net = bool(flags & 2)
	serve_live = bool(flags & 4)
	touched_body = (flags >> 3 & 3) - 1
	grounded = false
	last_shot = StringName(buffer.get_utf8_string())
	point_reason = StringName(buffer.get_utf8_string())
	whiff_why = StringName(buffer.get_utf8_string())
