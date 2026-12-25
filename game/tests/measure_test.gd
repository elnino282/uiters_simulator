extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/measure_test.gd
## PX-49 (PD-122): the server's anonymous measurements. ServerMeasure alone: one line for each visit, what it holds and
## what it never holds, bad client reports, the person's ID that lasts a day, files of 90 days, a folder that cannot be
## written. Then a real server and shells: open, login, campus, quest step, game, link, room, frame rate.

const DIR := "user://test_measure"
const TEST_SETTINGS := "user://test_measure_settings.cfg"
const GAME_SCENE := "res://scenes/main/game.tscn"
## Monday 2026-11-16 09:00 in Vietnam.
const MORNING := 1794794400
const KEYS := ["p", "len", "load", "link", "asked", "login", "campus", "from", "steps", "plays", "first_play", "room", "fps", "ping", "ping95"]

var _now := MORNING


func run_tests() -> void:
	_clear()
	_test_lines()
	_test_reports()
	_test_people_and_days()
	_test_off()
	await _test_wiring()
	await _test_server()
	_clear()


func _clear() -> void:
	if DirAccess.dir_exists_absolute(DIR):
		for file in DirAccess.get_files_at(DIR):
			DirAccess.remove_absolute(DIR.path_join(file))
		DirAccess.remove_absolute(DIR)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


func _measure() -> ServerMeasure:
	var measure := ServerMeasure.new(DIR)
	measure.clock = func() -> int: return _now
	return measure


## The lines written on `date`, parsed.
func _lines(date: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for text in FileAccess.get_file_as_string(DIR.path_join(date + ".jsonl")).split("\n", false):
		out.append(JSON.parse_string(text))
	return out


func _test_lines() -> void:
	_now = MORNING
	var measure := _measure()
	measure.opened(7)
	measure.report(7, NetLobby.MEASURE, '{"load": 8200, "link": "match"}')
	_now += 20
	measure.login_asked(7)
	_now += 5
	measure.login_asked(7)
	measure.logged_in(7, 1, 0)
	_now += 10
	measure.in_room(7)
	measure.counted([7, 8])
	_now += 40
	measure.quest_step(7, 1)
	_now += 30
	measure.quest_step(7, 3)
	measure.play_started(7, "pingpong_npc")
	_now += 60
	measure.play_finished(7, "pingpong_npc")
	measure.play_started(7, "pingpong_npc")
	measure.played(7, ServerMeasure.ONLINE)
	measure.report(7, NetLobby.MEASURE, '{"fps": 58, "ping": 45, "ping95": 130}')
	measure.in_room(7)
	check(not DirAccess.dir_exists_absolute(DIR), "Nothing is written while the visit goes on")
	measure.closed(7)
	measure.closed(7)
	var lines := _lines("2026-11-16")
	check_eq(lines.size(), 1, "A visit is one line")
	var line := lines[0]
	check_eq([line.load, line.link, line.fps, line.ping, line.ping95], [8200.0, "match", 58.0, 45.0, 130.0], "with what the client told")
	check_eq([line.asked, line.login, line.campus, line.len], [20.0, 25.0, 35.0, 165.0], "the seconds to each step and in all")
	check_eq([line.from, line.steps], [0.0, {"1": 75.0, "2": 105.0, "3": 105.0}], "the quest's steps")
	check_eq([line.plays, line.first_play], [{"pingpong_npc": [2.0, 1.0], "online": [1.0, 1.0]}, 105.0], "the games started and finished")
	check_eq(line.room, 2.0, "and how many people were in the room")
	check(line.keys().all(func(key: String) -> bool: return KEYS.has(key)), "and nothing else")
	measure.opened(8)
	_now += 9
	measure.closed(8)
	check_eq(_lines("2026-11-16")[1], {"p": "", "len": 9.0}, "Someone who leaves at the login screen is nobody")


func _test_reports() -> void:
	var measure := _measure()
	measure.opened(1)
	for bad: String in ["", "no", "[1]", '{"load": "x", "link": "http://a", "fps": null}', '{"fps": 58, "note": "%s"}' % "x".repeat(200)]:
		_now += 60
		measure.report(1, NetLobby.MEASURE, bad)
	_now += 60
	measure.report(1, String(QuestTracker.VISITED), '{"fps": 5}')
	measure.report(2, NetLobby.MEASURE, '{"fps": 5}')
	measure.report(1, NetLobby.MEASURE, '{"load": -4, "note": "hello"}')
	measure.report(1, NetLobby.MEASURE, '{"load": 900}')
	measure.closed(1)
	measure.opened(3)
	measure.report(3, NetLobby.MEASURE, '{"ping": -5, "ping95": 1e12}')
	measure.closed(3)
	check_eq(_lines("2026-11-16")[-1], {"p": "", "len": 0.0, "ping": 0.0, "ping95": float(ServerMeasure.PING_MAX_MS)}, "A ping stays in its range")
	var line: Dictionary = _lines("2026-11-16")[-2]
	check_eq(line.keys(), ["len", "load", "p"], "A report cannot put anything of its own in the line")
	check_eq(line.load, 0.0, "a number stays in its range, the first loading time counts")
	measure.opened(1)
	for i in 20:
		measure.report(1, NetLobby.MEASURE, '{"fps": %d}' % (i + 1))
	measure.closed(1)
	check_eq(_lines("2026-11-16")[-1].fps, ServerMeasure.REPORT_BURST, "Reports are limited")


func _test_people_and_days() -> void:
	_now = MORNING
	var measure := _measure()
	var visit := func(peer: int, account: int) -> String:
		measure.opened(peer)
		measure.logged_in(peer, account, 4)
		measure.closed(peer)
		return str(_lines(ServerMeasure.date_of(DailyRules.day_of(_now)))[-1].p)
	var first: String = visit.call(1, 41)
	check(first.length() == 12 and first != "41", "A person is a random ID")
	check_eq(visit.call(2, 41), first, "the same all day")
	check(visit.call(3, 42) != first, "someone else's differs")
	_now += DailyRules.DAY
	check(visit.call(4, 41) != first, "and tomorrow it is another one")
	check_eq(DirAccess.get_files_at(DIR), PackedStringArray(["2026-11-16.jsonl", "2026-11-17.jsonl"]), "Each day has its file")
	var other := FileAccess.open(DIR.path_join("notes.txt"), FileAccess.WRITE)
	other.close()
	var cleanup := ServerCleanup.new(AccountStore.new())
	cleanup.accounts.open(AccountStore.MEMORY)
	cleanup.measure = measure
	cleanup.run(MORNING + 89 * DailyRules.DAY)
	check(FileAccess.file_exists(DIR.path_join("2026-11-16.jsonl")), "A file is kept 90 days")
	cleanup.run(MORNING + 90 * DailyRules.DAY)
	check_eq(DirAccess.get_files_at(DIR), PackedStringArray(["2026-11-17.jsonl", "notes.txt"]), "then deleted, and only it")
	cleanup.accounts.close()
	DirAccess.remove_absolute(DIR.path_join("notes.txt"))


func _test_off() -> void:
	var off := ServerMeasure.new("")
	off.opened(1)
	off.logged_in(1, 1, 0)
	off.closed(1)
	off.prune(MORNING)
	var file := FileAccess.open("user://test_measure_file", FileAccess.WRITE)
	file.close()
	var blocked := ServerMeasure.new("user://test_measure_file")
	blocked.opened(1)
	blocked.closed(1)
	check_eq(blocked.dir, "", "A folder that cannot be written turns the measuring off")
	blocked.opened(1)
	blocked.closed(1)
	DirAccess.remove_absolute("user://test_measure_file")


func _test_wiring() -> void:
	var net := NetClient.new()
	net.server_url = ""
	root.add_child(net)
	var wiring := MeasureWiring.new(net, "room")
	var frames := [60]
	wiring.frames_per_second = func() -> int: return frames[0]
	wiring.sample()
	check_eq(wiring.report(), {"fps": -1}, "Outside a room no frame rate is taken")
	net.room_code = RoomRules.PUBLIC_CODE
	for fps: int in [60, 58, 59, 12, 500]:
		frames[0] = fps
		wiring.sample()
	check_eq(wiring.report(), {"fps": 59}, "The median, not the mean; without a ping none is told")
	for ms in range(1, 101):
		net.pinged.emit(ms)
	check_eq(wiring.report(), {"fps": 59, "ping": 50, "ping95": 95}, "The ping's median and 95th percentile")
	net.pinged.emit(999999)
	check_eq(MeasureWiring.percentile(wiring._pings, 1.0), MeasureWiring.PING_MAX, "A huge ping counts as the largest")
	net.free()
	await ticks(1)


func _test_server() -> void:
	_clear()
	var server := NetTestSupport.start_server(self)
	server.measure.dir = DIR
	server.measure.clock = func() -> int: return _now
	_now = MORNING
	var game := (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	game.net.server_url = NetTestSupport.url(server)
	root.add_child(game)
	check(await NetTestSupport.login_shell(self, game, "Minh Khoa"), "A new player logs in")
	_now += 30
	(game.room_screen.get_node("%JoinPublic") as Button).pressed.emit()
	check(await NetTestSupport.wait_until(self, func() -> bool: return game.net.room_code == RoomRules.PUBLIC_CODE), "and joins the room")
	var peer := game.net.api.get_unique_id()
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return server.lobby.room(RoomRules.PUBLIC_CODE).player_node(peer) != null), "The server has the player")
	_now += 10
	server.progress.report(peer, String(QuestTracker.TALKED_TO), "npc_gate_guard")
	game.net.send_measure({"fps": 60})
	check(await NetTestSupport.wait_until(self, func() -> bool: return server.measure._visits[peer].line.has("fps")), "The client's report arrives")
	check_eq(game.gameplay.quest_tracker.active_objective().target_id, server.progress.quests[0].objectives[1].target_id,
			"and is no quest event")
	game.net.disconnect_from_server()
	check(await NetTestSupport.wait_until(self, func() -> bool: return not _lines("2026-11-16").is_empty()), "The connection ends: the line is there")
	var line := _lines("2026-11-16")[0]
	check(int(line.load) == 0 and str(line.p).length() == 12, "with the loading time and the day's person")
	check_eq([line.login, line.campus, line.from, line.steps, line.room, line.fps], [0.0, 30.0, 0.0, {"1": 40.0}, 1.0, 60.0],
			"the login, the campus, the first step, the room and the frame rate")
	check(not FileAccess.get_file_as_string(DIR.path_join("2026-11-16.jsonl")).contains("Khoa"), "No name")
	game.free()
	server.stop()
	server.queue_free()
	await ticks(2)
