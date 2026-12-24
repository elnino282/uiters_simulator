class_name ServerDaily
extends RefCounted
## The daily challenges on the server (PD-070). It keeps nothing: the day's challenges come from the day's number
## (DailyRules.pick), and a player's progress from the rounds ServerScores saved that day
## (AccountStore.rounds_between). A player who finished every challenge of a day holds the title (DailyRules.TITLE)
## for good (PD-081: today's rounds, or a `daily_all` row of the ĐRL ledger for an earlier day), unless it holds a
## rarer one (`extra_title`: the classroom's "Thủ khoa"); NetServer puts the title on the player's node, which shows
## it to the room.

var lobby: NetLobby
var accounts: AccountStore
var login: ServerLogin
var pool: DailyChallengeList = preload("res://data/daily/daily_challenges.tres")
## The pools the owner published on the admin page (ServerContent, PD-125), oldest first: [{day, pool:
## Array[DailyChallenge]}], each from Vietnam day `day` on. Before the first one the packaged `pool` counts.
var published: Array[Dictionary] = []
## Seasonal events (G12e, PD-077): while one runs its challenge replaces the day's third.
var events: SeasonalEventList = preload("res://data/events/events.tres")
## An event to run whatever the date (`--event-now`, dev builds).
var forced_event: StringName = &""
## A title that comes before the daily one (the classroom's "Thủ khoa"): (player_id, now) → String, "" for none.
var extra_title: Callable
## The player's title choice and title items (G12b): player_id → {choice: StringName, owned: {item ID: text}} for
## TitleRules.pick; without it the choice is AUTO and no title item is held.
var titles: Callable
## The stars read so far: player_id → {"last": the newest round read, "marks": {game: {level: StarRules' bits}}}, so that
## each saved round is read once while the server runs (stars of rounds an operator wiped go at the next start).
var _stars: Dictionary[int, Dictionary] = {}
## Unix seconds now (tests replace it).
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())


func _init(daily_lobby: NetLobby, store: AccountStore, server_login: ServerLogin) -> void:
	lobby = daily_lobby
	accounts = store
	login = server_login


## {day, challenges: [{id, game, metric, text, progress, target, reward, done}], done, total, title, event, event_name, event_until} for
## `player_id` at Unix time `now`.
func state(player_id: int, now: int) -> Dictionary:
	var day := DailyRules.day_of(now)
	var rounds := _rounds(player_id, day)
	var rows: Array[Dictionary] = []
	var done := 0
	var event := active_event(now)
	for challenge in picked(day, event):
		var finished := DailyRules.is_done(challenge, rounds)
		done += int(finished)
		rows.append({"id": String(challenge.challenge_id), "game": challenge.game,
				"metric": String(challenge.metric), "text": challenge.text,
				"progress": DailyRules.progress(challenge, rounds), "target": challenge.target, "reward": challenge.reward,
				"done": finished})
	var held := (not rows.is_empty() and done == rows.size()) or accounts.drl_count(player_id, DrlRules.DAILY_ALL, 0, day) > 0
	var champion := str(extra_title.call(player_id, now)) if extra_title.is_valid() else ""
	var mine: Dictionary = titles.call(player_id) if titles.is_valid() else {}
	var title := TitleRules.pick(mine.get("choice", TitleRules.AUTO), champion, held, mine.get("owned", {}))
	return {"day": day, "challenges": rows, "done": done, "total": rows.size(), "title": title,
			"event": String(event.event_id) if event != null else "", "event_name": event.display_name if event != null else "",
			"event_until": SeasonRules.short_date(event.last_day) if event != null else ""}


## The seasonal event running at Unix time `now`, or null.
func active_event(now: int) -> SeasonalEvent:
	return SeasonRules.active(events, now, forced_event)


## The challenges of day `day`: the pool's three, the third replaced by the event's while `event` runs.
func picked(day: int, event: SeasonalEvent) -> Array[DailyChallenge]:
	return pick_from(pool_of(day), day, event)


## The pool of day `day`: the last one published that has begun by then.
func pool_of(day: int) -> Array[DailyChallenge]:
	for index in range(published.size() - 1, -1, -1):
		if int(published[index].day) <= day:
			return published[index].pool
	return pool.challenges


static func pick_from(challenges: Array[DailyChallenge], day: int, event: SeasonalEvent) -> Array[DailyChallenge]:
	var list := DailyRules.pick(challenges, day)
	if event != null and event.challenge != null and not list.is_empty():
		list[list.size() - 1] = event.challenge
	return list


## The title the peer's account holds now ("" for none, or when it is not logged in).
func title_of(peer_id: int) -> String:
	if not login.is_logged_in(peer_id):
		return ""
	return str(state(login.account_of(peer_id), int(clock.call())).title)


## The stars `player_id` holds against the computer (PX-36), from the matches the server saved.
func stars(player_id: int) -> Dictionary:
	var known: Dictionary = _stars.get_or_add(player_id, {"last": 0, "marks": {}})
	var games := StarRules.GAMES.values().map(func(game: Dictionary) -> String: return game.round)
	for row in accounts.won_rounds(player_id, games, known.last):
		known.last = row.id
		var levels: Dictionary = known.marks.get_or_add(row.game, {})
		var stats: Variant = row.detail.get("stats")
		levels[row.song_id] = int(levels.get(row.song_id, 0)) | StarRules.of_win(StarRules.section_of(row.game),
				row.score - int(row.detail.get("against", 0)), stats if stats is Dictionary else {})
	return known.marks


## Sends the peer its challenges of today, with `last`, the game it played last (AccountStore.last_played, PX-46), and the
## stars it holds. Returns the title in it, as title_of() gives it.
func send(peer_id: int) -> String:
	if not login.is_logged_in(peer_id):
		return ""
	var account := login.account_of(peer_id)
	var data := state(account, int(clock.call()))
	data["last"] = accounts.last_played(account)
	data["stars"] = stars(account)
	lobby.send_daily(peer_id, JSON.stringify(data))
	return str(data.title)


func _rounds(player_id: int, day: int) -> Array[Dictionary]:
	return accounts.rounds_between(player_id, DailyRules.day_start(day), DailyRules.day_start(day + 1))
