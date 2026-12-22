class_name DailyRules
extends RefCounted
## The rules of the daily challenges (PD-070), pure and static: which day it is (Vietnam time), which PER_DAY
## challenges of the pool belong to a day (the same for every player, from the day's number alone), how far a player's
## saved rounds of that day take a challenge, and the title a finished day earns. A round is
## {game, score, accuracy, detail} as AccountStore.rounds_between returns it.

## Vietnam time (UTC+7): a day starts at 00:00 there.
const TIME_ZONE := 7 * 3600
const DAY := 86400
const PER_DAY := 3
## Shown over the head of a player who once finished every challenge of a day (PD-081).
const TITLE := "Chăm chỉ"


## The number of the day holding Unix time `now` (days since 1970-01-01 in Vietnam time).
static func day_of(now: int) -> int:
	return floori(float(now + TIME_ZONE) / DAY)


## Unix time of 00:00 (Vietnam time) of day `day`.
static func day_start(day: int) -> int:
	return day * DAY - TIME_ZONE


## The challenges of day `day`: PER_DAY of them from different games while the pool has that many games. The games take
## turns (PX-16): they are shuffled anew every few days, just enough days for each of them to come up, and a game's own
## challenges follow one another from one such turn to the next.
static func pick(pool: Array[DailyChallenge], day: int) -> Array[DailyChallenge]:
	var by_game: Dictionary[String, Array] = {}
	for challenge in pool:
		if not by_game.has(challenge.game):
			by_game[challenge.game] = []
		by_game[challenge.game].append(challenge)
	var games: Array[String] = by_game.keys()
	var days := maxi(ceili(float(games.size()) / PER_DAY), 1)
	var turn := floori(float(day) / days)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(turn)
	_shuffle(games, rng)
	var picked: Array[DailyChallenge] = []
	for index in mini(PER_DAY, games.size()):
		var game := games[(posmod(day, days) * PER_DAY + index) % games.size()]
		var options: Array = by_game[game]
		picked.append(options[posmod(turn, options.size())])
	# A pool with fewer games than PER_DAY: fill up with whatever is left.
	var rest: Array = pool.filter(func(challenge: DailyChallenge) -> bool: return not picked.has(challenge))
	_shuffle(rest, rng)
	while picked.size() < PER_DAY and not rest.is_empty():
		picked.append(rest.pop_front())
	return picked


## How far `rounds` take `challenge`, at most its target. Rounds below its `min_accuracy` count nothing.
static func progress(challenge: DailyChallenge, rounds: Array[Dictionary]) -> int:
	var sum := 0
	var best := 0
	for round in rounds:
		if str(round.game) != challenge.game or _worth(&"accuracy", round) < challenge.min_accuracy:
			continue
		var worth := _worth(challenge.metric, round)
		sum += worth
		best = maxi(best, worth)
	var adds := challenge.total or challenge.metric == &"rounds"
	return clampi(sum if adds else best, 0, challenge.target)


static func is_done(challenge: DailyChallenge, rounds: Array[Dictionary]) -> bool:
	return progress(challenge, rounds) >= challenge.target


static func _worth(metric: StringName, round: Dictionary) -> int:
	match metric:
		&"rounds":
			return 1
		&"score":
			return int(round.score)
		&"accuracy":
			return floori(float(round.accuracy) * 100.0 + 0.00001)
	var detail: Dictionary = round.get("detail", {})
	return int(detail.get(String(metric), 0))


## Fisher-Yates with `rng`, so a day's order does not depend on anything else.
static func _shuffle(list: Array, rng: RandomNumberGenerator) -> void:
	for index in range(list.size() - 1, 0, -1):
		var other := rng.randi_range(0, index)
		var held: Variant = list[index]
		list[index] = list[other]
		list[other] = held
