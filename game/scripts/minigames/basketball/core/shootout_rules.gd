class_name ShootoutRules
extends RefCounted
## Rules of Ném bóng (G6): Arcade (a 60-second round that starts its clock on the first throw) or Luyện tập (no
## clock, no end, the player picks the spot). A make scores 2, or 3 from beyond the three-point radius, plus the grade
## bonus (Bóng sạch +1, Hoàn hảo +2) and a streak bonus of (streak − 1) from the second make in a row. A miss ends the
## streak. In Arcade the player moves to the next spot after every shot. Pure data, no nodes.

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


## Starts an Arcade round, or a Luyện tập session when `practice_mode`.
func start(practice_mode: bool = false) -> void:
	practice = practice_mode
	reset()
	running = true


## Runs the Arcade clock once it started; at zero a ball already in flight may finish as a buzzer-beater, else the
## round ends at once.
func tick(delta: float, ball_in_flight: bool = false) -> void:
	if not running or practice or not clock_started:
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


## A ball left the hands (the first one starts the clock).
func record_attempt() -> void:
	if running and not buzzer_pending:
		attempts += 1
		clock_started = true


## Luyện tập only: the player walks to `index`.
func choose_spot(index: int) -> void:
	if practice:
		spot_index = posmod(index, params.spots.size())
		_last_miss = ""


## The shot from the current spot ended with `shot`. Returns {gained, extra (grade bonus), bonus (streak), streak,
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
	if not practice and is_make(shot):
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


## The points of the first `makes` makes before their grade and streak bonuses: Arcade moves to the next spot after
## every make, so the n-th make is thrown from spot n (in the order of `spots`), a two or a three.
static func base_points(makes: int, shootout_params: ShootoutParams) -> int:
	var sum := 0
	for index in makes:
		sum += 3 if shootout_params.is_three(index) else 2
	return sum


## Whether an Arcade summary (from a client) could come from a real round (G6b, checked by the server) whose clock ran
## `seconds` (the server's measure; the round's duration by default): makes within attempts within max_attempts(),
## clean and Hoàn hảo makes within the makes, the best streak within the makes and its runs parted by misses, the
## streak bonus between the best run's and that of runs of the best length only, and the points exactly what the
## spots, the grades and the streak bonus add up to (SEC-02). It cannot prove the round was played, only that it fits.
static func is_possible(summary: Dictionary, shootout_params: ShootoutParams, seconds: float = INF) -> bool:
	for key: String in ["makes", "attempts", "points", "best_streak", "bonus_points", "clean_makes", "perfect_makes"]:
		if not summary.has(key) or typeof(summary[key]) not in [TYPE_INT, TYPE_FLOAT] or float(summary[key]) != floorf(float(summary[key])):
			return false
	var makes := int(summary.makes)
	var attempts := int(summary.attempts)
	var streak := int(summary.best_streak)
	var clean := int(summary.clean_makes)
	var perfect := int(summary.perfect_makes)
	var bonus := int(summary.bonus_points)
	if str(summary.get("mode", "")) != "arcade" or makes < 0 or makes > attempts \
			or attempts > max_attempts(shootout_params, seconds) or perfect < 0 or perfect > clean or clean > makes \
			or streak < mini(makes, 1) or streak > makes \
			or absf(float(summary.get("accuracy", 0.0)) - (float(makes) / attempts if attempts > 0 else 0.0)) >= 0.01:
		return false
	if makes > 0:
		# Runs of at most `streak` makes, a miss between two runs: at least ceil(makes / streak) runs.
		var runs := ceili(float(makes) / streak)
		var rest := makes % streak
		if attempts < makes + runs - 1 or bonus < streak * (streak - 1) / 2 \
				or bonus > (makes / streak) * streak * (streak - 1) / 2 + rest * (rest - 1) / 2:
			return false
	elif bonus != 0:
		return false
	var grades := shootout_params.swish_bonus * (clean - perfect) + shootout_params.perfect_bonus * perfect
	return int(summary.points) == base_points(makes, shootout_params) + grades + bonus


## The landing ring shows while aiming: always in Luyện tập, and for the warm-up throws of an Arcade round.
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


## The round as a dictionary for the result screen (and the server, G6b).
func summary() -> Dictionary:
	return {"mode": "practice" if practice else "arcade", "makes": makes, "attempts": attempts, "points": points,
			"accuracy": accuracy(), "best_streak": best_streak, "bonus_points": bonus_points,
			"clean_makes": clean_makes, "perfect_makes": perfect_makes}
