extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/game_shell_test.gd
## PD-018: the persistent shell game.tscn holds Gameplay, Net and the gameplay HUD; LevelHost loads the campus level
## and every system binds to the level through its LevelFacade. Reloading the level keeps the GameState, puts the
## player back on the spawn point, and rebinds without keeping connections to the freed level. The NPCs' memory hears
## from the server and the minigames (PX-32). A graduation shows its banner, a deploy's notice only a toast and a chat
## line (OPS-03).

const GAME_SCENE := "res://scenes/main/game.tscn"
const CAMPUS := "res://scenes/main/main.tscn"
const SPAWN := Vector2(-4, 70)
const TEST_SETTINGS := "user://test_game_shell_settings.cfg"

var game: GameShell
var gameplay: GameplayRoot


func run_tests() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	game = (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	root.add_child(game)
	current_scene = game
	await ticks(3)
	gameplay = game.gameplay
	_test_structure()
	_test_binding()
	await _test_reload()
	_test_npc_memory()
	_test_event_item()
	_test_announcements()
	check(true, "Ran to the end")
	game.queue_free()
	await ticks(1)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


func _test_structure() -> void:
	check(game.level_host != null and game.gameplay != null and game.net != null, "The shell resolves LevelHost, Gameplay and Net")
	var level := game.level_host.current
	check(level != null and level.scene_file_path == CAMPUS, "LevelHost holds the campus level")
	check_eq(game.level_host.get_child_count(), 1, "One level at a time")
	var hud := game.get_node("HUD") as CanvasLayer
	var level_hud := level.get_node("HUD") as CanvasLayer
	check(hud.layer > level_hud.layer, "The shell HUD draws above the level HUD (campus map)")
	check_eq(hud.get_child(hud.get_child_count() - 1).name, &"PauseMenu", "PauseMenu is the shell HUD's last child")
	for path in ["Gameplay", "Net", "HUD/PauseMenu", "HUD/DialogueBox"]:
		check(level.get_node_or_null(path) == null, "The level no longer holds " + path)
	check(level.get_node_or_null("HUD/CampusMap") != null, "The generated campus map stays in the level")


func _test_binding() -> void:
	var facade := game.level_host.facade()
	check(facade != null and facade.level_id == &"level_campus", "The campus has its LevelFacade")
	check(gameplay.player == facade.player and gameplay.detector == facade.detector, "Gameplay is bound to the level's player and detector")
	check(gameplay.locations == facade.locations and gameplay.gate == facade.gate, "and to its locations and gate")
	check(gameplay.campus_map == facade.campus_map and gameplay.npcs == facade.npcs, "and to its map and NPCs")
	check(game.net.player == facade.player and game.net.lobby == facade.net_lobby, "Net is bound to the level's player and lobby")
	var view := game.get_node("HUD/SignView") as SignView
	for reader in facade.readable_signs:
		check(reader.read_requested.is_connected(view.show_sign), "A level sign opens the shell's SignView: " + reader.name)
	check(not facade.readable_signs.is_empty(), "The campus lists its stone sign")


func _test_reload() -> void:
	var state := gameplay.state
	var old_level := game.level_host.current
	var tracker := gameplay.quest_tracker
	var listeners := tracker.quest_updated.get_connections().size()
	gameplay.quest_tracker.record_event(QuestTracker.TALKED_TO, &"npc_gate_guard")
	check_eq(state.step_of(&"quest_orientation_day"), 1, "The gate step is done before the reload")
	gameplay.player.global_position = Vector2(300, -900)
	var loads := record(game.level_host.level_loaded)
	var facade := game.level_host.load_level(load(CAMPUS) as PackedScene)
	await ticks(3)
	check_eq(loads.size(), 1, "level_loaded fires once")
	check(not is_instance_valid(old_level) or old_level.is_queued_for_deletion(), "The old level is freed")
	check(gameplay.state == state, "The GameState survives the level change")
	check_eq(state.step_of(&"quest_orientation_day"), 1, "Quest progress survives")
	check(gameplay.player == facade.player and is_instance_valid(gameplay.player), "Gameplay is bound to the new player")
	check_eq(gameplay.player.global_position, SPAWN, "The new level puts the player on the spawn point")
	check_eq(tracker.quest_updated.get_connections().size(), listeners, "No guidance wiring is left over from the old level")
	check(not facade.campus_map.locked, "The new map reads the unlocked flag at once")
	# The prompt and the location triggers work on the new level.
	var binh: NPC = null
	for npc in facade.npcs.get_children():
		if npc is NPC and (npc as NPC).npc_id() == &"npc_student_binh":
			binh = npc
	gameplay.player.global_position = binh.global_position + Vector2(0, 24)
	await ticks(6)
	var prompt := game.get_node("HUD/InteractionPrompt") as InteractionPrompt
	check(prompt.visible and prompt.text.contains("Bình"), "The prompt follows the new level's detector")
	var before := state.count_of(QuestTracker.VISITED, &"loc_cafe_voi")
	gameplay.player.global_position = facade.locations.get_location_anchor(&"loc_cafe_voi").global_position
	await ticks(6)
	check(state.count_of(QuestTracker.VISITED, &"loc_cafe_voi") > before, "The new level's locations are recorded")
	check(game.net.player == facade.player and game.net.lobby == facade.net_lobby, "Net follows the new level")


func _test_npc_memory() -> void:
	const BINH := &"npc_student_binh"
	var memory := gameplay.dialogue.memory
	var facts := memory.facts_for(BINH)
	check(facts.badge == 0 and facts.event_id.is_empty() and facts.match_result.is_empty(), "NPCs: nothing known before the server says it")
	check_eq(facts.period, WallClock.period_of(int(WallClock.vn_now(int(game.clock_panel.clock.call())).hour)), "NPCs: the HUD clock's period")
	game.net.logged_in.emit("Lan", "", false, "")
	game.net.drl_received.emit({"drl": 410, "badge": 3, "mssv": "26990001"})
	game.net.daily_received.emit({"event": "xmas_2026", "challenges": []})
	var games := {&"basketball": game.minigames.basketball, &"football": game.minigames.football, &"badminton": game.minigames.badminton,
			&"pool": game.minigames.pool, &"pingpong": game.minigames.pingpong}
	for id: StringName in games:
		games[id].match_finished.emit(&"court", {"winner": 0, "my_team": 0, "score": [5, 1], "mode": "npc_1v1", "opponent": "Lan Chi"})
		check_eq(memory.facts_for(BINH).words.get("game", ""), NpcMemory.GAME_NAMES[id], "NPCs: a finished match of " + id)
	facts = memory.facts_for(BINH)
	check(facts.badge == 3 and facts.event_id == &"xmas_2026" and facts.match_result == DialogueFacts.WON, "NPCs: the year, the event and the win")
	game.drl.clear()
	game.daily.clear()
	facts = memory.facts_for(BINH)
	check(facts.badge == 0 and facts.event_id.is_empty() and facts.match_result == DialogueFacts.WON,
			"NPCs: out of the room the year and the event are not known; the match on this device still is")
	game.net.logged_in.emit("Minh", "", false, "")
	check(memory.facts_for(BINH).match_result.is_empty(), "NPCs: another login starts without the first one's match")
	game.net.drl_received.emit({"drl": 410, "badge": 3, "mssv": "26990001"})
	check_eq(memory.facts_for(BINH).match_result, DialogueFacts.WON, "NPCs: the first account finds its own again")


## A seasonal event's item (the Santa hat, G12e) comes with the ĐRL state and has its notice.
func _test_event_item() -> void:
	game.toast.seconds = 0.0
	_clear_toast()
	game.net.drl_received.emit({"drl": 418, "badge": 3, "gained": 8, "reasons": [DrlRules.DAILY], "items": [], "event_items": ["item_santa_hat"]})
	var notices: Array[String] = []
	while game.toast.visible:
		notices.append(game.toast.current())
		game.toast._process(1.0)
	check(notices.has(Toast.ITEM_FORMAT % "Mũ Noel"), "The event's item is told (%s)" % [notices])


## Both kinds of line come over the one announcement channel (net.announcement): the deploy's notice, with or without
## seconds left, and a graduation, in this room and elsewhere.
func _test_announcements() -> void:
	var party := game.celebration
	var line := party.find_child("Line", true, false) as Label
	var subtitle := party.find_child("Subtitle", true, false) as Label
	game.toast.seconds = 0.0
	# This player has just graduated (their own line is still to come) when a deploy's notice arrives first.
	game.net.drl_received.emit({"drl": 800, "badge": 5, "mssv": "26990001", "just_graduated": true,
			"items": ["item_grad_gown"]})
	var maintenance := ServerMaintenance.new("", 0)
	maintenance.at = 1060
	maintenance.text = "Trận mới tạm dừng."
	for now: int in [1000, 1060]:
		var notice := maintenance.message(now)
		_clear_toast()
		game.net.announcement.emit(notice, false)
		check(not party.visible, "A deploy's notice is no graduation (%s)" % notice)
		check_eq(game.toast.current(), notice, "it is a toast")
		check(game.chat_panel.log_text().ends_with(notice), "and a chat line")
	var graduation := ChatRules.GRADUATION_FORMAT % "Minh Khoa"
	_clear_toast()
	game.net.announcement.emit(graduation, true)
	check(party.visible and line.text == graduation and party.piece_count() == Celebration.PIECES,
			"A graduation in this room shows the banner and confetti")
	check(subtitle.visible, "and the graduate still reads what went to the wardrobe, after the notice")
	check_eq(game.toast.current(), graduation, "with the toast")
	check(game.chat_panel.log_text().ends_with(graduation), "and the chat line")
	game.net.announcement.emit(graduation, false)
	check(party.visible and party.piece_count() == 0 and not subtitle.visible, "Someone else's, elsewhere: the banner only")
	party.skip()


func _clear_toast() -> void:
	while game.toast.visible:
		game.toast._process(1.0)
