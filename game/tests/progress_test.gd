extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/progress_test.gd
## G5, PD-048: the first quest's progress lives on the server. AccountStore schema 2 (progress_json, migrated from a
## schema 1 file); GameState progress JSON; ServerProgress replaying reported events (out of order ones change
## nothing); the card's lanyard and the polo stored in the look and seen by another player mid-session; `away` hiding
## a player inside an interior; the polo allowed in a saved profile only once owned; logging in again gives the same
## step and items; and the shell sending its quest events and taking the server's progress.

const GAME_SCENE := "res://scenes/main/game.tscn"
const V1_DB := "user://test_progress_v1.db"
const TEST_SETTINGS := "user://test_progress_settings.cfg"
const QUEST_ID := &"quest_orientation_day"


func run_tests() -> void:
	_test_state_json()
	_test_store()
	await _test_server()
	await _test_shell()
	for path in [V1_DB, TEST_SETTINGS]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _test_state_json() -> void:
	var state := GameState.new()
	state.items.append(GameState.STUDENT_CARD)
	state.set_flag(&"map_unlocked")
	state.quest_status[QUEST_ID] = GameState.QuestStatus.ACTIVE
	state.quest_step[QUEST_ID] = 2
	state.record(QuestTracker.VISITED, &"loc_x")
	var copy := GameState.new()
	check(copy.apply_progress_json(state.to_progress_json()), "Progress JSON reads back")
	check(copy.items == state.items and copy.has_flag(&"map_unlocked"), "Items and flags survive")
	check(copy.status_of(QUEST_ID) == GameState.QuestStatus.ACTIVE and copy.step_of(QUEST_ID) == 2, "Quest status and step survive")
	check_eq(copy.count_of(QuestTracker.VISITED, &"loc_x"), 0, "Event counts are not kept")
	check(not copy.apply_progress_json("") and not copy.apply_progress_json("[1]"), "Text that is not progress is refused")
	check_eq(copy.step_of(QUEST_ID), 2, "and leaves the state alone")
	check(copy.apply_progress_json('{"items":["item_x"],"flags":["no_such_flag"],"quest_status":{"q":9}}'), "Odd entries are tolerated")
	check(not copy.flags.has(&"no_such_flag") and copy.status_of(&"q") == GameState.QuestStatus.COMPLETED, "unknown flags dropped, statuses clamped")


func _test_store() -> void:
	var store := AccountStore.new()
	check(store.open(AccountStore.MEMORY), "A new database opens")
	check_eq(store.schema_version(), AccountStore.SCHEMA_VERSION, "at the current schema (3 since G6b)")
	var account := store.find_or_create("dev:lan", "Lan")
	check_eq(str(store.player(account.id).progress_json), "", "A new account has no progress")
	store.set_progress(account.id, '{"items":[]}')
	check_eq(str(store.player(account.id).progress_json), '{"items":[]}', "Progress is saved")
	store.close()

	# A schema 1 file from G3/G4 keeps its accounts.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(V1_DB))
	var db: Object = ClassDB.instantiate(&"SQLite")
	db.set(&"path", ProjectSettings.globalize_path(V1_DB))
	db.set(&"verbosity_level", 0)
	db.call(&"open_db")
	db.call(&"query", "CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL)")
	db.call(&"query", "INSERT INTO meta (key, value) VALUES ('schema_version', '1')")
	db.call(&"query", "CREATE TABLE players (id INTEGER PRIMARY KEY AUTOINCREMENT, google_sub TEXT NOT NULL UNIQUE, name TEXT NOT NULL DEFAULT '', major TEXT NOT NULL DEFAULT '', avatar_json TEXT NOT NULL DEFAULT '', created_at TEXT NOT NULL)")
	db.call(&"query", "INSERT INTO players (google_sub, name, avatar_json, created_at) VALUES ('google:1', 'Cũ', '{}', '2026-11-15')")
	db.call(&"close_db")
	var old := AccountStore.new()
	check(old.open(V1_DB), "A schema 1 file opens")
	check_eq(old.schema_version(), AccountStore.SCHEMA_VERSION, "and is migrated to the current schema")
	var row := old.find_or_create("google:1", "")
	check(not row.is_new and row.name == "Cũ" and row.avatar_json == "{}", "Its account is kept")
	check_eq(str(old.player(row.id).progress_json), "", "with empty progress")
	old.close()


## The latest progress a client received, parsed.
func _progress(received: Array) -> GameState:
	var state := GameState.new()
	if not received.is_empty():
		state.apply_progress_json(received.back()[0])
	return state


func _wait_reply(received: Array, count: int) -> bool:
	return await NetTestSupport.wait_until(self, func() -> bool: return received.size() >= count)


func _test_server() -> void:
	var server := NetTestSupport.start_server(self)
	var a: Dictionary = NetTestSupport.make_client(self, "A")
	var b: Dictionary = NetTestSupport.make_client(self, "B")
	var net_a := a.net as NetClient
	var net_b := b.net as NetClient
	var received := record(net_a.progress_received)
	for net: NetClient in [net_a, net_b]:
		net.connect_to(NetTestSupport.url(server))
	check(await NetTestSupport.wait_until(self, func() -> bool: return net_a.is_online() and net_b.is_online()), "Two clients connect")
	check(await NetTestSupport.login(self, a, "Minh Khoa"), "A logs in")
	check(await _wait_reply(received, 1), "and receives its progress")
	check(_progress(received).status_of(QUEST_ID) == GameState.QuestStatus.ACTIVE and _progress(received).step_of(QUEST_ID) == 0, "A new account starts the quest at the gate")
	var saved := record(net_a.profile_saved)
	var refused := record(net_a.profile_refused)
	net_a.save_profile("Minh Khoa", &"major_se", AvatarLook.new().to_json())
	check(await NetTestSupport.wait_until(self, func() -> bool: return saved.size() == 1), "A saves a character")
	check(await NetTestSupport.login(self, b, "Bao Ngoc"), "B logs in")
	net_a.join("Minh Khoa", RoomRules.PUBLIC_CODE)
	net_b.join("Bao Ngoc", RoomRules.PUBLIC_CODE)
	var a_id := net_a.api.get_unique_id()
	var seen_by_b := func() -> RemotePlayer:
		return net_b.room.player_node(a_id) if net_b.room != null else null
	check(await NetTestSupport.wait_until(self, func() -> bool: return seen_by_b.call() != null), "B sees A in the room")
	var account_id := server.login.account_of(a_id)
	# Entering the room gives the Năm 1 gear (G12b), which comes as one more progress: count the replies from here.
	check(await NetTestSupport.wait_until(self, func() -> bool: return received.size() >= 2), "Entering the room sends the Năm 1 gear")
	var latest: Array = received.back()
	received.clear()
	received.append(latest)

	net_a.report_quest_event(QuestTracker.TALKED_TO, &"npc_guide_an")
	check(await _wait_reply(received, 2), "An out-of-order event is answered")
	check(_progress(received).step_of(QUEST_ID) == 0 and not _progress(received).has_student_card, "and changes nothing: no card before the gate")
	net_a.report_quest_event(QuestTracker.TALKED_TO, &"npc_gate_guard")
	check(await _wait_reply(received, 3), "The gate event is answered")
	check_eq(_progress(received).step_of(QUEST_ID), 1, "The server moves on to the card step")
	var stored := GameState.new()
	stored.apply_progress_json(str(server.accounts.player(account_id).progress_json))
	check(stored.step_of(QUEST_ID) == 1 and stored.has_flag(&"map_unlocked"), "and saves it in the database")
	net_a.save_profile("Minh Khoa", &"major_se", AvatarLook.new().to_json().replace("tee", "uit_polo"))
	check(await NetTestSupport.wait_until(self, func() -> bool: return refused.size() == 1), "The polo is refused before it is owned")

	net_a.report_quest_event(QuestTracker.TALKED_TO, &"npc_guide_an")
	check(await _wait_reply(received, 4), "The card event is answered")
	check(_progress(received).has_student_card and not _progress(received).has_admission_letter, "The server gives the card for the letter")
	check(AvatarLook.from_json(received.back()[1], server.login.catalog).lanyard, "and sends the look with the lanyard")
	check(AvatarLook.from_json(str(server.accounts.player(account_id).avatar_json), server.login.catalog).lanyard, "which the database keeps")
	check(await NetTestSupport.wait_until(self, func() -> bool:
		var node: RemotePlayer = seen_by_b.call()
		return node != null and node.paperdoll().look.lanyard), "B sees A's lanyard mid-session")

	net_a.set_away(true)
	check(await NetTestSupport.wait_until(self, func() -> bool: return not (seen_by_b.call() as RemotePlayer).visible), "A goes inside: B no longer sees A")
	net_a.set_away(false)
	check(await NetTestSupport.wait_until(self, func() -> bool: return (seen_by_b.call() as RemotePlayer).visible), "A comes out: B sees A again")

	net_a.report_quest_event(QuestTracker.TALKED_TO, &"npc_desk_staff")
	check(await _wait_reply(received, 5), "The polo event is answered")
	check(_progress(received).status_of(QUEST_ID) == GameState.QuestStatus.ACTIVE and _progress(received).step_of(QUEST_ID) == 3, "The server moves on to the piano step")
	check(_progress(received).items.has(&"item_uit_shirt") and _progress(received).items.has(&"item_freshman_cap"), "with the polo and the cap")
	net_a.report_quest_event(QuestTracker.VISITED, &"loc_toa_a_piano")
	check(await _wait_reply(received, 6), "The piano visit is answered")
	check(_progress(received).status_of(QUEST_ID) == GameState.QuestStatus.COMPLETED, "The quest is complete on the server")
	check(await NetTestSupport.wait_until(self, func() -> bool:
		var node: RemotePlayer = seen_by_b.call()
		return node != null and node.paperdoll().look.get_id(&"top") == &"uit_polo"), "B sees A in the polo")
	net_a.save_profile("Minh Khoa", &"major_se", AvatarLook.new().to_json().replace("tee", "uit_polo"))
	check(await NetTestSupport.wait_until(self, func() -> bool: return saved.size() == 2), "Once owned, the polo may be saved")
	check(AvatarLook.from_json(saved.back()[2], server.login.catalog).lanyard, "and the lanyard stays with the card")

	# Leave and come back: same step, same things.
	net_a.disconnect_from_server()
	(a.holder as Node).free()
	await NetTestSupport.wait_until(self, func() -> bool: return not server.login.is_logged_in(a_id))
	check(server.progress.state_of(a_id) == null, "The server drops the progress of a peer that left")
	check_eq(server.progress._players.size(), 1, "and holds only B's")
	var again: Dictionary = NetTestSupport.make_client(self, "A2")
	var net_again := again.net as NetClient
	var received_again := record(net_again.progress_received)
	net_again.connect_to(NetTestSupport.url(server))
	check(await NetTestSupport.wait_until(self, func() -> bool: return net_again.is_online()), "A connects again")
	check(await NetTestSupport.login(self, again, "Minh Khoa"), "and logs in")
	check(await _wait_reply(received_again, 1), "and gets its progress")
	var back := _progress(received_again)
	check(back.status_of(QUEST_ID) == GameState.QuestStatus.COMPLETED and back.has_student_card and back.items.has(&"item_uit_shirt"), "The completed quest and its items come back")
	check_eq(server.progress._players.size(), 2, "read from the database into a new copy: one per logged-in peer")
	NetTestSupport.cleanup(server, [b, again])
	await ticks(2)


func _test_shell() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	var server := NetTestSupport.start_server(self)
	var game := (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	game.net.server_url = NetTestSupport.url(server)
	root.add_child(game)
	check(await NetTestSupport.login_shell(self, game, "Thu Ha"), "The shell logs in")
	var peer := game.net.api.get_unique_id()
	check(await NetTestSupport.wait_until(self, func() -> bool: return server.progress.state_of(peer) != null), "The server holds the player's progress")
	game.gameplay._on_dialogue_finished(&"npc_gate_guard")
	check(await NetTestSupport.wait_until(self, func() -> bool: return server.progress.state_of(peer).step_of(QUEST_ID) == 1), "The shell reports the gate event to the server")
	game.gameplay._on_location_entered(&"loc_cafe_voi")
	await ticks(10)
	check_eq(server.progress.state_of(peer).step_of(QUEST_ID), 1, "Events that move no quest are not sent")
	game.net.disconnect_from_server()
	game.queue_free()
	await NetTestSupport.wait_until(self, func() -> bool: return not server.login.is_logged_in(peer))

	var next := (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	next.settings_path = TEST_SETTINGS
	next.net.server_url = NetTestSupport.url(server)
	root.add_child(next)
	check_eq(next.gameplay.state.step_of(QUEST_ID), 0, "A fresh shell starts at the gate")
	check(await NetTestSupport.login_shell(self, next, "Thu Ha"), "and logs in again")
	check(await NetTestSupport.wait_until(self, func() -> bool: return next.gameplay.state.step_of(QUEST_ID) == 1), "The server's progress puts it on the card step")
	check(next.gameplay.state.has_flag(&"map_unlocked"), "with the map unlocked")
	check((next.quest_hud as QuestHud).text.contains("Vào tòa A nhận thẻ sinh viên"), "and the card step on the quest card")
	check(next.gameplay.objective_pointer.target == next.level_host.facade().exits[0], "and the guidance at the Tòa A door")
	next.net.disconnect_from_server()
	next.queue_free()
	server.stop()
	server.queue_free()
	await ticks(2)
