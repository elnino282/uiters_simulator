extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/game_shell_test.gd
## PD-018: the persistent shell game.tscn holds Gameplay, Net and the gameplay HUD; LevelHost loads the campus level
## and every system binds to the level through its LevelFacade. Reloading the level keeps the GameState, puts the
## player back on the spawn point, and rebinds without keeping connections to the freed level.

const GAME_SCENE := "res://scenes/main/game.tscn"
const CAMPUS := "res://scenes/main/main.tscn"
const SPAWN := Vector2(-4, 70)

var game: GameShell
var gameplay: GameplayRoot


func run_tests() -> void:
	game = (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	root.add_child(game)
	current_scene = game
	await ticks(3)
	gameplay = game.gameplay
	_test_structure()
	_test_binding()
	await _test_reload()
	check(true, "Ran to the end")
	game.queue_free()
	await ticks(1)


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
	check_eq(state.status_of(&"quest_orientation_day"), GameState.QuestStatus.COMPLETED, "The quest is done before the reload")
	gameplay.player.global_position = Vector2(300, -900)
	var loads := record(game.level_host.level_loaded)
	var facade := game.level_host.load_level(load(CAMPUS) as PackedScene)
	await ticks(3)
	check_eq(loads.size(), 1, "level_loaded fires once")
	check(not is_instance_valid(old_level) or old_level.is_queued_for_deletion(), "The old level is freed")
	check(gameplay.state == state, "The GameState survives the level change")
	check_eq(state.status_of(&"quest_orientation_day"), GameState.QuestStatus.COMPLETED, "Quest progress survives")
	check(gameplay.player == facade.player and is_instance_valid(gameplay.player), "Gameplay is bound to the new player")
	check_eq(gameplay.player.global_position, SPAWN, "The new level puts the player on the spawn point")
	check_eq(tracker.quest_updated.get_connections().size(), listeners, "No guidance wiring is left over from the old level")
	check(not facade.campus_map.locked, "The new map reads the unlocked flag at once")
	# The prompt and the location triggers work on the new level.
	var chi: NPC = null
	for npc in facade.npcs.get_children():
		if npc is NPC and (npc as NPC).npc_id() == &"npc_student_chi":
			chi = npc
	gameplay.player.global_position = chi.global_position + Vector2(0, 30)
	await ticks(6)
	var prompt := game.get_node("HUD/InteractionPrompt") as InteractionPrompt
	check(prompt.visible and prompt.text.contains("Chi"), "The prompt follows the new level's detector")
	var before := state.count_of(QuestTracker.VISITED, &"loc_cafe_voi")
	gameplay.player.global_position = facade.locations.get_location_anchor(&"loc_cafe_voi").global_position
	await ticks(6)
	check(state.count_of(QuestTracker.VISITED, &"loc_cafe_voi") > before, "The new level's locations are recorded")
	check(game.net.player == facade.player and game.net.lobby == facade.net_lobby, "Net follows the new level")
