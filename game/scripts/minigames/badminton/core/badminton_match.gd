class_name BadmintonMatch
extends RefCounted
## A badminton match of two seats (PD-074). A tick consumes exactly one button mask per seat; there is no clock, RNG
## or presentation here. Seat 0 plays the left half and faces right, seat 1 the right half. One swing button: where
## the shuttle is around the chest when the racket meets it decides the shot (the tangent of the racket's arc plus a
## forward-and-up bias; a shuttle below the chest is lifted), and holding toward the net makes it a touch that dies
## just past the net. Rally-point scoring, the winner of a point serves, and the floor has lines: a shuttle that
## comes down past the far line is out. The net is a real one: mesh from the tape down to NET_DEPTH and open below, so
## a shuttle that goes under it is a fault; and a serve is struck standing still inside the service court and must
## reach the far service line.

enum Phase { COUNTDOWN, SERVE, RALLY, POINT, FINISHED }
## How the racket met the shuttle: jammed against the body (pressed late), on the tip (pressed early), on the strings,
## or on the sweet band.
enum Grade { LATE, EARLY, GOOD, PERFECT }

## &"swing", &"serve", &"hit", &"net", &"tape", &"under", &"floor", &"point", &"match"; &"whiff" (a swing through the
## air), &"slide" (a slide begins) and &"tired" (out of breath, or a slide refused for want of it). The fields below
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
## Points along a tick's flight tested against a racket.
const SAMPLES := 4
## A slide still saves a shuttle this far behind the chest (px).
const SLIDE_BEHIND := 10.0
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
## The serve has not been struck back yet.
var serve_live: bool = false
var countdown_left: int = 0
var point_left: int = 0
var serve_ticks: int = 0
var ticks: int = 0
## The last stroke: &"serve", &"smash", &"jump_smash", &"clear", &"drive", &"drop", &"lift" or &"save", its grade
## and where the racket met the shuttle.
var last_shot: StringName = &""
var last_grade := Grade.GOOD
var hit_at: Vector2
## The last point: who won it, why (&"in", &"out", &"net", &"short", &"under": it went under the net, &"fault": the
## serve fell before the service line) and where the shuttle came down.
var point_winner: int = -1
var point_reason: StringName = &""
var landed_at: Vector2
var winner: int = -1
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
	serve_live = false
	serve_ticks = 0
	phase = Phase.SERVE
	shuttle = BadmintonFlight.snap(players[server].hand())


## Puts the shuttle in play at `at` with `speed`, as if `hitter` had just struck it (drills and tests).
func put_in_play(at: Vector2, speed: Vector2, hitter: int = -1) -> void:
	shuttle = BadmintonFlight.snap(at)
	velocity = BadmintonFlight.snap(speed)
	last_hitter = hitter
	net_touched = false
	under_net = false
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
		event.emit(&"whiff", seat)
	if p.slid:
		stats[seat][&"slides"] += 1
		event.emit(&"slide", seat)
	if p.tired(params) and not was_tired:
		stats[seat][&"tired"] += 1
		event.emit(&"tired", seat)
	elif p.refused:
		event.emit(&"tired", seat)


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
	var p := players[server]
	var from := _to_left(server, shuttle)
	var target := NET_X + params.serve_short if short else LINE_RIGHT - params.serve_deep
	var speed := _placed(from, target, params.serve_short_speed if short else params.serve_high_speed, params.net_clearance)
	velocity = BadmintonFlight.snap(Vector2(speed.x * p.side, speed.y))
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
	var from := shuttle
	var next := BadmintonFlight.tick(shuttle, velocity, params)
	shuttle = next[0]
	velocity = next[1]
	if _strike(from):
		return
	if _meet_net(from):
		return
	if shuttle.y >= FLOOR:
		var share := 1.0 if shuttle.y <= from.y else clampf((FLOOR - from.y) / (shuttle.y - from.y), 0.0, 1.0)
		shuttle = BadmintonFlight.moved(Vector2(from.x, FLOOR), Vector2((shuttle.x - from.x) * share, 0.0))
		velocity = Vector2.ZERO
		_award()


## A racket meets the shuttle somewhere along this tick's flight: a swing in its window, or a slide that comes under
## a low shuttle ahead of it.
func _strike(from: Vector2) -> bool:
	if under_net:
		return false
	for seat in 2:
		var p := players[seat]
		var slide := p.sliding(params) and not p.saved
		if seat == last_hitter or not (slide or p.can_strike(params)):
			continue
		var chest := p.chest()
		for i in range(1, SAMPLES + 1):
			# On the grid, so both seats work from the same numbers and mirrored play stays mirrored.
			var at := BadmintonFlight.moved(from, (shuttle - from) * (float(i) / SAMPLES))
			if (at.x - NET_X) * p.side >= 0.0:
				continue
			var rel := Vector2((at.x - chest.x) * p.side, at.y - chest.y)
			var reach := rel.length()
			if slide:
				if rel.y > 0.0 and reach <= params.slide_reach and (at.x - chest.x) * p.slide_dir > -SLIDE_BEHIND:
					_hit(seat, at, rel, true)
					return true
			elif reach >= params.reach_min and reach <= params.reach_max and not _behind(rel):
				_hit(seat, at, rel, false)
				return true
	return false


## In the wedge behind the back, where no racket reaches (`rel` from the chest, facing right).
func _behind(rel: Vector2) -> bool:
	return rel.x < 0.0 and absf(rel.y) < -rel.x * tan(deg_to_rad(params.back_wedge_deg))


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
	# Facing right: the racket's arc turns clockwise over the top, so a shuttle in front is struck down and one
	# behind the head up.
	var speed := Vector2(params.lift_speed, -params.lift_speed)
	if not under:
		speed = Vector2(-rel.y, rel.x) / reach * params.hit_speed + Vector2(params.hit_bias, -params.hit_bias)
	var in_air := p.airborne()
	var left := _to_left(seat, at)
	var held := p.previous & (Keys.LEFT | Keys.RIGHT)
	var touch := params.touch_enabled and not save and not in_air and held == (Keys.RIGHT if p.side > 0 else Keys.LEFT)
	var smashed := last_shot == &"smash" or last_shot == &"jump_smash"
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
		var worn := p.tired(params)
		if in_air and speed.y > 0.0:
			if not worn:
				power *= params.jump_smash_power
			p.spend(params.smash_cost)
		if worn:
			power *= params.tired_power
		speed *= power
		if grade != Grade.LATE:
			speed = _assisted(left, speed, grade != Grade.EARLY or params.early_depth_assist)
	var land := BadmintonFlight.landing(left, speed, params, FLOOR)
	last_shot = &"drop" if touch else _classify(left, speed, land.x, under, save, in_air)
	last_grade = grade
	hit_at = BadmintonFlight.snap(at)
	shuttle = hit_at
	velocity = BadmintonFlight.snap(Vector2(speed.x * p.side, speed.y))
	last_hitter = seat
	serve_live = false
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


## The name of a stroke, from where it was struck and where it goes (in the left player's frame).
func _classify(at: Vector2, speed: Vector2, land_x: float, under: bool, save: bool, in_air: bool) -> StringName:
	if save:
		return &"save"
	if under:
		return &"lift"
	if speed.y > 60.0 and FLOOR - at.y >= 84.0:
		return &"jump_smash" if in_air else &"smash"
	if land_x > NET_X and land_x - NET_X <= 110.0:
		return &"drop"
	if speed.y < -700.0:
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
	return _placed(at, NET_X + past, rise, params.touch_clearance)


## The speed that brings a shuttle leaving `at` upward at `rise` down at `target_x` (no net in the way).
func _aimed(at: Vector2, target_x: float, rise: float) -> Vector2:
	# Sideways travel is proportional to the sideways speed: fly a known one to find the share.
	var probe := BadmintonFlight.landing(at, Vector2(512.0, -rise), params, FLOOR)
	return Vector2(512.0 * (target_x - at.x) / maxf(probe.x - at.x, 0.001), -rise)


## The same, started steeper until it clears the tape by `clearance`.
func _placed(at: Vector2, target_x: float, rise: float, clearance: float) -> Vector2:
	var speed := _aimed(at, target_x, rise)
	for i in 12:
		if BadmintonFlight.height_at(at, speed, params, NET_X, FLOOR) <= NET_TOP - clearance:
			break
		rise += 80.0
		speed = _aimed(at, target_x, rise)
	return speed


## A stroke from the left half raised until it clears the tape (one that cannot is lifted instead) and, with
## `depth`, shortened until it lands inside the far line.
func _assisted(at: Vector2, speed: Vector2, depth: bool) -> Vector2:
	var far := LINE_RIGHT - params.depth_margin
	for attempt in 3:
		var changed := false
		var clears := false
		for i in 24:
			clears = BadmintonFlight.height_at(at, speed, params, NET_X, FLOOR) <= NET_TOP - params.net_clearance
			if clears or -speed.y > speed.x * 3.0:
				break
			speed = speed.rotated(deg_to_rad(-4.0))
			changed = true
		if not clears:
			speed = Vector2(params.lift_speed, -params.lift_speed) * params.save_power
			changed = true
		if depth:
			var land := BadmintonFlight.landing(at, speed, params, FLOOR)
			if land.x > far and land.x > at.x:
				speed.x *= (far - at.x) / (land.x - at.x)
				changed = true
		if not changed:
			break
	return speed


## The shuttle crosses the net's line this tick: under the mesh (a fault, it flies on), into it, over the tape, or
## clear.
func _meet_net(from: Vector2) -> bool:
	if shuttle.x == from.x or (from.x - NET_X) * (shuttle.x - NET_X) > 0.0:
		return false
	var row := lerpf(from.y, shuttle.y, (NET_X - from.x) / (shuttle.x - from.x))
	if row > NET_TOP + NET_DEPTH:
		if not under_net:
			under_net = true
			event.emit(&"under", last_hitter)
		return false
	if row >= NET_TOP:
		shuttle = BadmintonFlight.snap(Vector2(NET_X - 1.0 if from.x < NET_X else NET_X + 1.0, minf(row, FLOOR - 1.0)))
		velocity = BadmintonFlight.snap(Vector2(-velocity.x * params.net_rebound, velocity.y))
		net_touched = true
		event.emit(&"net", last_hitter)
		return true
	if row >= NET_TOP - params.tape_height:
		velocity = BadmintonFlight.snap(Vector2(velocity.x * params.tape_keep, velocity.y))
		event.emit(&"tape", last_hitter)
	return false


## The shuttle is down: inside a half the other seat wins the point; outside, the seat that did not strike it last.
## One that went under the net, or a serve that fell before the far service line, is the striker's fault.
func _award() -> void:
	var half := 0 if shuttle.x < NET_X else 1
	landed_at = shuttle
	var short_serve := serve_live and half != last_hitter and absf(shuttle.x - NET_X) < SERVICE_LINE
	if last_hitter >= 0 and (under_net or short_serve):
		point_winner = 1 - last_hitter
		point_reason = &"under" if under_net else &"fault"
	elif shuttle.x >= LINE_LEFT and shuttle.x <= LINE_RIGHT:
		point_winner = 1 - half
		point_reason = &"in" if last_hitter == point_winner else (&"net" if net_touched else &"short")
	else:
		point_winner = 1 - last_hitter if last_hitter >= 0 else 1 - half
		point_reason = &"out"
	score[point_winner] += 1
	stats[point_winner if point_reason == &"in" else 1 - point_winner][&"winners" if point_reason == &"in" else &"errors"] += 1
	longest_rally = maxi(longest_rally, rally_hits)
	server = point_winner
	event.emit(&"floor", half)
	event.emit(&"point", point_winner)
	var lead := score[point_winner] - score[1 - point_winner]
	if score[point_winner] >= params.points_cap or (score[point_winner] >= params.points_to_win and lead >= params.win_by):
		winner = point_winner
		phase = Phase.FINISHED
		event.emit(&"match", winner)
	else:
		phase = Phase.POINT
		point_left = params.point_pause_ticks


## Whether the next point decides the match for `seat`.
func match_point(seat: int) -> bool:
	var next := score[seat] + 1
	return next >= params.points_cap or (next >= params.points_to_win and next - score[1 - seat] >= params.win_by)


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
