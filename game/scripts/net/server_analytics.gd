class_name ServerAnalytics
extends RefCounted
## The admin page's numbers (PD-128): growth, retention, the new players' journey, the games, people together, and how the
## server is doing. Each route takes {first, last}, Vietnam days (at most MAX_DAYS, not after today), and answers counts;
## the page makes the rates, and none for a few people. Routes are awaited: one query runs in a frame and one route at a
## time, files are read on a worker thread, and an answer is kept CACHE_SECONDS, so that a page with many panels or an
## owner who presses a button again never holds up a match. A part the database could not answer is null, and such an
## answer is not kept.

const MAX_DAYS := 90
const CACHE_SECONDS := 120
const CACHE_SIZE := 40
const HEALTH_DAYS := 30
## A route that takes longer has failed half-way: it does not hold the others back for ever.
const STUCK_MSEC := 20_000

var store: AnalyticsStore
var health: ServerHealth
## The folder of ServerMeasure ("": nothing is measured).
var measure_dir: String = ""
## Unix seconds (tests replace it).
var clock: Callable
## Emitted once a frame: SceneTree.process_frame.
var frame: Signal
var _kept: Dictionary[String, Dictionary] = {}
var _busy := false
var _busy_at := 0
var _whole := true


func _init(accounts: AccountStore, server_health: ServerHealth, next_frame: Signal) -> void:
	store = AnalyticsStore.new(accounts)
	health = server_health
	frame = next_frame


func routes() -> Dictionary[String, Callable]:
	return {"growth": _route.bind("growth", _growth), "retention": _route.bind("retention", _retention),
			"journey": _route.bind("journey", _journey), "games": _route.bind("games", _games), "game": _route.bind("game", _game),
			"community": _route.bind("community", _community), "health": _health}


## The days a request asks for: {first, last, today}, or {} when they make no sense.
func days_of(body: Dictionary) -> Dictionary:
	var first: Variant = body.get("first")
	var last: Variant = body.get("last")
	var today := DailyRules.day_of(int(clock.call()))
	if not AdminRules.whole(first) or not AdminRules.whole(last) or int(first) < 1 or int(last) < int(first) or int(last) > today \
			or int(last) - int(first) >= MAX_DAYS:
		return {}
	return {"first": int(first), "last": int(last), "today": today}


func _route(body: Dictionary, _actor: String, name: String, work: Callable) -> Dictionary:
	var asked := days_of(body)
	if asked.is_empty():
		return {"status": 422, "error": "Khoảng ngày không hợp lệ: tối đa %d ngày và không sau hôm nay." % MAX_DAYS}
	if name == "game":
		asked.game = AdminRules.line(body.get("game"), 40)
	var key := "%s %s" % [name, JSON.stringify(asked)]
	while _busy and Time.get_ticks_msec() - _busy_at < STUCK_MSEC:
		await frame
	var now := int(clock.call())
	if _kept.has(key) and now - int(_kept[key].now) < CACHE_SECONDS:
		return _kept[key].duplicate()
	_busy = true
	_busy_at = Time.get_ticks_msec()
	_whole = true
	var answer: Dictionary = await work.call(asked)
	_busy = false
	answer.merge({"now": now, "first": asked.first, "last": asked.last, "today": asked.today, "since": _since()})
	if _whole:
		for old: String in _kept.keys():
			if now - int(_kept[old].now) >= CACHE_SECONDS or _kept.size() >= CACHE_SIZE:
				_kept.erase(old)
		_kept[key] = answer
	return answer.duplicate()


## The first day of which it is known who was online: the server recorded it itself (of the days before, only those who
## played are known) and has not deleted it yet.
func _since() -> int:
	return maxi(int(store.accounts.meta_get(AccountStore.META_ACTIVITY)) if store.accounts.is_open() else 0,
			DailyRules.day_of(int(clock.call())) - ServerActivity.KEEP_DAYS + 1)


## Runs one query, then lets a frame go by.
func _ask(query: Callable) -> Variant:
	var rows: Variant = query.call() if store.accounts.is_open() else null
	if rows == null:
		_whole = false
	await frame
	return rows


## Runs `work` on a worker thread.
func _read(work: Callable) -> Variant:
	var box := []
	var task := WorkerThreadPool.add_task(func() -> void: box.append(work.call()), false, "admin files")
	while not WorkerThreadPool.is_task_completed(task):
		await frame
	WorkerThreadPool.wait_for_task_completion(task)
	return box[0]


## The days asked for and as many before them, to compare with; at least the 28 an unusual day is measured by.
func _growth(asked: Dictionary) -> Dictionary:
	var before: int = asked.first - maxi(asked.last - asked.first + 1, 28)
	var gaps: Variant = await _ask(store.gaps.bind(before, asked.last))
	return {"from": before, "days": await _ask(store.days.bind(before, asked.last)),
			"born": await _ask(store.born.bind(before, asked.last)),
			"week": AnalyticsStore.within(gaps, before, asked.last, 7) if gaps != null else null,
			"month": AnalyticsStore.within(gaps, before, asked.last, 30) if gaps != null else null,
			"days_each": await _ask(store.days_each.bind(asked.first, asked.last)),
			"playtime": await _ask(store.playtime.bind(asked.first, asked.last))}


func _retention(asked: Dictionary) -> Dictionary:
	return {"born": await _ask(store.born.bind(asked.first, asked.last)), "kept": await _ask(store.kept.bind(asked.first, asked.last))}


func _journey(asked: Dictionary) -> Dictionary:
	var quest: QuestDefinition = load("res://data/quests/quest_orientation_day.tres")
	var rows: Variant = await _ask(store.journey.bind(asked.first, asked.last, String(quest.quest_id), asked.today))
	return {"accounts": rows[0] if rows is Array and not rows.is_empty() else null,
			"steps": quest.objectives.map(func(step: QuestObjective) -> String: return step.description),
			"measured": await _measured(asked)}


func _games(asked: Dictionary) -> Dictionary:
	var before: int = asked.first - (asked.last - asked.first + 1)
	return {"from": before, "rounds": await _ask(store.rounds.bind(before, asked.last)),
			"round_people": await _ask(store.round_people.bind(asked.first, asked.last)),
			"matches": await _ask(store.matches.bind(before, asked.last)),
			"match_people": await _ask(store.match_people.bind(asked.first, asked.last)),
			"measured": await _measured(asked)}


func _game(asked: Dictionary) -> Dictionary:
	var rows: Variant = await _ask(store.variants.bind(asked.game, asked.first, asked.last))
	var out := {"game": asked.game, "variants": rows, "people": await _ask(store.players_of.bind(asked.game, asked.first, asked.last))}
	if asked.game == PianoRules.GAME_ID and rows != null:
		out.titles = await _read(_song_titles.bind(rows.map(func(row: Dictionary) -> String: return str(row.variant).get_slice(":", 0))))
	return out


## Song ID → its title. Static: it reads files on a worker thread.
static func _song_titles(ids: Array) -> Dictionary:
	var out := {}
	for id: String in ids:
		if not out.has(id) and id in PianoChart.SONG_IDS:
			var chart := PianoChart.load_song(id)
			if chart != null:
				out[id] = chart.title
	return out


func _community(asked: Dictionary) -> Dictionary:
	var before: int = asked.first - (asked.last - asked.first + 1)
	return {"current": await _pair(asked.first, asked.last), "before": await _pair(before, asked.first - 1),
			"friends": await _ask(store.friends.bind(asked.first, asked.last)), "earned": await _ask(store.earned.bind(asked.first, asked.last))}


func _pair(first: int, last: int) -> Variant:
	var people: Variant = await _ask(store.together.bind(first, last))
	var between: Variant = await _ask(store.between_people.bind(first, last))
	return (people[0] as Dictionary).merged(between[0]) if people != null and between != null else null


## `from`: the first day whose visits are still kept.
func _measured(asked: Dictionary) -> Variant:
	if measure_dir.is_empty():
		return null
	var out: Dictionary = await _read(MeasureReport.of.bind(measure_dir, asked.first, asked.last))
	out.from = asked.today - ServerMeasure.KEEP_DAYS + 1
	return out


## `days` back from today, at most HEALTH_DAYS: the lines of the files, the last hours' samples, errors and alerts.
func _health(body: Dictionary, _actor: String) -> Dictionary:
	var days: Variant = body.get("days", 1)
	if not AdminRules.whole(days) or int(days) < 1 or int(days) > HEALTH_DAYS:
		return {"status": 422, "error": "Khoảng ngày không hợp lệ."}
	var today := DailyRules.day_of(int(clock.call()))
	var out := live()
	out.merge(await _read(ServerHealth.report.bind(health.dir, int(days), today)))
	out.merge({"days": int(days), "samples": health.samples, "started_at": health.started_at, "recorded": not health.dir.is_empty(),
			"errors": health.errors.groups(), "names": HealthRules.TEXTS})
	return out


## What the page asks for again and again: from memory only.
func live() -> Dictionary:
	var now := int(clock.call())
	var recent := health.samples.slice(-60).map(func(one: Dictionary) -> Dictionary: return {"at": one.at, "online": one.online})
	var alerts: Array = []
	for key: String in health.alerts:
		alerts.append({"key": key, "name": HealthRules.TEXTS[key][0], "text": HealthRules.TEXTS[key][1],
				"since": health.alerts[key].since, "value": health.alerts[key].value})
	var out: Dictionary = health.look.call()
	out.merge({"now": now, "recent": recent, "alerts": alerts})
	return out
