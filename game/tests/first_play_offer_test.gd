extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/first_play_offer_test.gd
## The first fun moment (owner, 2026-12-12), offline in the shell: Huy's play offer (data/dialogue/first_play_offer.tres)
## comes only after the student card and the polo, once the reward box closes; Chơi bida, Chơi bóng bàn and Ném bóng move
## the player to that table or court and start a game there at once, at its easiest (PX-09), Để sau keeps the quest
## going, and a game played to its end is its last step as the piano is. Đi nhanh (QuickTravel): every
## target is a spawn of its level and an arrival the server accepts there; the map's rows move the player, and online
## a place in the building the player is in is not offered, a court on the campus is once it was walked to, and before the polo step (QuickTravel.unlocked) nothing is.

const QUEST_ID := &"quest_orientation_day"
const TEST_SETTINGS := "user://test_first_play_offer_settings.cfg"
const OFFER := preload("res://data/dialogue/first_play_offer.tres")

var game: GameShell
var gameplay: GameplayRoot


func run_tests() -> void:
	_test_data()
	_test_targets()
	_test_can_go()
	_test_unlock()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	game = (load("res://scenes/main/game.tscn") as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	root.add_child(game)
	current_scene = game
	await ticks(3)
	gameplay = game.gameplay
	await _test_offer_after_card_and_polo()
	await _test_billiards()
	await _test_table_tennis()
	await _test_later()
	await _test_shootout()
	await _test_map_rows()
	await _test_map_rows_locked()
	await _test_played()
	game.queue_free()
	await ticks(1)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


## The quest keeps its four steps; only the polo step (after the card) has the play offer, whose four choices are
## the two tables, the court and Để sau.
func _test_data() -> void:
	var quest := load("res://data/quests/quest_orientation_day.tres") as QuestDefinition
	check_eq(quest.objectives.map(func(o: QuestObjective) -> StringName: return o.target_id),
			[&"npc_gate_guard", &"npc_guide_an", &"npc_desk_staff", &"loc_toa_a_piano"], "Gate, An (card), Huy (polo), the piano")
	check_eq(quest.objectives.map(func(o: QuestObjective) -> bool: return o.follow_up != null), [false, false, true, false],
			"Only the polo step, after the card, has a follow-up")
	check(quest.objectives[2].follow_up == OFFER, "and it is the first play offer")
	var choices := OFFER.lines[OFFER.lines.size() - 1].choices
	check_eq(choices.map(func(c: DialogueChoice) -> String: return c.text), ["Chơi bida", "Chơi bóng bàn", "Ném bóng", "Để sau"], "Four answers")
	check_eq(choices.map(func(c: DialogueChoice) -> StringName: return c.travel_to), [&"pool", &"pingpong", &"shootout", &""],
			"The two tables and the court, and Để sau goes nowhere")
	for line in (load("res://data/dialogue/an_card.tres") as DialogueData).lines + (load("res://data/dialogue/desk_staff_shirt.tres") as DialogueData).lines:
		check(line.choices.is_empty() and line.text.length() <= 90, "A short pickup-desk line: %s" % line.text)
	check_eq((load("res://data/dialogue/an_card.tres") as DialogueData).lines.size() + (load("res://data/dialogue/desk_staff_shirt.tres") as DialogueData).lines.size(),
			4, "Two lines each for An and Huy")


## Every target is a spawn of its level and one of the level's arrivals on the server, so the first position there is
## taken as it is; a target with a court has that MinigameEntry.
func _test_targets() -> void:
	var shared := load("res://data/net/shared_levels.tres") as SharedLevels
	var host := (load("res://scenes/main/game.tscn") as PackedScene).instantiate().get_node("LevelHost") as LevelHost
	for id: StringName in QuickTravel.TARGETS:
		var definition := host.find_level(QuickTravel.level_of(id))
		check(definition != null, "%s: the shell knows its level" % id)
		var level := definition.scene.instantiate()
		var facade := level.get_node("LevelFacade") as LevelFacade
		var marker := facade.spawn_point(QuickTravel.spawn_of(id))
		check(marker != null, "%s: its level has the spawn '%s'" % [id, QuickTravel.spawn_of(id)])
		if marker != null:
			var at := marker.position + facade.spawns.position
			var arrivals := shared.arrivals_of(QuickTravel.level_of(id)) if definition.level_id != QuestObjective.CAMPUS \
					else PackedVector2Array([NetMovementRules.CAMPUS_ARRIVALS.get(id, Vector2.INF)])
			check(arrivals.has(at), "%s: the spawn is an arrival of the shared level, or the server's court on the campus" % id)
			check_eq(NetMovementRules.place(at, arrivals, NetMovementRules.ARRIVAL_REACH), at,
					"%s: the server takes the first position there as it is" % id)
		var court := QuickTravel.court_of(id)
		if not court.is_empty():
			check(facade.minigame_entries.any(func(e: MinigameEntry) -> bool: return e.court_id == court), "%s: its level has the entry %s" % [id, court])
		level.free()
	host.get_parent().free()


func _test_can_go() -> void:
	check(QuickTravel.can_go(&"pool", &"level_toa_a_f2", false), "Offline a place in the same level can be reached")
	check(not QuickTravel.can_go(&"pingpong", &"level_toa_a_f2", true), "Online it is not offered (the server would slide it)")
	check(QuickTravel.can_go(&"pool", &"level_campus", true), "Online another level is offered")
	check(QuickTravel.can_go(&"football", &"level_campus", true), "and a court from anywhere on the campus (PX-17)")
	check(not QuickTravel.is_known(&"football", [&"loc_basketball_court_1"] as Array[StringName]), "A court waits for a first visit")
	check(QuickTravel.is_known(&"football", [&"loc_football_pitch"] as Array[StringName]) and QuickTravel.is_known(&"pool", [] as Array[StringName]),
			"which opens it; the places inside need none")
	check(not QuickTravel.can_go(&"nowhere", &"level_campus", false), "An unknown target is not")


## The card step brings no offer; the polo step does, after the reward box, with both items already received.
func _test_offer_after_card_and_polo() -> void:
	var state := gameplay.state
	gameplay._on_dialogue_finished(&"npc_gate_guard")
	gameplay._on_dialogue_finished(&"npc_guide_an")
	await ticks(3)
	check(state.has_student_card and gameplay.dialogue.subject_id() == &"npc_desk_staff" and not game.reward_dialog.visible,
			"After the card Huy goes on (PX-08); nothing is offered yet")
	gameplay.dialogue.advance()
	gameplay.dialogue.advance()
	await ticks(3)
	check(game.reward_dialog.visible and not gameplay.dialogue.is_active(), "After the polo the reward box comes first")
	(game.reward_dialog.find_child("Accept", true, false) as Button).pressed.emit()
	await ticks(3)
	check(gameplay.dialogue.is_active() and gameplay.dialogue.current_line() == OFFER.lines[0], "Closing it brings Huy's play offer")
	check(state.has_student_card and state.items.has(&"item_uit_shirt"), "The card and the polo came before the choice")
	check_eq(state.step_of(QUEST_ID), 3, "The piano step is current")


## Chơi bida: the player stands at pool table 1 on floor 2 in a match at Dễ; the quest still waits.
func _test_billiards() -> void:
	gameplay.dialogue.choose(0)
	check(gameplay.dialogue.is_active() and not game.minigames.pool.is_open(), "Huy answers first")
	gameplay.dialogue.advance()
	await ticks(4)
	var floor_2 := game.level_host.facade()
	check_eq(floor_2.level_id, &"level_toa_a_f2", "Chơi bida moves the player to Tòa A floor 2")
	check_eq(gameplay.player.global_position, floor_2.spawn_point(&"pool").global_position, "in front of pool table 1")
	check(game.minigames.pool.is_open() and game.minigames.pool.court_id == &"loc_pool_toa_a_1", "and opens its game")
	check(game.minigames.pool.screen is PoolScreen and game.minigames.pool.difficulty == &"easy", "already in a match at Dễ: no menu, no level to pick")
	check_eq(gameplay.modes.current(), ModeController.Mode.MINIGAME, "which holds the controls")
	check_eq(gameplay.state.step_of(QUEST_ID), 3, "The piano step still waits")
	game.minigames.pool.close()
	await ticks(2)
	check(gameplay.modes.is_exploring(), "Leaving the table gives the controls back")
	check(gameplay.objective_pointer.target == floor_2.exit_to(&"level_toa_a"), "and the arrow leads down to the piano")
	await _walks_from_spawn(&"move_up", "pool")


## Chơi bóng bàn (offered again here as the follow-up would be): a table-tennis match at Dễ at table 1.
func _test_table_tennis() -> void:
	gameplay._follow_up = [OFFER, &"npc_desk_staff"]
	gameplay._say_follow_up()
	check(gameplay.dialogue.is_active(), "The offer opens")
	gameplay.dialogue.choose(1)
	gameplay.dialogue.advance()
	await ticks(4)
	var floor_2 := game.level_host.facade()
	check_eq(gameplay.player.global_position, floor_2.spawn_point(&"pingpong").global_position, "Chơi bóng bàn: in front of table-tennis table 1")
	check(game.minigames.pingpong.is_open() and game.minigames.pingpong.court_id == &"loc_pingpong_toa_a_1", "and its game opens (against the computer)")
	check(game.minigames.pingpong.screen is PingpongScreen and game.minigames.pingpong.difficulty == &"easy", "already in a match at Dễ")
	game.minigames.pingpong.close()
	await ticks(2)
	await _walks_from_spawn(&"move_down", "pingpong")


## Online Đi nhanh opens with the polo step (the first play offer's step), not with the map after the gate; offline it
## is always open.
func _test_unlock() -> void:
	var quest := load("res://data/quests/quest_orientation_day.tres") as QuestDefinition
	var state := GameState.new()
	var tracker := QuestTracker.new(state, [quest] as Array[QuestDefinition])
	check(QuickTravel.unlocked(tracker, false), "Offline Đi nhanh is open from the start")
	tracker.start_auto_quests()
	var open: Array[bool] = []
	for step in quest.objectives.size():
		state.quest_step[QUEST_ID] = step
		open.append(QuickTravel.unlocked(tracker, true))
	check_eq(open, [false, false, false, true] as Array[bool], "Online: closed at the gate, the card and the polo, open after the polo")
	state.quest_status[QUEST_ID] = GameState.QuestStatus.COMPLETED
	state.quest_step[QUEST_ID] = quest.objectives.size()
	check(QuickTravel.unlocked(tracker, true), "and open once the quest is done")
	check(QuickTravel.unlocked(QuestTracker.new(GameState.new(), [] as Array[QuestDefinition]), true), "A tracker without the quest leaves it open")


## Để sau: Huy answers and nothing moves.
func _test_later() -> void:
	var at := gameplay.player.global_position
	var level := game.level_host.facade()
	gameplay._follow_up = [OFFER, &"npc_desk_staff"]
	gameplay._say_follow_up()
	gameplay.dialogue.choose(3)
	check(gameplay.dialogue.is_active() and gameplay.dialogue.current_line().text.contains("Cây đàn"), "Để sau: Huy points at the piano")
	gameplay.dialogue.advance()
	await ticks(4)
	check(game.level_host.facade() == level and gameplay.player.global_position == at and gameplay.modes.is_exploring(),
			"and the player stays where it was")


## Ném bóng: the player stands at basketball court 1 on the campus, already in a round.
func _test_shootout() -> void:
	gameplay._follow_up = [OFFER, &"npc_desk_staff"]
	gameplay._say_follow_up()
	gameplay.dialogue.choose(2)
	gameplay.dialogue.advance()
	await ticks(4)
	var campus := game.level_host.facade()
	check_eq(campus.level_id, QuestObjective.CAMPUS, "Ném bóng: out on the campus")
	check_eq(gameplay.player.global_position, campus.spawn_point(&"court_1").global_position, "at basketball court 1")
	var basketball := game.minigames.basketball
	check(basketball.court_id == &"loc_basketball_court_1" and basketball.screen is ShootoutScreen
			and not (basketball.screen as ShootoutScreen).practice, "already in an Arcade round")
	basketball.close()
	await ticks(2)
	check(gameplay.modes.is_exploring(), "Leaving it gives the controls back")
	await _walks_from_spawn(&"move_down", "court_1")
	var areas := load("res://data/minigames/basketball/courts.tres") as CourtAreas
	check(areas.is_at(&"loc_basketball_court_1", campus.spawn_point(&"court_1").position), "The server has the player at the court there")
	game.travel(&"pool")
	await ticks(4)


## A game played to its end offline is the quest's last step, wherever the player plays it.
func _test_played() -> void:
	gameplay.state.quest_status[QUEST_ID] = GameState.QuestStatus.ACTIVE
	gameplay.state.quest_step[QUEST_ID] = 2
	game.minigames.pool.match_finished.emit(&"loc_pool_toa_a_1", {})
	check_eq(gameplay.state.step_of(QUEST_ID), 2, "Before its step a game played changes nothing")
	gameplay.state.quest_step[QUEST_ID] = 3
	var done := record(gameplay.quest_tracker.quest_completed)
	game.minigames.pool.match_finished.emit(&"loc_pool_toa_a_1", {})
	check(done.size() == 1 and gameplay.state.status_of(QUEST_ID) == GameState.QuestStatus.COMPLETED, "A match played to its end ends the quest")
	game.minigames.basketball.round_finished.emit(&"loc_basketball_court_1", {})
	check_eq(done.size(), 1, "once")
	await ticks(2)


## The map's Đi nhanh rows: seven places, each moving the player there; a row that cannot be used asks nothing.
func _test_map_rows() -> void:
	check(game.menu.open(GameMenu.Tab.MAP), "The map opens on floor 2 (the campus map)")
	await ticks(1)
	var side := game.game_menu.map_side()
	var rows := side.travel_rows()
	check_eq(rows.map(func(r: Control) -> String: return (r.get_child(0) as Label).text), ["Bóng rổ", "Bóng đá", "Cầu lông", "Bida", "Bóng bàn", "Piano", "Lớp học"],
			"Đi nhanh lists all seven places to play")
	check(rows.all(func(r: Control) -> bool: return (r.get_child(1) as Label).text == MapSide.GO), "Offline every row can be used")
	var panel := side.get_global_rect()
	check(Rect2(0, 0, 640, 360).encloses(panel), "The column stays on screen (%s)" % panel)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	rows[6].gui_input.emit(click)
	await ticks(4)
	check(not game.menu.is_open() and gameplay.modes.is_exploring(), "Pressing Lớp học closes the map")
	var classroom := game.level_host.facade()
	check_eq(classroom.level_id, &"level_toa_c_classroom", "and moves the player to the classroom")
	check_eq(gameplay.player.global_position, classroom.spawn_point(&"front_door").global_position, "at its door")
	check(game.travel(&"piano"), "Đi nhanh to the piano")
	await ticks(4)
	check_eq(game.level_host.facade().level_id, &"level_toa_a", "is in Tòa A")
	check_eq(gameplay.player.global_position, game.level_host.facade().spawn_point(&"piano").global_position, "in front of the piano")
	await _walks_from_spawn(&"move_down", "piano")
	var asked := record(side.travel_requested)
	side.show_travel([[&"piano", "Piano", MapSide.HERE]])
	check_eq((side.travel_rows()[0].get_child(1) as Label).text, MapSide.HERE, "A row for the level the player is in online says so")
	side.travel_rows()[0].gui_input.emit(click)
	check(asked.is_empty(), "and pressing it asks nothing")
	game._in_room = true
	check(not game.travel(&"piano"), "Online the shell refuses a move inside the level")
	game._in_room = false
	for id: StringName in [&"football", &"badminton"]:
		check(game.travel(id), "Đi nhanh to the %s court" % id)
		await ticks(4)
		check_eq(gameplay.player.global_position, game.level_host.facade().spawn_point(id).global_position, "stands the player at it")
		check(gameplay.state.visited.has(QuickTravel.TARGETS[id].place), "and it counts as visited")
		await _walks_from_spawn(&"move_down", String(id))


## Online, the map's Đi nhanh column (title and rows) is hidden before the polo step and back after it; the shell
## refuses a move meanwhile.
func _test_map_rows_locked() -> void:
	var state := gameplay.state
	var saved_status: int = state.status_of(QUEST_ID)
	var saved_step := state.step_of(QUEST_ID)
	game._in_room = true
	game.menu_pages.in_room = true
	state.quest_status[QUEST_ID] = GameState.QuestStatus.ACTIVE
	state.quest_step[QUEST_ID] = 2
	check(game.menu.open(GameMenu.Tab.MAP), "The map opens online during the polo step")
	await ticks(1)
	var side := game.game_menu.map_side()
	var title := side.find_child("TravelTitle", true, false) as Control
	check(side.travel_rows().is_empty() and not title.visible and not side.get_node("%Travel").visible,
			"Before the polo: no Đi nhanh title and no rows")
	check(not game.travel(&"pool"), "and the shell refuses a move")
	game.menu.close()
	await ticks(1)
	state.quest_step[QUEST_ID] = 3
	check(game.menu.open(GameMenu.Tab.MAP), "The map opens again after the polo")
	await ticks(1)
	check(side.travel_rows().size() == QuickTravel.ORDER.size() and title.visible, "After the polo: the rows are back")
	game.menu.close()
	await ticks(1)
	state.quest_status[QUEST_ID] = saved_status
	state.quest_step[QUEST_ID] = saved_step
	game._in_room = false
	game.menu_pages.in_room = false


## The player is not stuck in a wall or a table on a new spawn: holding `action` for a quarter second moves it.
func _walks_from_spawn(action: StringName, spawn: String) -> void:
	var from := gameplay.player.global_position
	Input.action_press(action)
	await ticks(15)
	Input.action_release(action)
	await ticks(1)
	check(gameplay.player.global_position.distance_to(from) > 12.0, "The player walks away from the %s spawn (%s)" % [spawn,
			gameplay.player.global_position - from])
