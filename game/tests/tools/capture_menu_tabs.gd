extends SceneTree
## Renders the HUD in a room and every tab of the Esc menu, with sample data (needs a real renderer, not --headless):
##   godot --path game --resolution 1280x720 --script res://tests/tools/capture_menu_tabs.gd -- <out dir> [touch]
## Writes hud.png, hud_card.png (the challenge card open), and one <tab>.png per tab (with
## wardrobe_sport.png, its Thể thao doll) at the window's size.

const GAME := "res://scenes/main/game.tscn"
const SETTINGS := "user://capture_menu_settings.cfg"
const DAILY: Array = [
	{"text": "Piano: đàn trọn một bài", "progress": 1, "target": 1, "done": true},
	{"text": "Bóng đá: đấu một trận với máy", "progress": 0, "target": 1, "done": false},
	{"text": "Lớp học: học trọn một buổi", "progress": 0, "target": 1, "done": false},
]
const DRL := {"drl": 250, "badge": 2, "next_year_at": 400, "today_drl": 50, "today_cap": 60, "week_checkins": [0, 1],
		"mssv": "26520001", "cohort": 2026}
const ITEMS: Array[StringName] = [&"item_student_card", &"item_uit_shirt", &"item_freshman_cap", &"item_faculty_shirt",
		&"item_uit_backpack_red", &"item_uit_helmet", &"item_club_shirt", &"item_title_qua_mon"]


func _initialize() -> void:
	call_deferred(&"_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir := args[0] if not args.is_empty() else "user://captures"
	DirAccess.make_dir_recursive_absolute(out_dir)
	if args.has("touch"):
		TouchSettings.set_mode(LocalSettings.new(SETTINGS), TouchSettings.Mode.ON)
	var game := (load(GAME) as PackedScene).instantiate() as GameShell
	game.settings_path = SETTINGS
	root.add_child(game)
	await _frames(30)
	for id in ITEMS:
		game.gameplay.inventory.give(id)
	for quest in game.gameplay.quest_tracker.quests():
		game.gameplay.state.quest_status[quest.quest_id] = GameState.QuestStatus.COMPLETED
	for id: StringName in [&"loc_gate_a", &"loc_toa_a_lobby", &"loc_cafe_voi"]:
		game.gameplay._on_location_entered(id)
	game.gameplay.state.set_flag(&"map_unlocked")
	game.gameplay.guidance.refresh()
	game.online.display_name = "Quỳnh"
	game.drl.state = DRL
	game.daily.challenges = DAILY
	game._in_room = true
	game._room_shown = true
	game.room_panel.show_room(RoomRules.PUBLIC_CODE, 3)
	game._major = &"major_se"
	# The gifts hold the controls while they show: wait for the HUD to come back, without their notices.
	game.toast.modulate.a = 0.0
	await _frames(600)
	var quest_hud := game.quest_hud as QuestHud
	quest_hud.show_current()
	quest_hud.show_daily(DAILY)
	game._refresh_bottom_hud()
	game.apply_safe_area({})  # a desktop window has no notch
	await _save(out_dir.path_join("hud_card.png"))
	quest_hud.view = QuestHud.View.CHIP
	game._refresh_bottom_hud()
	game.apply_safe_area({})  # a desktop window has no notch
	await _save(out_dir.path_join("hud.png"))
	for tab: String in GameMenu.Tab:
		if not game.menu.open(GameMenu.Tab[tab]):
			push_error("The tab %s did not open" % tab)
			continue
		await _save(out_dir.path_join(tab.to_lower() + ".png"))
		if GameMenu.Tab[tab] == GameMenu.Tab.WARDROBE:
			(game.wardrobe_screen.find_child("SportMode", true, false) as Button).button_pressed = true
			await _save(out_dir.path_join("wardrobe_sport.png"))
	game.menu.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))
	quit(0)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _save(path: String) -> void:
	await _frames(8)
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(path)
