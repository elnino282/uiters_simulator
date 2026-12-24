extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/football_fives_view_test.gd


func run_tests() -> void:
	var menu := (load(FootballWiring.MODE_MENU) as PackedScene).instantiate() as FootballModeMenu
	root.add_child(menu)
	check(menu.get_node("%Fives").disabled, "No offline team matchmaking")
	menu.set_online_enabled(true, 3, true)
	menu.set_touch_enabled(true)
	await ticks(2)
	var choice := record(menu.mode_chosen)
	var button := menu.get_node("%Fives") as Button
	check(not button.disabled and button.size.y >= 44, "Team button on touch")
	button.pressed.emit()
	check_eq(choice, [[FivesRules.MODE]], "Independent choice")
	check(menu.get_node("Cards").get_global_rect().end.x <= 632, "Menu fits")
	menu.queue_free()
	var lobby := (load(FootballWiring.FIVES_LOBBY) as PackedScene).instantiate() as FivesLobby
	lobby.set_touch_enabled(false)
	root.add_child(lobby)
	lobby.show_seats({"seat": 2, "names": ["Mai", "Nam", "Lan", "An"], "ready": [true, false, false, false]})
	await ticks(2)
	check(lobby.get_node("%Seat2").text.begins_with("Bạn"), "Local seat")
	check(lobby.get_node("%Squad1").text.contains("Lê Giang Patrik"), "White roster")
	check(lobby.get_node("%Squad0").text.contains("Đình Bắc"), "Red roster")
	check(lobby.get_node("Center/Card").size.y <= 344, "Lobby fits")
	var ready := record(lobby.ready_requested)
	lobby.get_node("%Ready").pressed.emit()
	check_eq(ready, [[true]], "Only request readiness")
	lobby.refused(ServerMatches.Refusal.FULL)
	check(lobby.get_node("%Ready").disabled, "A full lobby cannot start")
	lobby.queue_free()
	await ticks(2)
