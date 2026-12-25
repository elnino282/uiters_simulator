extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/seasonal_test.gd
## G12e (PD-077): seasonal events as data. SeasonRules: an event runs from its first to its last Vietnam day (the
## edges at 00:00 Vietnam time), a forced event runs whatever the date, the multiplier only for its games. The shipped
## Christmas event: 15–31 Dec 2026, its challenge, the Santa hat (a limited item), Ném bóng ×1.5. NetConfig reads
## --event-now only in dev builds. ServerDaily: during the event its challenge replaces the third daily one, and the
## day's state names the event. ServerDrl: ×1.5 before the minigame cap; the event challenge done gives the hat, told
## once and kept after the event. SeasonalDecor: shown only for its event. The campus and the Tòa A lobby list their
## Christmas decor.

const EVENTS := "res://data/events/events.tres"
## 2026-12-15 00:00 in Vietnam (UTC+7) = 2026-12-14 17:00 UTC.
const XMAS_START := 1797267600
const DAY := 86400


func run_tests() -> void:
	_test_rules()
	_test_data()
	_test_config()
	await _test_decor()
	await _test_server()


func _test_rules() -> void:
	var list := load(EVENTS) as SeasonalEventList
	var xmas := list.find(&"xmas_2026")
	check(xmas != null, "The Christmas event is listed")
	check_eq(SeasonRules.day_number("2026-12-15"), DailyRules.day_of(XMAS_START), "A date is its Vietnam day")
	check_eq(SeasonRules.day_number("not a date"), -1, "a bad date is -1")
	check(not SeasonRules.runs(xmas, XMAS_START - 1), "23:59:59 on 14 Dec (Vietnam): not yet")
	check(SeasonRules.runs(xmas, XMAS_START), "00:00 on 15 Dec: it runs")
	check(SeasonRules.runs(xmas, XMAS_START + 17 * DAY - 1), "23:59:59 on 31 Dec: still")
	check(not SeasonRules.runs(xmas, XMAS_START + 17 * DAY), "00:00 on 1 Jan: over")
	check(SeasonRules.active(list, XMAS_START + DAY) == xmas and SeasonRules.active(list, XMAS_START - DAY) == null,
			"active() finds the event of the date")
	check(SeasonRules.active(list, XMAS_START - 30 * DAY, &"xmas_2026") == xmas, "A forced event runs out of season")
	check(SeasonRules.active(list, XMAS_START, &"nope") == null, "an unknown forced ID runs nothing")
	# PX-25: a yearly event keeps the promise of "Quay lại mỗi tháng 12".
	check(xmas.yearly and SeasonRules.return_month(xmas) == 12 and list.with_item(&"item_santa_hat") == xmas,
			"Christmas comes back every December, and the hat knows its event")
	check(SeasonRules.runs(xmas, XMAS_START + 365 * DAY) and not SeasonRules.runs(xmas, XMAS_START + 365 * DAY - 1),
			"It runs again from 15 Dec 2027")
	check(not SeasonRules.runs(xmas, XMAS_START - 365 * DAY), "but not before its first year")
	var new_year := SeasonalEvent.new()
	new_year.first_day = "2026-12-28"
	new_year.last_day = "2027-01-03"
	check(SeasonRules.runs(new_year, XMAS_START + 18 * DAY) and SeasonRules.return_month(new_year) == 0, "An event may pass New Year")
	check(not SeasonRules.runs(new_year, XMAS_START + (365 + 18) * DAY), "and one that is not yearly runs once")
	new_year.yearly = true
	check(SeasonRules.runs(new_year, XMAS_START + (365 + 18) * DAY) and not SeasonRules.runs(new_year, XMAS_START + (365 + 25) * DAY),
			"A yearly one passes the next New Year too")
	check(list.with_item(&"item_uit_shirt") == null and list.with_item(&"") == null, "Other items have no event")
	check(is_equal_approx(SeasonRules.multiplier(xmas, "basketball_shootout"), 1.5) and is_equal_approx(SeasonRules.multiplier(xmas, "piano"), 1.0)
			and is_equal_approx(SeasonRules.multiplier(null, "basketball_shootout"), 1.0), "×1.5 for Ném bóng only")


func _test_data() -> void:
	var xmas := (load(EVENTS) as SeasonalEventList).find(&"xmas_2026")
	check(xmas.challenge != null and xmas.challenge.game == "basketball_shootout" and xmas.challenge.target > 0,
			"Its challenge is a Ném bóng one")
	var hat := load("res://data/items/%s.tres" % xmas.limited_item) as ItemDefinition
	check(hat != null and hat.limited and hat.avatar_option == &"santa_hat", "Its limited item is the Santa hat")
	check(DrlRules.minigame_points(false, false, 1.5) == 3 and DrlRules.minigame_points(true, false, 1.5) == 5,
			"×1.5 rounds up: 2 → 3, 3 → 5")


func _test_config() -> void:
	check_eq(NetConfig.event_now(PackedStringArray(["--event-now=xmas_2026"]), false), &"xmas_2026", "--event-now in a dev build")
	check_eq(NetConfig.event_now(PackedStringArray(["--event-now", "xmas_2026"]), false), &"xmas_2026", "also as two words")
	check_eq(NetConfig.event_now(PackedStringArray(["--event-now=xmas_2026"]), true), &"", "ignored in a release export")
	check_eq(NetConfig.event_now(PackedStringArray([]), false), &"", "none by default")


func _test_decor() -> void:
	var decor := SeasonalDecor.new()
	decor.event_id = &"xmas_2026"
	root.add_child(decor)
	check(not decor.visible, "Decor starts hidden")
	decor.show_event(&"xmas_2026")
	check(decor.visible, "shows for its event")
	decor.show_event(&"")
	check(not decor.visible, "and hides without it")
	decor.queue_free()
	for path: String in ["res://scenes/main/main.tscn", "res://scenes/levels/toa_a/toa_a_f1.tscn"]:
		var level := (load(path) as PackedScene).instantiate()
		var facade := level.get_node("LevelFacade") as LevelFacade
		var trees := 0
		for item: SeasonalDecor in facade.decorations:
			trees += int(item.event_id == &"xmas_2026" and item.get_child_count() > 0)
		check(trees >= 1, "%s lists its Christmas decor" % path.get_file())
		level.free()
	await ticks(1)


func _test_server() -> void:
	var server := NetTestSupport.start_server(self)
	var now := [XMAS_START + 3600]
	var clock := func() -> int: return now[0]
	server.scores.clock = clock
	server.daily.clock = clock
	server.drl.clock = clock
	var a: Dictionary = NetTestSupport.make_client(self, "A")
	var net_a := a.net as NetClient
	net_a.connect_to(NetTestSupport.url(server))
	check(await NetTestSupport.wait_until(self, func() -> bool: return net_a.is_online()), "A client connects")
	check(await NetTestSupport.login(self, a, "Minh Khoa"), "and logs in")
	var a_id := net_a.api.get_unique_id()
	var account := server.login.account_of(a_id)
	var lists := record(net_a.daily_received)
	net_a.join("Minh Khoa", RoomRules.PUBLIC_CODE)
	check(await NetTestSupport.wait_until(self, func() -> bool: return lists.size() >= 1), "The day's list arrives")
	var list: Dictionary = lists[0][0]
	check(str(list.event) == "xmas_2026" and (list.challenges as Array).size() == 3, "During Christmas the state names the event")
	check_eq(str(list.challenges[2].id), "daily_xmas_shootout", "and its challenge is the third")
	var plain := DailyRules.pick(server.daily.pool.challenges, DailyRules.day_of(now[0]))
	check(str(list.challenges[0].id) == String(plain[0].challenge_id) and str(list.challenges[1].id) == String(plain[1].challenge_id),
			"the first two are the day's usual ones")

	# ×1.5 for Ném bóng, cut by the cap.
	var day := DailyRules.day_of(now[0])
	server.drl.on_round(a_id, "basketball_shootout", {"row_id": 1})
	check_eq(server.accounts.drl_on_day(account, day, [DrlRules.MINIGAME]), 3, "A Ném bóng round gives 2 × 1.5 = 3")
	server.drl.on_round(a_id, "piano", {"row_id": 2})
	check_eq(server.accounts.drl_on_day(account, day, [DrlRules.MINIGAME]), 5, "a piano round the usual 2")
	server.accounts.add_drl_event(account, DrlRules.MINIGAME, "filler", 14, day, now[0])
	server.drl.on_round(a_id, "basketball_shootout", {"row_id": 3})
	check_eq(server.accounts.drl_on_day(account, day, [DrlRules.MINIGAME]), DrlRules.MINIGAME_DAY_CAP, "×1.5 still stops at the cap")

	# The event challenge gives the Santa hat, kept after the event.
	check(not server.progress.state_of(a_id).items.has(&"item_santa_hat"), "No hat before the challenge")
	var states := record(net_a.drl_received)
	server.accounts.add_score(account, "basketball_shootout", 30, 0.6, JSON.stringify({"makes": 10}), now[0])
	server.drl.on_round(a_id, "basketball_shootout", {"row_id": 4})
	check(server.progress.state_of(a_id).items.has(&"item_santa_hat"), "The event challenge done gives the Santa hat")
	server.drl.on_round(a_id, "basketball_shootout", {"row_id": 5})
	var told := func() -> Array:
		return states.map(func(args: Array) -> Array: return args[0].get("event_items", [])).filter(func(ids: Array) -> bool: return not ids.is_empty())
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return not told.call().is_empty() and (states.back()[0].event_items as Array).is_empty()), "Both rounds are answered")
	check_eq(told.call(), [["item_santa_hat"]], "and the first one's answer alone names the hat")
	now[0] = XMAS_START + 20 * DAY
	server._refresh_daily(a_id)
	check(await NetTestSupport.wait_until(self, func() -> bool: return int(lists.back()[0].day) == DailyRules.day_of(now[0])),
			"After the event a new day's list comes")
	check(str(lists.back()[0].event).is_empty() and str(lists.back()[0].challenges[2].id) != "daily_xmas_shootout",
			"with no event and the usual third challenge")
	check(server.progress.state_of(a_id).items.has(&"item_santa_hat"), "and the hat is kept")

	# A forced event runs out of season (dev).
	server.daily.forced_event = &"xmas_2026"
	check(server.daily.active_event(now[0]) != null, "--event-now runs the event out of season")
	NetTestSupport.cleanup(server, [a])
	await ticks(2)
