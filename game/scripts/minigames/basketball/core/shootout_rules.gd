class_name ShootoutRules
extends RefCounted
## Rules of Ném bóng (G6): Arcade (a 60-second round that starts its clock on the first throw) or Luyện tập (no
## clock, no end, the player picks the spot). A make scores 2, or 3 from beyond the three-point radius, plus the grade
## bonus (Bóng sạch +1, Hoàn hảo +2), moving_bonus when it was thrown at the moving hoop (ShootoutParams.hoop_stages,
## Arcade only) and a streak bonus of (streak − 1) from the second make in a row. A miss ends the streak. In Arcade the
## player moves to the next spot after every make. Cú ném hôm nay (`daily`, DailyShot) has no clock: one throw from each
## spot, make or miss, then it ends. Pure data, no nodes.

signal finished

## How a shot ended (grade()). PERFECT, SWISH, BANK and RIM_IN are makes.
enum Grade { PERFECT, SWISH, BANK, RIM_IN, RIM_OUT, MISS }

## The game's ID in the scores table and on the wire (G6b).
const GAME_ID := "basketball_shootout"
## The item one Arcade round of HEADBAND_MAKES makes unlocks (granted by the server, G6b).
const HEADBAND_ITEM: StringName = &"item_headband"
const HEADBAND_MAKES := 20
## The coaching word after a miss (coach_word()).
const COACH_NEAR := "Suýt vào!"
const COACH_LONG := "Mạnh quá"
const COACH_SHORT := "Nhẹ quá"
const COACH_LEFT := "Lệch trái"
const COACH_RIGHT := "Lệch phải"
## What to do differently after the same miss twice in a row (repeat_fix()): the power ones point at the tick the ring
## keeps at the last throw's power.
const FIXES := {COACH_LONG: "Kéo ngắn hơn vạch vừa rồi", COACH_SHORT: "Kéo dài hơn vạch vừa rồi",
		COACH_LEFT: "Vuốt sang phải một chút", COACH_RIGHT: "Vuốt sang trái một chút"}
## A spot counts as weak (weak_spot()) from this many throws, when at most this share of them went in.
const WEAK_TRIES := 3
const WEAK_SHARE := 0.5
## The most throws one 60-second round can hold (a throw, its flight and the next ball take more than a second).
const MAX_ATTEMPTS := 60

var params: ShootoutParams
var practice: bool = false
var daily: bool = false
## Cú ném hôm nay: whether each throw so far went in.
var shots: Array[bool] = []
var time_left: float = 0.0
var running: bool = false
## The Arcade clock runs from the first throw.
var clock_started: bool = false
## True when the Arcade clock hit zero while a ball was already in flight (buzzer-beater).
var buzzer_pending: bool = false
var spot_index: int = 0
var attempts: int = 0
var makes: int = 0
var points: int = 0
var streak: int = 0
var best_streak: int = 0
var bonus_points: int = 0
## Makes without the rim or the backboard (Bóng sạch and Hoàn hảo), and the Hoàn hảo among them.
var clean_makes: int = 0
var perfect_makes: int = 0
## Throws that ended and makes at each spot, where they were thrown from (never sent to the server).
var spot_tries := PackedInt32Array()
var spot_makes := PackedInt32Array()
## An Arcade round's throws, THROW_SIZE numbers each (record_attempt()), sent in the summary for the server's replay().
var throws := PackedFloat32Array()
## The last throw left the hands while the hoop was moving.
var _thrown_at_moving: bool = false
## The coaching word of the last miss from this spot ("" after a make, a near miss or a new spot).
var _last_miss: String = ""


func _init(shootout_params: ShootoutParams) -> void:
	params = shootout_params
	reset()


## The grade of a resolved ball.
static func grade(ball: BallSim, shootout_params: ShootoutParams) -> Grade:
	if ball.phase != BallSim.Phase.SCORED:
		return Grade.RIM_OUT if ball.touched_rim else Grade.MISS
	if ball.touched_rim:
		return Grade.RIM_IN
	if ball.touched_board:
		return Grade.BANK
	if ball.score_offset <= shootout_params.rim_radius * shootout_params.perfect_ratio:
		return Grade.PERFECT
	return Grade.SWISH


static func is_make(shot: Grade) -> bool:
	return shot <= Grade.RIM_IN


## What to fix after a miss, from where the throw was aimed on the rim's plane (ShotSolver.aim_error): "Suýt vào!"
## when it was aimed inside the rim and bounced out, else the bigger error, too long or short, or to the left or right.
static func coach_word(error: Vector2, shootout_params: ShootoutParams) -> String:
	if error.length() <= shootout_params.rim_radius:
		return COACH_NEAR
	if absf(error.y) >= absf(error.x):
		return COACH_LONG if error.y > 0.0 else COACH_SHORT
	return COACH_RIGHT if error.x > 0.0 else COACH_LEFT


## Records a miss coached with `word` (coach_word()). The second and later ones in a row of the same kind from the same
## spot return how to fix it (FIXES); a near miss was aimed right, so it never does.
func repeat_fix(word: String) -> String:
	var fix: String = FIXES.get(word, "") if word == _last_miss else ""
	_last_miss = word if FIXES.has(word) else ""
	return fix


func reset() -> void:
	_last_miss = ""
	_thrown_at_moving = false
	throws.clear()
	shots.clear()
	spot_tries.resize(params.spots.size())
	spot_tries.fill(0)
	spot_makes.resize(params.spots.size())
	spot_makes.fill(0)
	time_left = params.duration
	running = false
	clock_started = false
	buzzer_pending = false
	spot_index = 0
	attempts = 0
	makes = 0
	points = 0
	streak = 0
	best_streak = 0
	bonus_points = 0
	clean_makes = 0
	perfect_makes = 0


## Starts an Arcade round, a Luyện tập session when `practice_mode`, or the day's set when `daily_mode`.
func start(practice_mode: bool = false, daily_mode: bool = false) -> void:
	practice = practice_mode
	daily = daily_mode
	reset()
	running = true


## Runs the Arcade clock once it started; at zero a ball already in flight may finish as a buzzer-beater, else the
## round ends at once.
func tick(delta: float, ball_in_flight: bool = false) -> void:
	if not running or practice or daily or not clock_started:
		return
	if buzzer_pending:
		if not ball_in_flight:
			buzzer_pending = false
			running = false
			finished.emit()
		return
	time_left = maxf(time_left - delta, 0.0)
	if time_left <= 0.0:
		if ball_in_flight:
			buzzer_pending = true
		else:
			running = false
			finished.emit()


## Seconds on the round clock now, at the precision a throw is recorded with: the screen throws at this clock, so the
## server's replay() finds the hoop in the same place. Always 0 in Luyện tập (the hoop stands still).
func clock() -> float:
	return PackedFloat32Array([params.duration - time_left])[0]


## A ball left the hands (the first one starts the clock) with `power` and `side_angle` (ShotCamera.swipe_to_aim); an
## Arcade round keeps it in `throws` for the server's replay().
func record_attempt(power: float = 0.0, side_angle: float = 0.0) -> void:
	if running and not buzzer_pending:
		if not practice and not daily and throws.size() < max_attempts(params, params.duration) * THROW_SIZE:
			throws.append_array(PackedFloat32Array([clock(), spot_index, power, side_angle]))
		_thrown_at_moving = params.hoop_stage(clock()) > 0
		attempts += 1
		clock_started = true


## The ball in play is the round's last: after it, the round is over.
func is_last_ball() -> bool:
	return buzzer_pending or (daily and shots.size() == params.spots.size() - 1)


## Luyện tập only: the player walks to `index`.
func choose_spot(index: int) -> void:
	if practice:
		spot_index = posmod(index, params.spots.size())
		_last_miss = ""


## The shot from the current spot ended with `shot`. Returns {gained, extra (grade and moving hoop), bonus (streak), streak,
## buzzer}; in Arcade the player moves to the next spot after a make (a miss stays so the player can adjust).
func record_result(shot: Grade) -> Dictionary:
	var result := {"gained": 0, "extra": 0, "bonus": 0, "streak": 0, "buzzer": false}
	if not running:
		return result
	spot_tries[spot_index] += 1
	if is_make(shot):
		spot_makes[spot_index] += 1
		_last_miss = ""
		makes += 1
		streak += 1
		best_streak = maxi(best_streak, streak)
		var bonus := streak - 1 if streak >= 2 else 0
		var extra := 0
		if shot == Grade.PERFECT:
			extra = params.perfect_bonus
			perfect_makes += 1
		elif shot == Grade.SWISH:
			extra = params.swish_bonus
		if shot == Grade.PERFECT or shot == Grade.SWISH:
			clean_makes += 1
		if _thrown_at_moving:
			extra += params.moving_bonus
		bonus_points += bonus
		result.gained = (3 if params.is_three(spot_index) else 2) + extra + bonus
		result.extra = extra
		result.bonus = bonus
		points += int(result.gained)
		if buzzer_pending:
			result.buzzer = true
	else:
		streak = 0
	result.streak = streak
	if daily:
		shots.append(is_make(shot))
		if shots.size() < params.spots.size():
			spot_index += 1
		else:
			running = false
			finished.emit()
	elif not practice and is_make(shot):
		spot_index = (spot_index + 1) % params.spots.size()
	if buzzer_pending:
		buzzer_pending = false
		running = false
		finished.emit()
	return result


## The shortest time between two throws of an Arcade round (seconds; audit 2026-12-11, SEC-02). Every throw peaks
## arc_height above the higher of the hands and the rim (ShotSolver.aim), whatever its power; the ball is back in hand
## next_ball_delay after the throw is decided, and no throw is decided before the ball falls back to the rim (a make
## crosses the rim's plane; a miss falls on to the floor). Taken from where the ball first touches the rim, so a bounce
## on it cannot beat it; the camera's glide to the next spot after a make is left out.
static func min_throw_gap(shootout_params: ShootoutParams) -> float:
	var p := shootout_params
	var apex := maxf(p.release_z, p.rim_z) + p.arc_height
	var rise := sqrt(2.0 * (apex - p.release_z) / p.gravity)
	var fall := sqrt(2.0 * maxf(apex - p.rim_z - p.ball_radius, 0.0) / p.gravity)
	return rise + fall + p.next_ball_delay


## The most throws an Arcade round can hold when its clock ran `seconds` (at most the round's duration): one when the
## clock starts, then one every min_throw_gap(), never more than MAX_ATTEMPTS.
static func max_attempts(shootout_params: ShootoutParams, seconds: float) -> int:
	var clock := clampf(seconds, 0.0, shootout_params.duration)
	return mini(floori(clock / min_throw_gap(shootout_params)) + 1, MAX_ATTEMPTS)


## Numbers per throw in an Arcade round's `throws` (summary(), replay()): the round clock when the ball left the hands
## (seconds from the first throw), the spot it was thrown from, and its power and angle off the hoop
## (ShotCamera.swipe_to_aim: the input ShotSolver.aim solves, after the friendly-aim adjustments).
const THROW_SIZE := 4
## The most throws whose make or miss replay() may see the other way from where the client threw next (see there).
const MAX_SPOT_MISMATCHES := 2
## A press may start aiming this long before the camera's glide to the next spot ends (ShootoutScreen).
const GLIDE_AIM_TAIL := 0.06
## replay(): a throw may come this much sooner than the one before it allows (a frame of the client's clock and float
## rounding).
const GAP_SLACK := 2.0 * BallSim.STEP
## replay(): how far a single-precision power or angle may lie past its limit.
const FLOAT_SLACK := 0.000001


## The score of an Arcade round as the server counts it (audit 2026-12-12, SEC-H2): every throw of `throws` (THROW_SIZE
## numbers each) flies again in a BallSim from its spot, at the hoop where it was at that clock, is graded and scored as record_result() does (2 or 3 by the
## spot, the grade bonus, the moving hoop's, the streak bonus). Returns the round's summary() without `throws`, plus `mismatches`; or {}
## for a record no real round makes:
## - no throw (the clock starts at the first), more throws than max_attempts() for `seconds` (the clock the server
##   measured, at most the round's duration), numbers that are not finite, a spot, power or angle out of range;
## - a first throw that is not at 0:00 from the first spot, a throw after the round's end (one released before 0:00
##   counts, Sát giờ), or one sooner than the throw before it allows: its flight to the end the replay found, the next
##   ball's delay and, after a move, the camera's glide (all less GAP_SLACK);
## - a spot other than the one before it or the next, or more than MAX_SPOT_MISMATCHES moves that disagree with the
##   replay (Arcade moves on after a make only). Each throw is scored from the spot it was thrown from: if the last bit of
##   a float differs between the player's build and the server's, a ball on the rim may end the other way, and the gap
##   after such a throw is only min_throw_gap().
static func replay(throws: PackedFloat32Array, shootout_params: ShootoutParams, seconds: float = INF) -> Dictionary:
	var p := shootout_params
	var count := throws.size() / THROW_SIZE
	if count == 0 or throws.size() % THROW_SIZE != 0 or count > max_attempts(p, seconds):
		return {}
	var rules := ShootoutRules.new(p)
	rules.start()
	var ball := BallSim.new(p)
	var end := minf(p.duration, seconds)
	var glide := maxf(p.camera_move_seconds - GLIDE_AIM_TAIL, 0.0)
	var last_at := 0.0
	var last_spot := 0
	var last_make := false
	var last_flight := 0.0
	var mismatches := 0
	for index in count:
		var at := throws[index * THROW_SIZE]
		var spot_number := throws[index * THROW_SIZE + 1]
		var power := throws[index * THROW_SIZE + 2]
		var side := throws[index * THROW_SIZE + 3]
		if not (is_finite(at) and is_finite(spot_number) and is_finite(power) and is_finite(side)):
			return {}
		var spot := int(spot_number)
		# The power and angle are single floats (ShotCamera.swipe_to_aim's Vector2): the least power may round down.
		if float(spot) != spot_number or spot < 0 or spot >= p.spots.size() or power < p.min_power - FLOAT_SLACK \
				or power > 1.0 or absf(side) > PI * p.swipe_side_gain + FLOAT_SLACK or at > end:
			return {}
		var moved := spot != last_spot
		if index == 0:
			if at != 0.0 or spot != 0:
				return {}
		else:
			if moved and spot != (last_spot + 1) % p.spots.size():
				return {}
			var mismatch := last_make != moved
			if mismatch:
				mismatches += 1
			var gap := min_throw_gap(p) if mismatch else last_flight + p.next_ball_delay
			if at < last_at + gap + (glide if moved else 0.0) - GAP_SLACK:
				return {}
		ball.hold(p.spot_point(spot))
		ball.launch(ShotSolver.aim(ball.position, power, side, p, at), at)
		while not ball.is_resolved():
			ball.step()
		var shot := grade(ball, p)
		rules.spot_index = spot
		rules.time_left = p.duration - at
		rules.record_attempt(power, side)
		rules.record_result(shot)
		last_at = at
		last_spot = spot
		last_make = is_make(shot)
		last_flight = ball.flight_time
	if mismatches > MAX_SPOT_MISMATCHES:
		return {}
	var summary := rules.summary()
	summary.erase("throws")
	summary["mismatches"] = mismatches
	return summary


## The guide shows while aiming (the landing ring, and the green of a throw that goes in): always in Luyện tập, and for
## the warm-up throws of an Arcade round.
func shows_landing_marker() -> bool:
	return practice or attempts < params.warmup_marker_shots


## The streak bonus the next make would add now.
func current_bonus() -> int:
	return streak - 1 if streak >= 2 else 0


## The spot worth practising after this round, {spot, makes, tries}: the lowest share of makes among those thrown from
## often enough (the most tried of equals); {} when every spot went well or was tried too little to say.
func weak_spot() -> Dictionary:
	var weak := {}
	for spot in spot_tries.size():
		var tries := spot_tries[spot]
		if tries < WEAK_TRIES or float(spot_makes[spot]) / tries > WEAK_SHARE:
			continue
		var gap := spot_makes[spot] * int(weak.get("tries", 1)) - int(weak.get("makes", 1)) * tries
		if weak.is_empty() or gap < 0 or (gap == 0 and tries > int(weak.tries)):
			weak = {"spot": spot, "makes": spot_makes[spot], "tries": tries}
	return weak


func accuracy() -> float:
	return float(makes) / attempts if attempts > 0 else 0.0


## The round as a dictionary for the result screen (and the server, G6b, which scores it from `throws`: replay()).
func summary() -> Dictionary:
	return {"mode": "practice" if practice else "arcade", "makes": makes, "attempts": attempts, "points": points,
			"accuracy": accuracy(), "best_streak": best_streak, "bonus_points": bonus_points,
			"clean_makes": clean_makes, "perfect_makes": perfect_makes, "throws": throws}
