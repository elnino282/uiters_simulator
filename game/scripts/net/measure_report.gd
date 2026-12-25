class_name MeasureReport
extends RefCounted
## What the anonymous visits of ServerMeasure say about a range of days (PD-128), the same sums as the measured part of
## tools/playtest_report.py. Static and without shared state: it runs on a worker thread. The answer holds counts and
## medians only, never a line or a person's ID. A person has a new ID every day, so one person on two days counts twice.

## Told of only when they are saved, so what was left half-way cannot be seen (NetServer._start_measure).
const SAVED_ONLY := [ServerMeasure.ONLINE, "classroom"]
const QUEST_STEPS := 4


## Visits of one day that are read: far more than a day has, and little enough memory if somebody opens connections
## without end (the container has 768 MB).
const MOST_VISITS := 20_000
## What has a median, and whether only the visits that reached a room count for it.
const MEDIANS := {"load": false, "len": true, "fps": true, "ping": true, "first_play": true}


## A day at a time: 90 days of visits do not fit in memory, and nobody is in two days.
static func of(folder: String, first: int, last: int) -> Dictionary:
	var sums := _nothing()
	for day in range(first, last + 1):
		_add(sums, DayFiles.read(folder, day, day, MOST_VISITS))
	return _told(sums)


static func fold(visits: Array[Dictionary]) -> Dictionary:
	var sums := _nothing()
	_add(sums, visits)
	return _told(sums)


## `values`: median → its numbers, `behind`: median → how many people they are of; `done` and `times`: by step.
static func _nothing() -> Dictionary:
	var sums := {"visits": 0, "reached": {"opened": 0, "asked": 0, "campus": 0, "first_play": 0, "finished": 0}, "games": {}, "new": 0,
			"done": [], "times": [], "values": {}, "behind": {}}
	for number in QUEST_STEPS:
		sums.done.append(0)
		sums.times.append([])
	for key: String in MEDIANS:
		sums.values[key] = []
		sums.behind[key] = 0
	return sums


static func _add(sums: Dictionary, visits: Array[Dictionary]) -> void:
	sums.visits += visits.size()
	for person: Array in _people(visits):
		sums.reached.opened += 1
		for key: String in ["asked", "campus", "first_play"]:
			if person.any(func(visit: Dictionary) -> bool: return visit.has(key)):
				sums.reached[key] += 1
		sums.reached.finished += int(_add_games(sums.games, person))
		for key: String in MEDIANS:
			var before: int = sums.values[key].size()
			for visit: Dictionary in person:
				if visit.has(key) and (visit.has("campus") or not MEDIANS[key]) and (key != "load" or int(visit.load) > 0):
					sums.values[key].append(float(visit[key]))
			sums.behind[key] += int(sums.values[key].size() > before)
		if person[0].has("from") and int(person[0].from) == 0:
			sums.new += 1
			_add_steps(sums, person)


## Whether the person finished any game.
static func _add_games(games: Dictionary, person: Array) -> bool:
	var ended := false
	var played := {}
	for visit: Dictionary in person:
		var plays: Variant = visit.get("plays", {})
		if not plays is Dictionary:
			continue
		for game: String in plays:
			var counts: Variant = plays[game]
			if not counts is Array or counts.size() != 2:
				continue
			ended = ended or int(counts[1]) > 0
			if game in SAVED_ONLY:
				continue
			var row: Dictionary = games.get_or_add(game, {"game": game, "started": 0, "finished": 0, "people": 0})
			row.started += int(counts[0])
			row.finished += int(counts[1])
			if not played.has(game):
				played[game] = true
				row.people += 1
	return ended


## The first quest of somebody who had done nothing of it.
static func _add_steps(sums: Dictionary, person: Array) -> void:
	for number in range(1, QUEST_STEPS + 1):
		var had := false
		for visit: Dictionary in person:
			var steps: Variant = visit.get("steps", {})
			if not steps is Dictionary or not steps.has(str(number)):
				continue
			had = true
			var start: Variant = visit.get("campus") if number == 1 else steps.get(str(number - 1))
			if start != null:
				sums.times[number - 1].append(int(steps[str(number)]) - int(start))
		sums.done[number - 1] += int(had)


## The answer: steps: [{started, done, seconds: the median from the step before}], each median {value, people}.
static func _told(sums: Dictionary) -> Dictionary:
	for row: Dictionary in sums.games.values():
		# A round that went on after a lost connection ends in a visit that did not begin it.
		row.finished = mini(row.finished, row.started)
	var steps: Array[Dictionary] = []
	for i in QUEST_STEPS:
		steps.append({"started": sums.new if i == 0 else sums.done[i - 1], "done": sums.done[i], "seconds": _median(sums.times[i])})
	var out := {"visits": sums.visits, "reached": sums.reached, "games": sums.games.values(), "new": sums.new, "steps": steps}
	for key: String in MEDIANS:
		out[key] = {"value": _median(sums.values[key]), "people": sums.behind[key]}
	return out


static func _median(values: Array) -> Variant:
	return HealthRules.median(values) if not values.is_empty() else null


## The visits of each person of each day. Someone who never logged in is one opened page; a connection that neither
## opened a page nor logged in (a client that came back) is nobody.
static func _people(visits: Array[Dictionary]) -> Array:
	var out := {}
	for i in visits.size():
		var visit := visits[i]
		if not str(visit.get("p", "")).is_empty():
			(out.get_or_add("%d %s" % [visit.day, visit.p], []) as Array).append(visit)
		elif visit.has("load"):
			out[i] = [visit]
	return out.values()
