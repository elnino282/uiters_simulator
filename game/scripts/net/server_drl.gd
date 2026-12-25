class_name ServerDrl
extends RefCounted
## Điểm rèn luyện on the server (G12a, PD-075). Every award is a row of the append-only ledger
## (AccountStore.add_drl_event), unique per (player, source, ref), so replaying an event never counts twice. Awards are
## made only while the player is in a room. The sources report through signals that NetServer connects here:
## ServerScores.round_recorded (a minigame round), ServerMatches.match_saved (an online match),
## ServerClassroom.lesson_saved (a lesson), ServerProgress.progress_changed (the first quest, a first visit), and the
## room entry (on_room_ready: what the saved progress already holds, last week's Thủ khoa, the return after days away).
## After each award the player gets its state (`send`), with what was just gained and from which sources, for the
## "+N ĐRL · điểm danh" toast.
## The rules (points, caps, friend bonus, years) are DrlRules'.
## Milestones (G12b, PD-076): before each send the server gives every item of the milestones the total has reached
## (ServerProgress.grant never gives one twice) and says which were new, whether a school year started, and whether the
## player just graduated (`graduated` signal: NetServer tells every room).

## A state was sent to the peer (NetServer puts the year badge on the player's node).
signal state_sent(peer_id: int, state: Dictionary)
## The peer reached 800 ĐRL in this session.
signal graduated(peer_id: int)

const FIRST_QUEST := &"quest_orientation_day"

var lobby: NetLobby
var accounts: AccountStore
var login: ServerLogin
var progress: ServerProgress
var daily: ServerDaily
## peer → room code ("" outside a room).
var room_of: Callable
## Unix seconds now (tests replace it).
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
## The ĐRL multiplier of a minigame (`game` → float) during a seasonal event (G12e); 1.0 when invalid.
var multiplier: Callable
var milestones: DrlMilestoneList = preload("res://data/progression/drl_milestones.tres")
## peer → ĐRL gained since the last send.
var _gained: Dictionary[int, int] = {}
## peer → the sources (DrlRules) of that gain, in the order they came.
var _reasons: Dictionary[int, Array] = {}
## peer → the event items (G12e) given since the last send.
var _event_items: Dictionary[int, Array] = {}
## peer → the badge of the last send (a year that starts is told once).
var _badge: Dictionary[int, int] = {}


func _init(drl_lobby: NetLobby, store: AccountStore, server_login: ServerLogin, server_progress: ServerProgress,
		server_daily: ServerDaily, peer_room: Callable) -> void:
	lobby = drl_lobby
	accounts = store
	login = server_login
	progress = server_progress
	daily = server_daily
	room_of = peer_room


## Awards `amount` ĐRL to the peer for (`source`, `ref`). Returns what was added: 0 when the peer is not logged in or
## not in a room, the award exists already, or the amount is not positive. The caller applies the caps.
func add(peer_id: int, source: String, ref: String, amount: int) -> int:
	if amount <= 0 or not login.is_logged_in(peer_id) or str(room_of.call(peer_id)).is_empty():
		return 0
	var now := int(clock.call())
	if not accounts.add_drl_event(login.account_of(peer_id), source, ref, amount, DailyRules.day_of(now), now):
		return 0
	_gained[peer_id] = _gained.get(peer_id, 0) + amount
	var reasons: Array = _reasons.get_or_add(peer_id, [])
	if not reasons.has(source):
		reasons.append(source)
	return amount


## {drl, year, badge, graduated, next_year_at, next_milestone, next_label, today_drl, today_cap, minigame_today,
## minigame_cap, gained, reasons, card_stamps, awards, week_checkins, mssv, cohort} of an account. `week_checkins` is for
## clients from before the check-in card (they speak the same protocol version).
func state(player_id: int, now: int) -> Dictionary:
	var drl := accounts.drl_total(player_id)
	var day := DailyRules.day_of(now)
	var next := milestones.next_after(drl)
	var out := {"drl": drl, "year": DrlRules.year_of(drl), "badge": DrlRules.badge_of(drl),
			"graduated": DrlRules.graduated(drl), "next_year_at": DrlRules.next_year_at(drl),
			"next_milestone": next.drl if next != null else -1, "next_label": next.label if next != null else "",
			"today_drl": accounts.drl_on_day(player_id, day), "today_cap": DrlRules.DAY_TARGET,
			"minigame_today": accounts.drl_on_day(player_id, day, [DrlRules.MINIGAME]),
			"minigame_cap": DrlRules.MINIGAME_DAY_CAP, "gained": 0, "reasons": [],
			"card_stamps": card_stamps(player_id, day), "awards": awards(player_id, day),
			"week_checkins": week_checkins(player_id, now)}
	out.merge(card_of(player_id))
	return out


## The student card's account data (G12c): {mssv, cohort}.
func card_of(player_id: int) -> Dictionary:
	var row := accounts.player(player_id)
	var mssv := str(row.get("mssv", ""))
	return {"mssv": mssv, "cohort": LoginRules.cohort(mssv, str(row.get("created_at", "")))}


## How many awards of each limited source the account has (what is left, DrlTable): today's, and ever for the sources
## given once.
func awards(player_id: int, day: int) -> Dictionary:
	var out := {}
	for source: String in [DrlRules.CHECKIN, DrlRules.DAILY, DrlRules.DAILY_ALL, DrlRules.CLASS]:
		out[source] = accounts.drl_count(player_id, source, day, day)
	for source: String in [DrlRules.QUEST, DrlRules.EXPLORE]:
		out[source] = accounts.drl_count(player_id, source, 0, day)
	return out


## The stamps on the check-in card on `day`, 0 to CHECKINS_PER_CARD. A card filled that day still shows full: the next
## check-in starts the new one.
func card_stamps(player_id: int, day: int) -> int:
	var open := _open_stamps(player_id, day)
	if open == 0 and accounts.drl_count(player_id, DrlRules.CHECKIN_CARD, day, day) > 0:
		return DrlRules.CHECKINS_PER_CARD
	return mini(open, DrlRules.CHECKINS_PER_CARD)


## The check-ins no card has paid for yet, from the ledger alone: every one since the cards began, less those of the
## full cards. No date takes one away.
func _open_stamps(player_id: int, day: int) -> int:
	var since := SeasonRules.day_number(DrlRules.CARDS_SINCE)
	return maxi(0, accounts.drl_count(player_id, DrlRules.CHECKIN, since, day)
			- DrlRules.CHECKINS_PER_CARD * accounts.drl_count(player_id, DrlRules.CHECKIN_CARD, since, day))


## The days of this week (0 Monday … 6 Sunday, Vietnam time) the player checked in at the gate.
func week_checkins(player_id: int, now: int) -> Array[int]:
	var monday := DailyRules.day_of(ServerScores.week_start(now))
	var out: Array[int] = []
	for day in accounts.drl_days(player_id, DrlRules.CHECKIN, monday, monday + 6):
		out.append(day - monday)
	return out


## The peer swiped its card at the gate (G12c): the first swipe of a day is the day's check-in (+3) and a stamp on its
## card; the stamp that fills the card gives the card's bonus (+15).
func on_checkin(peer_id: int) -> void:
	if not login.is_logged_in(peer_id):
		return
	var day := DailyRules.day_of(int(clock.call()))
	var player := login.account_of(peer_id)
	if add(peer_id, DrlRules.CHECKIN, str(day), DrlRules.POINTS[DrlRules.CHECKIN]) == 0:
		return
	if _open_stamps(player, day) >= DrlRules.CHECKINS_PER_CARD:
		add(peer_id, DrlRules.CHECKIN_CARD, "card:%d" % (accounts.drl_count(player, DrlRules.CHECKIN_CARD, 0, day) + 1),
				DrlRules.POINTS[DrlRules.CHECKIN_CARD])
	send(peer_id)


## Sends the peer its state with what it gained since the last send.
func send(peer_id: int) -> void:
	if not login.is_logged_in(peer_id):
		return
	var player := login.account_of(peer_id)
	var drl := accounts.drl_total(player)
	var new_items: Array[String] = []
	var labels: Array[String] = []
	for step in milestones.reached(drl):
		var any := false
		for item_id in step.rewards:
			if progress != null and progress.grant(peer_id, item_id, false):
				new_items.append(String(item_id))
				any = true
		if any:
			labels.append(step.label)
	if not new_items.is_empty():
		progress.send_progress(peer_id)
	var out := state(player, int(clock.call()))
	out.merge(_daily_points(player))
	out.gained = _gained.get(peer_id, 0)
	out.reasons = _reasons.get(peer_id, [])
	out.items = new_items
	out.milestones = labels
	out.event_items = _event_items.get(peer_id, [])
	var before: int = _badge.get(peer_id, 0)
	out.year_up = before > 0 and int(out.badge) > before and int(out.badge) <= DrlRules.MAX_YEAR
	out.just_graduated = before > 0 and before <= DrlRules.MAX_YEAR and bool(out.graduated)
	# The first send of a session (entering a room): items then are told quietly, not in the reward box.
	out.first = before == 0
	_badge[peer_id] = int(out.badge)
	_gained.erase(peer_id)
	_reasons.erase(peer_id)
	_event_items.erase(peer_id)
	lobby.send_drl(peer_id, JSON.stringify(out))
	state_sent.emit(peer_id, out)
	if out.just_graduated:
		graduated.emit(peer_id)


func forget(peer_id: int) -> void:
	_gained.erase(peer_id)
	_reasons.erase(peer_id)
	_event_items.erase(peer_id)
	_badge.erase(peer_id)


## The peer entered a room: award what its saved progress already holds (a player from before G12 gets it once), last
## week's Thủ khoa and the return bonus, then send the state.
func on_room_ready(peer_id: int) -> void:
	_award_progress(peer_id)
	var now := int(clock.call())
	if daily != null and daily.extra_title.is_valid() \
			and not str(daily.extra_title.call(login.account_of(peer_id), now)).is_empty():
		add(peer_id, DrlRules.CHAMPION, str(ServerScores.week_start(now)), DrlRules.POINTS[DrlRules.CHAMPION])
	var previous := login.previous_login(peer_id)
	if DrlRules.is_return(previous, now):  # once per login: the ref is the login before it
		add(peer_id, DrlRules.RETURN, str(previous), DrlRules.POINTS[DrlRules.RETURN])
	send(peer_id)


## A minigame round was saved: +2, +1 for a personal best or a win, cut to the day's minigame cap; then the daily
## challenges it may have finished.
func on_round(peer_id: int, game: String, info: Dictionary) -> void:
	if not login.is_logged_in(peer_id):
		return
	var now := int(clock.call())
	var factor := float(multiplier.call(game)) if multiplier.is_valid() else 1.0
	var points := DrlRules.minigame_points(bool(info.get("new_record", false)) or bool(info.get("won", false)), false, factor)
	var used := accounts.drl_on_day(login.account_of(peer_id), DailyRules.day_of(now), [DrlRules.MINIGAME])
	add(peer_id, DrlRules.MINIGAME, "round:%d" % int(info.get("row_id", 0)), DrlRules.capped_minigame(points, used))
	_award_daily(peer_id)
	send(peer_id)


## An online match was saved: every human player gets a minigame award (with a friend among the other players, +20%).
## `players`: [{peer_id, account_id, won}].
## `game` is the one the seasonal multiplier looks up (basketball's by default; badminton passes its own, PD-101).
func on_match(match_id: int, players: Array, game: String = ServerMatches.GAME) -> void:
	for entry: Dictionary in players:
		var peer_id := int(entry.peer_id)
		if peer_id == 0 or not login.is_logged_in(peer_id):
			continue
		var others: Array[int] = []
		for other: Dictionary in players:
			if int(other.account_id) != int(entry.account_id):
				others.append(int(other.account_id))
		var now := int(clock.call())
		var factor := float(multiplier.call(game)) if multiplier.is_valid() else 1.0
		var points := DrlRules.minigame_points(bool(entry.won), has_friend(int(entry.account_id), others), factor)
		var used := accounts.drl_on_day(int(entry.account_id), DailyRules.day_of(now), [DrlRules.MINIGAME])
		add(peer_id, DrlRules.MINIGAME, "match:%d" % match_id, DrlRules.capped_minigame(points, used))
		send(peer_id)


## Two qualifying finishes per Vietnam day.
func on_lesson(peer_id: int, row_id: int, step: int, classmates: Array) -> void:
	if not login.is_logged_in(peer_id):
		return
	var player := login.account_of(peer_id)
	var day := DailyRules.day_of(int(clock.call()))
	if accounts.drl_count(player, DrlRules.CLASS, day, day) < DrlRules.CLASS_PER_DAY:
		var others: Array[int] = []
		for peer: Variant in classmates:
			if login.is_logged_in(int(peer)):
				others.append(login.account_of(int(peer)))
		add(peer_id, DrlRules.CLASS, "lesson:%d" % row_id, DrlRules.class_points(step, has_friend(player, others)))
	_award_daily(peer_id)
	send(peer_id)


## The peer's saved progress moved on (a quest step, a first visit).
func on_progress(peer_id: int) -> void:
	if _award_progress(peer_id) > 0:
		send(peer_id)


## Whether `player_id` is a friend of one of `others`.
func has_friend(player_id: int, others: Array[int]) -> bool:
	for other in others:
		var row := accounts.friendship(player_id, other)
		if not row.is_empty() and int(row.status) == AccountStore.FRIEND_ACCEPTED:
			return true
	return false


func _award_progress(peer_id: int) -> int:
	var state := progress.state_of(peer_id) if progress != null else null
	if state == null:
		return 0
	var added := 0
	if state.status_of(FIRST_QUEST) == GameState.QuestStatus.COMPLETED:
		added += add(peer_id, DrlRules.QUEST, String(FIRST_QUEST), DrlRules.POINTS[DrlRules.QUEST])
	for place in state.visited:
		if progress.places.has(place):
			added += add(peer_id, DrlRules.EXPLORE, String(place), DrlRules.POINTS[DrlRules.EXPLORE])
	return added


## What today's challenges give, for the table of ways to earn (DrlTable): {daily_rewards: the ĐRL of each, daily_left:
## the ĐRL not awarded yet, the bonus for all of them included}.
func _daily_points(player_id: int) -> Dictionary:
	if daily == null:
		return {}
	var now := int(clock.call())
	var day := DailyRules.day_of(now)
	var rewards: Array[int] = []
	var left := 0
	for challenge in daily.picked(day, daily.active_event(now)):
		rewards.append(challenge.reward)
		if not accounts.drl_has(player_id, DrlRules.DAILY, "%d:%s" % [day, challenge.challenge_id]):
			left += challenge.reward
	if not accounts.drl_has(player_id, DrlRules.DAILY_ALL, str(day)):
		left += DrlRules.POINTS[DrlRules.DAILY_ALL]
	return {"daily_rewards": rewards, "daily_left": left}


## Each finished daily challenge of today: its reward, and +5 more for all of them.
func _award_daily(peer_id: int) -> void:
	if daily == null:
		return
	var now := int(clock.call())
	var today := daily.state(login.account_of(peer_id), now)
	var event := daily.active_event(now)
	for row: Dictionary in today.challenges:
		if bool(row.done):
			add(peer_id, DrlRules.DAILY, "%d:%s" % [int(today.day), str(row.id)], int(row.reward))
			# The event challenge gives the event's limited item, for good (G12e).
			if event != null and event.challenge != null and str(row.id) == String(event.challenge.challenge_id) \
					and not event.limited_item.is_empty() and progress != null \
					and progress.grant(peer_id, event.limited_item):
				_event_items.get_or_add(peer_id, []).append(String(event.limited_item))
	if int(today.total) > 0 and int(today.done) == int(today.total):
		add(peer_id, DrlRules.DAILY_ALL, str(int(today.day)), DrlRules.POINTS[DrlRules.DAILY_ALL])
