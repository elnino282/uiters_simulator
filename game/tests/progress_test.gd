extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/progress_test.gd
## G5, PD-048: the first quest's progress lives on the server. AccountStore schema 2 (progress_json, migrated from a
## schema 1 file); GameState progress JSON; ServerProgress replaying reported events (out of order ones change
## nothing); the card's lanyard and the explicitly equipped polo seen by another player mid-session; `away` hiding
## a player inside an interior; the polo allowed in a saved profile only once owned; logging in again gives the same
## step and items; and the shell sending its quest events and taking the server's progress. SEC-M4: a talk or a visit
## counts only in the target's level and close to it (ServerProgress.SPOTS, kept equal to the level scenes); a visit
## reported right after a level change (Đi nhanh to the piano) waits for the first position there.
## PX-09: a game the server saved ends a step that accepts any; clients cannot report one.

const GAME_SCENE := "res://scenes/main/game.tscn"
const V1_DB := "user://test_progress_v1.db"
const TEST_SETTINGS := "user://test_progress_settings.cfg"
const QUEST_ID := &"quest_orientation_day"
const CAMPUS_LEVEL := "res://data/levels/level_campus.tres"


func run_tests() -> void:
	_test_state_json()
	_test_store()
	_test_spots()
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


## SEC-M4: every quest giver and target and every place of the exploration list has a spot, and each spot is where its
## NPC, gate check or location trigger stands in its level's scene.
func _test_spots() -> void:
	var progress := ServerProgress.new(null, null, null, [load("res://data/quests/quest_orientation_day.tres") as QuestDefinition],
			[] as Array[ItemDefinition])
	var wanted: Array[StringName] = []
	for quest in progress.quests:
		wanted.append(quest.giver_id)
		for objective in quest.objectives:
			if objective.kind != QuestObjective.Kind.EQUIP:
				wanted.append_array(objective.targets())
	wanted.append_array(progress.places.names.keys())
	for id in wanted:
		check(ServerProgress.SPOTS.has(id), "The server knows where %s is" % id)
	var scenes := {}
	for id: StringName in ServerProgress.SPOTS:
		var level: StringName = ServerProgress.SPOTS[id][0]
		if not scenes.has(level):
			var path := CAMPUS_LEVEL if level == &"" else "res://data/levels/%s.tres" % level
			scenes[level] = ((load(path) as LevelDefinition).scene as PackedScene).instantiate()
		var found := _scene_spot(scenes[level], id)
		check(found.size() == 1 and (found[0] as Vector2).distance_to(ServerProgress.SPOTS[id][1]) <= 1.0,
				"%s's spot is where the scene has it (%s)" % [id, found])
	for scene: Node in scenes.values():
		scene.free()


## The positions in `scene` of the NPC, the interactable subject, the location trigger or the court `id`.
func _scene_spot(scene: Node, id: StringName) -> Array:
	var found := []
	var courts := []  # a court without a location trigger counts from its entry (Đi nhanh, PX-17)
	var stack: Array[Node] = [scene]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		stack.append_array(node.get_children())
		var named := (node is NPC and (node as NPC).interactive and (node as NPC).definition != null and (node as NPC).definition.npc_id == id) \
				or (node is Interactable and not node.get_parent() is NPC and (node as Interactable).subject_id == id) \
				or (node is LocationTrigger and (node as LocationTrigger).location_id() == id)
		var court := node is MinigameEntry and (node as MinigameEntry).court_id == id
		if named or court:
			var at := Transform2D.IDENTITY
			var step: Node = node
			while step != scene:
				if step is Node2D:
					at = (step as Node2D).transform * at
				step = step.get_parent()
			(found if named else courts).append(at.origin)
	return found if not found.is_empty() else courts


## Puts A's local player and its node on the server at `where` in the level it is in (the server takes a jump in small
## steps only, NetMovementRules), and waits for the server to keep it.
func _place(client: Dictionary, server: NetServer, peer: int, where: Vector2) -> bool:
	(client.player as Node2D).position = where
	var node := server.lobby.room(server.room_of(peer)).player_node(peer)
	node.net_position = where
	return await NetTestSupport.wait_until(self, func() -> bool: return node.net_position.distance_to(where) < 1.0)


## A changes level (&"" the campus) standing at `where` there, and the server has it there (in a shared level the first
## position is taken as it is; back on the campus A stands where it left it).
func _enter(client: Dictionary, server: NetServer, peer: int, level: StringName, where: Vector2) -> bool:
	(client.player as Node2D).position = where
	(client.net as NetClient).set_level(level)
	return await NetTestSupport.wait_until(self, func() -> bool:
		var node := server.lobby.room(server.room_of(peer)).player_node(peer)
		return node.level_id == level and node.net_position.distance_to(where) < 1.0)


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

	# SEC-M4: the card step reported from the campus, or in Tòa A but far from An, gives nothing; visits far from the
	# place are not saved either.
	net_a.report_quest_event(QuestTracker.TALKED_TO, &"npc_guide_an")
	check(await _wait_reply(received, 4), "A talk with An reported from the gate is answered")
	check(not _progress(received).has_student_card and _progress(received).step_of(QUEST_ID) == 1, "and gives no card")
	net_a.report_quest_event(QuestTracker.VISITED, &"loc_nha_xe")
	net_a.report_quest_event(QuestTracker.VISITED, &"loc_gate_a_arrival")
	check(await _wait_reply(received, 6), "Visits reported far from the places are answered")
	check(_progress(received).visited.is_empty(), "and not saved")
	check(await _place(a, server, a_id, Vector2(-4, -140)), "A walks to the arrival area")
	net_a.report_quest_event(QuestTracker.VISITED, &"loc_gate_a_arrival")
	check(await _wait_reply(received, 7), "A visit at the place is answered")
	check_eq(_progress(received).visited, [&"loc_gate_a_arrival"] as Array[StringName], "and saved")
	check(await _enter(a, server, a_id, &"level_toa_a", Vector2(800, 624)), "A goes into Tòa A and stands at its door")
	net_a.report_quest_event(QuestTracker.TALKED_TO, &"npc_guide_an")
	check(await _wait_reply(received, 8), "A talk with An reported from the door is answered")
	check(not _progress(received).has_student_card, "and gives no card")
	check(await _place(a, server, a_id, Vector2(528, 566)), "A walks to the card desk")
	latest = received.back()
	received.clear()
	received.append(latest)

	net_a.report_quest_event(QuestTracker.TALKED_TO, &"npc_guide_an")
	check(await _wait_reply(received, 2), "The card event is answered")
	check(_progress(received).has_student_card and not _progress(received).has_admission_letter, "The server gives the card for the letter")
	check(AvatarLook.from_json(received.back()[1], server.login.catalog).lanyard, "and sends the look with the lanyard")
	check(AvatarLook.from_json(str(server.accounts.player(account_id).avatar_json), server.login.catalog).lanyard, "which the database keeps")
	check(await NetTestSupport.wait_until(self, func() -> bool:
		var node: RemotePlayer = seen_by_b.call()
		return node != null and node.paperdoll().look.lanyard), "B sees A's lanyard mid-session")

	check(await _enter(a, server, a_id, &"", Vector2(-4, -140)), "A comes back out to the campus")
	check(await NetTestSupport.wait_until(self, func() -> bool: return (seen_by_b.call() as RemotePlayer).visible), "where B sees A")
	net_a.set_away(true)
	check(await NetTestSupport.wait_until(self, func() -> bool: return not (seen_by_b.call() as RemotePlayer).visible), "A goes inside: B no longer sees A")
	net_a.set_away(false)
	check(await NetTestSupport.wait_until(self, func() -> bool: return (seen_by_b.call() as RemotePlayer).visible), "A comes out: B sees A again")

	check(await _enter(a, server, a_id, &"level_toa_a", Vector2(552, 566)), "A goes back into Tòa A, to Huy at the desk")
	net_a.report_quest_event(QuestTracker.TALKED_TO, &"npc_desk_staff")
	check(await _wait_reply(received, 3), "The polo event is answered")
	check(_progress(received).status_of(QUEST_ID) == GameState.QuestStatus.ACTIVE and _progress(received).step_of(QUEST_ID) == 3, "The server moves on to the piano step")
	check(_progress(received).items.has(&"item_uit_shirt") and _progress(received).items.has(&"item_freshman_cap"), "with the polo and the cap")
	check(AvatarLook.from_json(received.back()[1], server.login.catalog).get_id(&"top") == &"tee",
			"The server grants the polo without changing the saved shirt")
	var read_by_b := record((b.net as NetClient).system_message)
	# PX-09: a game is counted by the server alone; a client that says it played one gets no answer.
	net_a.report_quest_event(QuestTracker.PLAYED, &"")
	server.progress.played(net_b.api.get_unique_id())
	await ticks(10)
	check_eq([received.size(), server.progress.state_of(a_id).step_of(QUEST_ID), server.progress.state_of(net_b.api.get_unique_id()).step_of(QUEST_ID)],
			[3, 3, 0], "A game a client claims ends nothing, nor does a saved one before the last step")
	# Đi nhanh to the piano from the campus (QuickTravel): the level change, then the visit of the piano's trigger the
	# player is placed in, before its first position there; the server must judge the visit where the player stands.
	check(await _enter(a, server, a_id, &"", Vector2(-4, -140)), "A goes out to the campus")
	(a.player as Node2D).position = Vector2(664, 520)
	net_a.set_level(&"level_toa_a")
	net_a.report_quest_event(QuestTracker.VISITED, &"loc_toa_a_piano")
	check(await _wait_reply(received, 4), "Đi nhanh to the piano: the visit is answered")
	check(_progress(received).status_of(QUEST_ID) == GameState.QuestStatus.COMPLETED, "The quest is complete on the server")
	var uiter_line: String = ChatRules.UITER_FORMAT % "Minh Khoa"
	check(await NetTestSupport.wait_until(self, func() -> bool: return read_by_b.any(func(e: Array) -> bool: return e[0] == uiter_line)),
			"PX-01: the room reads that A became a Uiter")
	net_a.report_quest_event(QuestTracker.VISITED, &"loc_toa_a_piano")
	check(await _wait_reply(received, 5), "The visit again is answered")
	check_eq(read_by_b.filter(func(e: Array) -> bool: return e[0] == uiter_line).size(), 1, "and the room reads it once")
	check((seen_by_b.call() as RemotePlayer).paperdoll().look.get_id(&"top") == &"tee", "B still sees A's original shirt")
	net_a.save_profile("Minh Khoa", &"major_se", AvatarLook.new().to_json().replace("tee", "uit_polo"))
	check(await NetTestSupport.wait_until(self, func() -> bool: return saved.size() == 2), "Once owned, the polo may be saved")
	check(AvatarLook.from_json(saved.back()[2], server.login.catalog).lanyard, "and the lanyard stays with the card")
	check(await NetTestSupport.wait_until(self, func() -> bool:
		var node: RemotePlayer = seen_by_b.call()
		return node != null and node.paperdoll().look.get_id(&"top") == &"uit_polo"), "B sees A in the polo after equipping it")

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
	game.room_screen.join_requested.emit("Thu Ha", RoomRules.PUBLIC_CODE)
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return server.room_of(peer) == RoomRules.PUBLIC_CODE and server.lobby.room(RoomRules.PUBLIC_CODE).player_node(peer) != null),
			"and joins the shared room at the gate")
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
	# PX-09: at the last step a game the server saved ends the quest, and the shell celebrates it.
	next.room_screen.join_requested.emit("Thu Ha", RoomRules.PUBLIC_CODE)
	peer = next.net.api.get_unique_id()
	check(await NetTestSupport.wait_until(self, func() -> bool: return server.room_of(peer) == RoomRules.PUBLIC_CODE), "It joins the room")
	server.progress.state_of(peer).quest_step[QUEST_ID] = 3
	server.progress.send_progress(peer)
	check(await NetTestSupport.wait_until(self, func() -> bool: return next.gameplay.state.step_of(QUEST_ID) == 3), "The piano step is current")
	var finished := record(next.gameplay.quest_tracker.quest_completed)
	server.scores.round_recorded.emit(peer, PoolScoreGame.GAME, {"row_id": 1, "new_record": false, "won": false})
	check(await NetTestSupport.wait_until(self, func() -> bool: return finished.size() == 1), "A saved round of pool ends it in the shell")
	check_eq(server.progress.state_of(peer).status_of(QUEST_ID), GameState.QuestStatus.COMPLETED, "and on the server")
	server.match_hub.pool.match_saved.emit(7, [{"peer_id": peer, "account_id": 1, "won": true}])
	await ticks(5)
	check_eq(finished.size(), 1, "The next game says nothing more")
	next.net.disconnect_from_server()
	next.queue_free()
	server.stop()
	server.queue_free()
	await ticks(2)
