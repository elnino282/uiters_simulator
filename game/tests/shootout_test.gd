extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/shootout_test.gd
## G6a: Ném bóng in the shell. The two court entries behind Tòa C (each at a sign on the court's edge), E opens
## the court menu (Figma 61:49) holding MINIGAME so M, I and Tab do nothing, Đối kháng is open since G8 (its flow is
## in versus_test), Esc goes back.
## Arcade (Figma 17:38), first person like Basketball FRVR: no player sprite, the code-drawn backdrop on whole pixels,
## the minimal HUD in three corners and no panels, the hand hint until the first press, the clock waiting for the
## first throw, a press anywhere and a swipe aims (a right click or Esc cancels), a swipe at the rim scores with "+N"
## and the grade's word, two in a row show x2, the camera glides to the next spot with the ball at the bottom centre.
## The minigame's own pause (07b) stops the clock without pausing the game; the last 10 seconds warn; at zero the
## result (Figma 59:146) shows the round and "Kỷ lục mới!"; Chơi lại, Chơi lại in the pause and Rời sân. Luyện tập:
## no clock, the arrows and ←/→ change the spot and it stays, "Thử Arcade 60 giây" on the court from the first make
## (never in Arcade), Chơi Arcade from the pause. The result's online lines ("Lượt trước", today's challenge) and the
## challenge line's rules. An aim dropped by changing the spot frees the pointer; leaving the window cancels the aim and
## pauses, and a ball in the air is counted once; a ball released before 0:00 counts once and nothing is thrown after.
## The fastest round the screen allows fits the server's limits (SEC-02) and replays on the server to the same summary
## (SEC-H2), also on a phone that draws few frames. After the warm-up nothing tells a throw will go in; the thrown ball
## drops on while the next one comes; from 0:40 left the hoop slides, is announced once and pays one point more.

const GAME_SCENE := "res://scenes/main/game.tscn"
const TEST_SETTINGS := "user://test_shootout_settings.cfg"
const SAFE := Rect2(8, 8, 624, 344)
## Ground v02 bounding boxes of the two courts (CAMPUS_REFERENCE.md).
const COURTS := {
	&"loc_basketball_court_1": Rect2(390, -1975, 176, 179),
	&"loc_basketball_court_2": Rect2(236, -2122, 176, 179),
	&"loc_basketball_court_3": Rect2(-1866, -2142, 253, 247),
}
const MENU_TEXT := {
	"BackPanel/Row/BackLabel": "Quay lại", "TitleFrame/Heading": "Sân bóng rổ", "Cards/ShootoutCard/Rows/Title": "Ném bóng",
	"Cards/ShootoutCard/Rows/Line1": "Kéo lên phía rổ · thả để ném", "Cards/ShootoutCard/Rows/Line2": "Từ giây 20 rổ di động · thêm +1",
	"%PlayShootout": "Arcade · 60 giây", "%PlayPractice": "Luyện tập", "Cards/VersusCard/Rows/Title": "Đối kháng",
	"Cards/VersusCard/Rows/Line1": "1v1 · nhìn ngang · 2 rổ", "Cards/VersusCard/Rows/Line2": "60 giây · 2/3 điểm · Siêu ném",
	"Cards/VersusCard/Rows/Line3": "Đấu NPC hoặc người trong phòng", "%PlayVersus": "Chọn mức, chơi với người",
}
const HUD_TEXT := {"%Score": "0", "%Caption": "Kỷ lục —", "%Clock": "1:00"}
const PAUSE_TEXT := {"Card/Rows/Title": "Tạm dừng", "%Resume": "Tiếp tục", "%Replay": "Chơi lại", "%Leave": "Rời sân",
	"Card/Rows/EscRow/EscLabel": "Tiếp tục"}
const RESULT_TEXT := {
	"TitleFrame/Heading": "Hết giờ!", "Card/Rows/Head/Text/Mode": "Ném bóng rổ · 60 giây",
	"Card/Rows/Head/NewRecord/NewRecordLabel": "Kỷ lục mới!", "Card/Rows/MakesRow/Label": "Vào rổ",
	"Card/Rows/AccuracyRow/Label": "Tỉ lệ vào rổ", "Card/Rows/StreakRow/Label": "Chuỗi dài nhất",
	"Card/Rows/BonusRow/Label": "Thưởng liên tiếp", "Card/Rows/CleanRow/Label": "Bóng sạch",
	"Card/Rows/PerfectRow/Label": "Hoàn hảo", "%Replay": "Chơi lại", "%Leave": "Rời sân",
	"BoardPanel/Rows/Title": "Bảng xếp hạng · Ném bóng", "%ThisWeek": "Tuần này", "%AllTime": "Mọi lúc",
}
const BIG := [&"OnlineHeading", &"MinigameHudBig", &"MinigamePopupBig"]
const BOLD := [&"OnlineTitle", &"OnlineOnDark", &"OnlineGoodTitle", &"MinigamePopup"]

var game: GameShell
var gameplay: GameplayRoot
var basketball: BasketballWiring


func run_tests() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	game = (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	root.add_child(game)
	current_scene = game
	await ticks(3)
	gameplay = game.gameplay
	basketball = game.minigames.basketball
	await _test_outline_label()
	await _test_fx_redraws()
	_test_entries()
	await _test_menu()
	await _test_round()
	await _test_practice()
	await _test_daily()
	await _test_cancelled_aim()
	await _test_left_window()
	await _test_early_press()
	await _test_buzzer_beater()
	await _test_hot_streak()
	await _test_weak_spot()
	await _test_moving_hoop()
	await _test_slow_frames()
	await _test_fastest_round()
	check(true, "Ran to the end")
	game.queue_free()
	await ticks(1)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


func _fits(control: Control) -> bool:
	var font := control.get_theme_font(&"font")
	var size := control.get_theme_font_size(&"font_size")
	var room := control.size.x
	if control is Button:
		room -= control.get_theme_stylebox(&"normal").get_minimum_size().x
	return font.get_string_size(control.get("text"), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= room + 0.5


## Copy, safe margin, whole pixels and fitting text of a minigame screen.
func _check_screen(screen: Control, copy: Dictionary, label: String) -> void:
	for path: String in copy:
		check_eq(screen.get_node(path).get("text"), copy[path], "%s copy: %s" % [label, path])
	for node in screen.find_children("*", "PanelContainer", true, false):
		var panel := node as Control
		if panel.is_visible_in_tree():
			var rect := panel.get_global_rect()
			check(SAFE.encloses(rect) and rect.position == rect.position.round(), "%s: %s stays in the safe margin on whole pixels (%s)" % [label, node.name, rect])
	for node in screen.find_children("*", "Control", true, false):
		if node is OutlineLabel and (node as Control).is_visible_in_tree():
			var outlined := node as OutlineLabel
			check(outlined.size.x + 0.5 >= outlined.get_minimum_size().x, "%s text fits: %s '%s'" % [label, node.name, outlined.text])
	for node in screen.find_children("*", "Label", true, false) + screen.find_children("*", "Button", true, false):
		var control := node as Control
		if not control.is_visible_in_tree() or (control is Label and (control as Label).autowrap_mode != TextServer.AUTOWRAP_OFF):
			continue
		if not str(control.get("text")).is_empty():
			check(_fits(control), "%s text fits: %s '%s'" % [label, control.name, control.get("text")])
func _test_entries() -> void:
	var facade := game.level_host.facade()
	for entry: MinigameEntry in facade.minigame_entries:
		check(not entry.show_hint, "%s has no distance hint above its sign" % entry.subject_id)
	var courts := facade.minigame_entries.filter(func(entry: MinigameEntry) -> bool: return entry.game_id == &"basketball")
	check_eq(courts.size(), 3, "The campus has three basketball entries")
	var places := load("res://data/minigames/basketball/courts.tres") as CourtAreas
	for entry: MinigameEntry in courts:
		check(COURTS.has(entry.court_id), "%s opens basketball at a court" % entry.name)
		check(CourtSigns.all_at_court(entry, places), "%s: the server takes a player anywhere in reach of its sign as at the court" % entry.name)
		check(not (COURTS[entry.court_id] as Rect2).grow(-40.0).has_point(entry.global_position), "%s is at the court's edge, not in the middle" % entry.name)
		var problem := CourtSigns.problem(entry, "Sân bóng rổ")
		check(problem.is_empty(), "%s stands at a Sân bóng rổ sign (%s)" % [entry.name, problem])
		check_eq(entry.prompt, "Chơi bóng rổ", "%s prompt" % entry.name)
		check(facade.locations.get_location_ids().has(entry.court_id), "%s has its location trigger" % entry.court_id)


func _tap_key(keycode: Key) -> void:
	for pressed in [true, false]:
		var key := InputEventKey.new()
		key.physical_keycode = keycode
		key.keycode = keycode
		key.pressed = pressed
		Input.parse_input_event(key)
		await ticks(1)


func _open_menu() -> CourtMenu:
	var entry := game.level_host.facade().minigame_entries[0]
	gameplay.player.global_position = entry.global_position + Vector2(0, 12)
	await ticks(6)
	await tap_action(&"interact")
	await ticks(2)
	return basketball.screen as CourtMenu


## The HUD sets its labels' colours every frame: a label draws again only for a new value, theme or size.
func _test_outline_label() -> void:
	var label := OutlineLabel.new()
	label.text = "12"
	root.add_child(label)
	await ticks(2)
	var drawn := record(label.draw)
	var narrow := label.get_combined_minimum_size().x
	for i in 10:
		label.text = "12"
		label.colour = Color("eee5cf")
		label.font_type = &"MinigameHudLabel"
		await ticks(1)
	check_eq(drawn.size(), 0, "The same text, colour and font: no redraw")
	label.colour = Color.RED
	await ticks(1)
	check_eq(drawn.size(), 1, "A new colour is drawn")
	label.text = "1234"
	await ticks(1)
	check(drawn.size() >= 2 and label.get_combined_minimum_size().x > narrow, "A new text is drawn and measured")
	drawn.clear()
	label.font_type = &"MinigameHudBig"
	await ticks(1)
	check(not drawn.is_empty(), "A new font is drawn")
	drawn.clear()
	var theme := Theme.new()
	theme.set_font_size(&"font_size", &"MinigameHudBig", 40)
	label.theme = theme
	await ticks(1)
	check(not drawn.is_empty(), "A new theme is drawn")
	drawn.clear()
	var was := root.size
	root.size = was * 2
	await ticks(2)
	check(not drawn.is_empty(), "A new window scale is drawn (the font is rendered at the window's resolution)")
	root.size = was
	await ticks(2)
	label.free()


## ShotFx draws only while a word or confetti is on show, and clears the last one.
func _test_fx_redraws() -> void:
	var fx := ShotFx.new()
	fx.size = Vector2(640, 360)
	root.add_child(fx)
	fx.set_process(false)
	await ticks(2)
	var drawn := record(fx.draw)
	for i in 10:
		fx._process(1.0 / 60.0)
		await ticks(1)
	check_eq(drawn.size(), 0, "No shot: no redraw")
	fx._process(1.0 / 60.0)
	fx.play(ShootoutRules.Grade.RIM_OUT, {}, Vector2(320, 100), false)
	await ticks(1)
	check(drawn.size() == 1 and not fx.texts().is_empty(), "A word after this frame's step is drawn in this frame")
	fx._process(5.0)
	await ticks(1)
	check(drawn.size() == 2 and fx.texts().is_empty(), "One long frame ends it: drawn again, so it leaves the screen")
	fx._process(1.0 / 60.0)
	await ticks(1)
	check_eq(drawn.size(), 2, "and idle again")
	fx.free()


func _test_menu() -> void:
	var prompt := game.get_node("HUD/InteractionPrompt") as InteractionPrompt
	var campus := game.level_host.facade()
	var entry := campus.minigame_entries[0]
	gameplay.player.global_position = entry.global_position + Vector2(0, 60)
	await ticks(6)
	check(campus.hint_sensor.nearby().has(entry) and gameplay.detector.focus != entry,
			"The sign is within hint range before the player can interact")
	check(not gameplay.interact_hints.shown_targets().has(entry), "The court sign shows no eye icon from a distance")
	gameplay.player.global_position = entry.global_position + Vector2(0, 12)
	await ticks(6)
	check(prompt.visible and prompt.text.contains("Chơi bóng rổ"), "At a court's sign the prompt offers Chơi bóng rổ")
	var menu := await _open_menu()
	check(menu != null and menu.visible, "E opens the court menu")
	check_eq(gameplay.modes.current(), ModeController.Mode.MINIGAME, "holding MINIGAME")
	check(not gameplay.player.controls_enabled and not gameplay.detector.enabled, "The player stands still on the court")
	check(menu.get_parent() == game.minigame_host and game.minigame_host.get_index() < game.get_node("HUD/PauseMenu").get_index(), "Minigames show below the pause menu")
	await tap_action(&"toggle_map")
	await tap_action(&"toggle_bag")
	await tap_action(&"toggle_quest")
	check(not game.level_host.facade().campus_map.visible and not game.wardrobe_screen.visible, "M and I open nothing in MINIGAME")
	check_eq(gameplay.modes.current(), ModeController.Mode.MINIGAME, "and the mode stays")
	_check_screen(menu, MENU_TEXT, "Menu")
	check(SAFE.encloses((menu.get_node("BackPanel") as Control).get_global_rect()), "Esc Quay lại stays in the safe margin")
	check(not (menu.get_node("%PlayVersus") as Button).disabled and (menu.get_node("%VersusChip") as Label).text == "Điểm xếp hạng (Elo): —", "Đối kháng is open since G8; its chip has no Elo offline")
	check_eq((menu.get_node("%RecordChip") as Label).text, "Kỷ lục: —", "No record yet")
	check((menu.get_node("%TopWeek") as Label).text == "Ngoại tuyến · điểm không lưu" and not (menu.get_node("%Watching") as Control).visible, "Offline the menu says scores are not saved")
	var closes := record(basketball.closed)
	await _tap_key(KEY_ESCAPE)
	check(not basketball.is_open() and closes.size() == 1, "Esc goes back to the campus")
	check(gameplay.modes.is_exploring() and gameplay.player.controls_enabled, "and gives the controls back")
	check(not (game.get_node("HUD/PauseMenu") as PauseMenu).is_open(), "without pausing")


## A press at `at` (default: on the ball), a pull of `drag` and a release.
func _drag(screen: ShootoutScreen, drag: Vector2, at: Variant = null) -> void:
	var from: Vector2 = screen.ball_screen() if at == null else at
	await _press(from, MOUSE_BUTTON_LEFT, true)
	var motion := InputEventMouseMotion.new()
	motion.position = from + drag
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion, true)
	await ticks(1)
	await _press(from + drag, MOUSE_BUTTON_LEFT, false)


func _press(at: Vector2, button_index: MouseButton, pressed: bool) -> void:
	var press := InputEventMouseButton.new()
	press.button_index = button_index
	press.pressed = pressed
	press.position = at
	root.push_input(press, true)
	await ticks(1)


func _wait_for(condition: Callable, frames: int = 400) -> bool:
	var stack := get_stack()
	for i in frames:
		if condition.call():
			return true
		await ticks(1)
	if condition.call():
		return true
	wait_timed_out(stack)
	return false


func _ready_for_ball(screen: ShootoutScreen) -> bool:
	return await _wait_for(func() -> bool: return screen.ready_to_aim())


## The ball waits at the bottom centre, at spot `index`.
func _at_spot(screen: ShootoutScreen, index: int) -> bool:
	return screen.rules.spot_index == index and screen.ball.position == screen.params.spot_point(index) \
			and absf(screen.ball_screen().x - 320.0) <= 1.0 and screen.ball_screen().y > 240.0


## A drag aimed at the rim's centre from anywhere on the court; returns the grades the shot resolved with.
func _shoot_at_rim(screen: ShootoutScreen, at: Vector2 = Vector2(500, 200)) -> Array:
	var grades := record(screen.shot_resolved)
	await _drag(screen, screen.camera.swipe_for_rim(screen.ball.position), at)
	await _wait_for(func() -> bool: return not grades.is_empty())
	return grades


func _test_round() -> void:
	var menu := await _open_menu()
	(menu.get_node("%PlayShootout") as Button).pressed.emit()
	await ticks(2)
	var screen := basketball.screen as ShootoutScreen
	var hud := screen.get_node("%Hud") as ShootoutHud
	var fx := screen.get_node("%ShotFx") as ShotFx
	var hint := screen.get_node("%AimHint") as AimHint
	check(screen != null and screen.rules.running and not screen.practice, "Arcade · 60 giây starts a round")
	check(hud.get_node("%PlayerChip").visible and (hud.get_node("%PlayerName") as Label).text == game._player_name(), "The HUD's player chip shows the player's name (character sync S7a)")
	_check_screen(hud, HUD_TEXT, "HUD")
	var panels := screen.find_children("*", "PanelContainer", true, false).filter(func(p: Node) -> bool: return (p as Control).is_visible_in_tree())
	check(panels.all(func(p: Node) -> bool: return (p as Control).theme_type_variation == &"HudPlate"),
			"Only the HUD's ink plates sit on the court (%s)" % [panels])
	check((hud.get_node("%ScorePlate") as Control).is_visible_in_tree() and (hud.get_node("%ClockPlate") as Control).is_visible_in_tree(),
			"The score and the clock sit on ink plates so they read over the trees")
	var ball_view := screen.get_node("%BallView") as BallView
	check(ball_view.show_target, "The first Arcade throws show the landing ring")
	var score := (hud.get_node("ScoreBox") as Control).get_global_rect()
	var clock := (hud.get_node("%ClockPlate") as Control).get_global_rect()
	var pause_button := hud.pause_button().get_global_rect()
	check(score.position.x <= 16 and score.position.y <= 8, "The score sits top left (%s)" % score)
	check(absf(clock.get_center().x - 320.0) <= 1.0 and clock.position.y <= 8.0, "The clock sits top centre (%s)" % clock)
	check(pause_button.end.x == 628.0 and pause_button.position.y == 8.0 and pause_button.size == Vector2(22, 22), "The pause button sits top right, 22×22 (%s)" % pause_button)
	for rect: Rect2 in [score, clock, pause_button]:
		check(rect.position == rect.position.round() and Rect2(4, 4, 632, 352).encloses(rect), "HUD on whole pixels inside the screen: %s" % rect)
	check(hint.visible and hint.line().is_empty(), "The first ball shows the hand hint")
	var hint_rect := (hint.get_node("%HintLabel") as Control).get_global_rect()
	check_eq((hint.get_node("%HintLabel") as OutlineLabel).text, "Vuốt về phía rổ", "with one line")
	check(hint_rect.end.x < screen.ball_screen().x - ball_view.ball_radius() and absf(hint_rect.get_center().y - screen.ball_screen().y) <= 2.0,
			"beside the ball (%s)" % hint_rect)
	check_eq(screen.ball.phase, BallSim.Phase.HELD, "The ball waits in the hands")
	check(screen.find_children("*", "Paperdoll", true, false).is_empty(), "First person: no player sprite on the court")
	check(_at_spot(screen, 0), "The ball waits at the bottom centre")
	var court := screen.get_node("%CourtView") as CourtView
	var origin := court.backdrop_origin()
	check(origin == origin.round() and origin.y < 0.0 and origin.y + CourtBackdrop.HEIGHT > screen.camera.project(screen.ball.position).y - 200.0, "The backdrop sits on whole pixels behind the hoop (%s)" % origin)
	for i in screen.params.spots.size():
		screen.camera.look_from(screen.params.spot_point(i))
		var at := court.backdrop_origin()
		check(at.x <= 0.0 and at.x + CourtBackdrop.WIDTH >= 640.0, "At spot %d the backdrop covers the width of the screen (%s)" % [i, at])
	screen.camera.look_from(screen.ball.position)
	await ticks(30)
	check(screen.rules.time_left == screen.params.duration and not screen.rules.clock_started, "The clock waits for the first throw")

	await _press(Vector2(500, 200), MOUSE_BUTTON_LEFT, true)
	check(not hint.visible, "The first press hides the hint")
	await _press(Vector2(500, 202), MOUSE_BUTTON_LEFT, false)
	check(screen.rules.attempts == 0 and screen.ball.phase == BallSim.Phase.HELD, "A tiny pull is not a shot")
	check(hint.visible, "A tap without a swipe brings the hint back")
	await ticks(int(AimHint.REMIND_SECONDS * 60.0) + 5)
	check(not hint.visible, "for a moment")
	check(not screen.rules.clock_started, "and starts no clock")
	await _press(Vector2(500, 200), MOUSE_BUTTON_LEFT, true)
	var motion := InputEventMouseMotion.new()
	motion.position = Vector2(500, 260)
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion, true)
	await ticks(1)
	check(screen.aiming and screen.can_throw(), "A press anywhere and a pull aims")
	await _press(Vector2(500, 260), MOUSE_BUTTON_RIGHT, true)
	check(not screen.aiming, "A right click cancels the aim")
	await _press(Vector2(500, 260), MOUSE_BUTTON_LEFT, false)
	check_eq(screen.rules.attempts, 0, "and the release after it throws nothing")
	await _press(Vector2(500, 200), MOUSE_BUTTON_LEFT, true)
	root.push_input(motion, true)
	await ticks(1)
	await _tap_key(KEY_ESCAPE)
	check(not screen.aiming and not screen.paused and not hint.visible, "Esc while aiming cancels the aim, without pausing or a hint")
	await _press(Vector2(500, 260), MOUSE_BUTTON_LEFT, false)
	check_eq(screen.rules.attempts, 0, "and nothing is thrown")

	var landed := record(fx.points_landed)
	var grades := await _shoot_at_rim(screen)
	check(screen.rules.attempts == 1 and screen.rules.clock_started, "A pull aimed at the rim from anywhere shoots, and the clock starts")
	check(grades.size() == 1 and ShootoutRules.is_make(grades[0][0]), "and it scores (%s)" % [grades])
	# Sound (audit 2026-11-24): the release, then the net (or the perfect bell) for a make.
	check(screen.audio.played.has(&"dash"), "The release is heard (%s)" % [screen.audio.played])
	check(screen.audio.played.has(&"swish") or screen.audio.played.has(&"perfect"), "and so is the make (%s)" % [screen.audio.played])
	var gained := int((grades[0][1] as Dictionary).gained) if not grades.is_empty() else 0
	check((screen.get_node("%HoopView") as CourtView)._net_left > 0.0 and fx.texts().is_empty(), "The net swings before any word shows (%s)" % [fx.texts()])
	check(await _wait_for(func() -> bool: return fx.texts().has("+%d" % gained), 20), "then +%d rises from the hoop (%s)" % [gained, fx.texts()])
	if not grades.is_empty() and ShotFx.WORDS.has(grades[0][0]):
		check(fx.texts().has(ShotFx.WORDS[grades[0][0]]), "with the grade's word (%s)" % [fx.texts()])
	check_eq((hud.get_node("%Score") as OutlineLabel).text, str(screen.rules.points - gained), "The score waits for the +%d" % gained)
	check(await _wait_for(func() -> bool: return not landed.is_empty(), 90) and not fx.texts().has("+%d" % gained),
			"which flies into the score")
	await ticks(1)
	check_eq((hud.get_node("%Score") as OutlineLabel).text, str(screen.rules.points), "and then the score shows the points")
	check(await _ready_for_ball(screen), "The next ball comes")
	check(_at_spot(screen, 1), "at the next spot: the camera glided, the ball is at the bottom centre again")
	var old_view := screen.get_node("%OldBallView") as BallView
	check(old_view.visible and old_view.ball != screen.ball and old_view.ball.phase == BallSim.Phase.SCORED, "and the ball just thrown still drops")
	check(await _wait_for(func() -> bool: return not old_view.visible, 60), "for a moment")
	grades = await _shoot_at_rim(screen)
	if screen.rules.streak == 2:
		check((hud.get_node("%Combo") as Control).visible and (hud.get_node("%ComboLabel") as Label).text == "x2", "Two in a row show the combo chip x2")
		check(await _wait_for(func() -> bool: return fx.texts().has("x2"), 20), "and x2 rises")
	else:
		check(false, "The second solver shot should score too (%s)" % [grades])
	await _ready_for_ball(screen)
	check(_at_spot(screen, 2), "Two makes move to spot 2")
	check(not hud.arcade_button().visible, "Arcade never offers Thử Arcade 60 giây, even after makes")
	# A weak/off miss stays on the same spot in Arcade so the player can adjust immediately.
	var miss_grades := record(screen.shot_resolved)
	await _drag(screen, Vector2(0, 30), Vector2(400, 150))
	await _wait_for(func() -> bool: return not miss_grades.is_empty())
	check(fx.texts().has(ShootoutRules.COACH_SHORT), "A weak miss says what to fix (%s)" % [fx.texts()])
	check(screen.audio.played.has(&"ooh"), "and is heard: the crowd's ồ (%s)" % [screen.audio.played])
	check(is_equal_approx(ball_view.last_power, 30.0 / screen.params.max_drag), "and the ring keeps a tick at its power")
	await _ready_for_ball(screen)
	check(_at_spot(screen, 2), "A miss stays on spot 2 instead of shifting the camera")
	check(not hint.visible, "One miss brings no line by the ball")
	check(not ball_view.show_target, "After %d warm-up throws Arcade hides the landing ring" % screen.params.warmup_marker_shots)
	screen.audio.played.clear()
	await _hold_aim(screen)
	check(screen.can_throw() and not (screen.get_node("%HoopView") as CourtView).aim_locked and not screen.audio.played.has(&"ding"),
			"and neither the rim nor the bell tells a throw will go in")
	await _tap_key(KEY_ESCAPE)
	await _press(Vector2(500, 200), MOUSE_BUTTON_LEFT, false)

	var pause_menu := game.get_node("HUD/PauseMenu") as PauseMenu
	var pause := screen.get_node("%Pause") as ShootoutPause
	await _tap_key(KEY_ESCAPE)
	check(screen.paused and pause.visible and not pause_menu.is_open() and not screen.get_tree().paused, "Esc opens the minigame's own pause; the game keeps running")
	_check_screen(pause, PAUSE_TEXT, "Pause")
	var frozen := screen.rules.time_left
	await ticks(30)
	check_eq(screen.rules.time_left, frozen, "The clock stops while paused")
	await _drag(screen, screen.camera.swipe_for_rim(screen.ball.position), Vector2(100, 300))
	check_eq(screen.rules.attempts, 3, "No throw while paused")
	await _tap_key(KEY_ESCAPE)
	check(not screen.paused and not pause.visible, "Esc resumes")
	hud.pause_button().pressed.emit()
	check(screen.paused and pause.visible, "The pause button pauses too")
	(pause.get_node("%Resume") as Button).pressed.emit()
	check(not screen.paused, "Tiếp tục resumes")
	screen.rules.time_left = 9.5
	await ticks(2)
	check(hud._warn, "The last 10 seconds warn")

	var makes := screen.rules.makes
	var points := screen.rules.points
	screen.rules.time_left = 0.2
	check(await _wait_for(func() -> bool: return not screen.rules.running), "The clock runs out with the ball in hand")
	check(basketball.screen == screen and screen.audio.played.back() == &"buzzer" and screen.feel.end_word() == ShootoutScreen.TIME_UP_WORD,
			"The horn sounds and HẾT GIỜ! lands before the result (%s, %s)" % [screen.audio.played, screen.feel.end_word()])
	check(await _wait_for(func() -> bool: return basketball.screen is ShootoutResult), "At zero the result shows")
	var result := basketball.screen as ShootoutResult
	check((result.get_node("%Portrait") as LookPortrait).visible and (result.get_node("%Portrait") as LookPortrait).paperdoll().look.equals(gameplay_look()), "The result shows the player's portrait (character sync S7b)")
	_check_screen(result, RESULT_TEXT, "Result")
	check_eq((result.get_node("%MakesValue") as Label).text, "%d / 3 quả" % makes, "Vào rổ")
	check_eq((result.get_node("%PointsLabel") as Label).text, "%d điểm" % points, "Points")
	check((result.get_node("%NewRecord") as Control).visible, "The first round with a make is a new record")
	check_eq((result.get_node("%HeadbandLabel") as Label).text, "Mở khóa Băng đô · %d/20 quả" % makes, "Băng đô progress")
	check_eq((result.get_node("%HeadbandBar") as ProgressBar).value, float(makes), "and its bar")
	var strip := result.get_node("%Rewards") as RewardStrip
	check(strip.text() == "Ngoại tuyến · kết quả không lưu" and not (result.get_node("%Status") as Control).visible
			and not (result.get_node("%Tabs") as Control).visible, "Offline the round is not saved and there is no leaderboard")
	check(not (result.get_node("%PreviousLabel") as Control).visible, "Offline: no Lượt trước")
	var card := (result.get_node("Card") as Control).get_global_rect()
	var board := (result.get_node("BoardPanel") as Control).get_global_rect()
	check(not (result.get_node("%SpotRow") as Control).visible, "A round with no weak spot offers no practice")
	check(card.end.x < board.position.x and is_equal_approx(card.position.y, board.position.y), "The round sits left, the leaderboard right")
	check_eq(gameplay.modes.current(), ModeController.Mode.MINIGAME, "The result still holds MINIGAME")
	check(result.get_node("%Replay") == result.get_viewport().gui_get_focus_owner(), "Chơi lại has the keyboard (Enter/Space)")
	# The longest online lines (as a saved round would show them) still fit the card at 640x360.
	result.show_saved({"saved": true, "previous": {"makes": 88, "attempts": 88}})
	basketball.report.answer = {"saved": true}
	basketball.report.saving = GameReport.Saving.SAVED
	basketball.report._on_daily({"challenges": [{"id": "daily_shootout_streak", "progress": 2, "target": 3, "done": false}]})
	basketball.report._on_drl({"drl": 495, "gained": 3, "next_milestone": 500, "next_label": "Danh hiệu “Sinh viên 5 tốt”"})
	(result.get_node("%MakesValue") as Label).text = "88 / 88 quả"
	await ticks(2)
	check_eq((result.get_node("%PreviousLabel") as Label).text, "Lượt trước 88/88", "Online the makes row shows the round before")
	check_eq(strip.text(), "Thử thách: 2/3 quả liên tiếp\n+3 ĐRL · còn 5 nữa: “Sinh viên 5 tốt”", "and the strip what the round brought")
	_check_screen(result, {}, "Result online")
	card = (result.get_node("Card") as Control).get_global_rect()
	check(card.end.y <= board.end.y + 0.5, "The card does not grow past the leaderboard (%s)" % card)

	(result.get_node("%Replay") as Button).pressed.emit()
	await ticks(2)
	var again := basketball.screen as ShootoutScreen
	check(again != null and again.rules.running and again.rules.makes == 0, "Chơi lại starts a fresh round")
	check_eq((again.get_node("%Hud/%Caption") as OutlineLabel).text, "Kỷ lục %d điểm" % points, "The HUD shows the session's record in points")
	await _tap_key(KEY_ESCAPE)
	var replays := record(again.replay_requested)
	(again.get_node("%Pause/%Replay") as Button).pressed.emit()
	await ticks(2)
	check(replays.size() == 1 and basketball.screen != again and (basketball.screen as ShootoutScreen).rules.running, "Chơi lại in the pause restarts the round")
	var third := basketball.screen as ShootoutScreen
	await _drag(third, Vector2(0, 30), Vector2(400, 150))
	third.rules.time_left = 0.1
	check(await _wait_for(func() -> bool: return basketball.screen is ShootoutResult), "A round without makes ends too")
	check(not (basketball.screen.get_node("%NewRecord") as Control).visible, "and is no new record")
	(basketball.screen.get_node("%Leave") as Button).pressed.emit()
	await ticks(2)
	check(not basketball.is_open() and game.minigame_host.get_child_count() == 0, "Rời sân closes the minigame")
	check(gameplay.modes.is_exploring() and gameplay.player.controls_enabled, "and gives the controls back")
	var reopened := await _open_menu()
	check_eq((reopened.get_node("%RecordChip") as Label).text, "Kỷ lục: %d điểm" % points, "The menu shows the session's record in points")
	basketball.close()


func _test_practice() -> void:
	var menu := await _open_menu()
	(menu.get_node("%PlayPractice") as Button).pressed.emit()
	await ticks(2)
	var screen := basketball.screen as ShootoutScreen
	var hud := screen.get_node("%Hud") as ShootoutHud
	check(screen != null and screen.practice and screen.rules.running, "Luyện tập starts")
	check(not (hud.get_node("%Clock") as Control).is_visible_in_tree(), "with no clock")
	check((screen.get_node("%BallView") as BallView).show_target, "Luyện tập shows the landing ring")
	check_eq((hud.get_node("%Caption") as OutlineLabel).text, "Luyện tập · vào rổ", "Luyện tập caption")
	check_eq((hud.get_node("%Score") as OutlineLabel).text, "0/0", "makes over attempts")
	var next := hud.get_node("%NextSpot") as Button
	check(next.visible and (hud.get_node("%PrevSpot") as Control).visible, "The spot arrows show")
	next.pressed.emit()
	check(await _ready_for_ball(screen) and _at_spot(screen, 1), "› moves to the next spot")
	await _tap_key(KEY_RIGHT)
	check(await _ready_for_ball(screen) and _at_spot(screen, 2), "→ too")
	await _tap_key(KEY_LEFT)
	await _ready_for_ball(screen)
	(hud.get_node("%PrevSpot") as Button).pressed.emit()
	await _ready_for_ball(screen)
	await _tap_key(KEY_LEFT)
	await _ready_for_ball(screen)
	await _tap_key(KEY_LEFT)
	check(await _ready_for_ball(screen) and _at_spot(screen, posmod(-2, screen.params.spots.size())), "‹ and ← go back, round all spots")
	var hint := screen.get_node("%AimHint") as AimHint
	var fx := screen.get_node("%ShotFx") as ShotFx
	for i in 2:
		var misses := record(screen.shot_resolved)
		await _drag(screen, Vector2(0, 30), Vector2(400, 150))
		await _wait_for(func() -> bool: return not misses.is_empty())
		check_eq(hint.line(), "" if i == 0 else "Kéo dài hơn vạch vừa rồi", "Weak miss %d" % (i + 1))
		check_eq(fx.texts().has(ShootoutRules.COACH_SHORT), i == 0, "Weak miss %d: the fix replaces Nhẹ quá" % (i + 1))
		await _ready_for_ball(screen)
	await _press(Vector2(400, 150), MOUSE_BUTTON_LEFT, true)
	check_eq(hint.line(), "Kéo dài hơn vạch vừa rồi", "The fix stays while aiming, next to the ring's tick")
	await _press(Vector2(400, 150), MOUSE_BUTTON_RIGHT, true)
	await _press(Vector2(400, 150), MOUSE_BUTTON_LEFT, false)
	await _tap_key(KEY_LEFT)
	await _ready_for_ball(screen)
	check(not hint.visible, "A new spot clears it")
	await _tap_key(KEY_RIGHT)
	await _ready_for_ball(screen)
	screen.rules.attempts = 0
	var arcade_hint := hud.arcade_button()
	check(not arcade_hint.visible, "Thử Arcade 60 giây waits for the first make")
	await _tap_key(KEY_UP)
	check(not arcade_hint.has_focus(), "so ↑ does nothing yet")
	var grades := await _shoot_at_rim(screen, Vector2(200, 120))
	check(grades.size() == 1, "A shot in Luyện tập resolves")
	check_eq(arcade_hint.visible, ShootoutRules.is_make(grades[0][0]) if grades.size() == 1 else false, "Thử Arcade 60 giây shows only once a shot went in")
	await _ready_for_ball(screen)
	check(_at_spot(screen, posmod(-2, screen.params.spots.size())), "and the ball comes back to the chosen spot")
	check_eq((hud.get_node("%Score") as OutlineLabel).text, "%d/1" % screen.rules.makes, "The tally counts")
	for i in 3:
		if screen.rules.makes > 0:
			break
		await _shoot_at_rim(screen, Vector2(200, 120))
		await _ready_for_ball(screen)
	check(screen.rules.makes > 0 and arcade_hint.is_visible_in_tree(), "After the first make Luyện tập offers Thử Arcade 60 giây")
	check_eq(arcade_hint.text, "Thử Arcade 60 giây", "Arcade hint copy")
	check(_fits(arcade_hint), "Arcade hint text fits")
	var hint_rect := arcade_hint.get_global_rect()
	var pause_rect := hud.pause_button().get_global_rect()
	check(SAFE.encloses(hint_rect) and hint_rect.position == hint_rect.position.round(), "It stays in the safe margin on whole pixels (%s)" % hint_rect)
	check(hint_rect.position.y >= pause_rect.end.y and hint_rect.end.x == pause_rect.end.x and hint_rect.size.y == 28.0,
			"It sits under the pause button, 28 px high on PC (%s)" % hint_rect)
	for spot in screen.params.spots.size():
		screen.camera.look_from(screen.params.spot_point(spot))
		var hoop := screen.camera.project(Vector3(0, 0, screen.params.rim_z)).round()
		var ball := screen.camera.project(screen.params.spot_point(spot)).round()
		check(not hint_rect.intersects(Rect2(hoop - Vector2(48, 40), Vector2(96, 96))) and not hint_rect.intersects(Rect2(ball - Vector2(48, 48), Vector2(96, 96))),
				"At spot %d it covers neither the hoop (%s) nor the ball (%s)" % [spot, hoop, ball])
	screen.camera.look_from(screen.ball.position)
	await ticks(60)
	check(screen.rules.running and screen.rules.time_left == screen.params.duration, "Luyện tập never ends")
	check(arcade_hint.visible, "and the offer stays")
	check(not arcade_hint.has_focus(), "without taking the focus")
	await _hold_aim(screen)
	await _tap_key(KEY_UP)
	check(screen.aiming and not arcade_hint.has_focus(), "↑ while aiming leaves the aim alone")
	await _tap_key(KEY_ESCAPE)
	await _press(Vector2(500, 200), MOUSE_BUTTON_LEFT, false)
	var here := screen.rules.spot_index
	await _tap_key(KEY_UP)
	check(arcade_hint.has_focus(), "↑ goes to it")
	await _tap_key(KEY_RIGHT)
	check(arcade_hint.has_focus() and screen.rules.spot_index == posmod(here + 1, screen.params.spots.size()), "→ still changes the spot")
	await _tap_key(KEY_DOWN)
	check(not arcade_hint.has_focus(), "↓ leaves it")
	await _tap_key(KEY_TAB)
	check(arcade_hint.has_focus(), "Tab goes to it too")
	await _ready_for_ball(screen)
	await _hold_aim(screen)
	check(screen.aiming and not arcade_hint.has_focus(), "A swipe takes the focus away from it")
	await _tap_key(KEY_ESCAPE)
	await _press(Vector2(500, 200), MOUSE_BUTTON_LEFT, false)
	await _tap_key(KEY_UP)
	await _tap_key(KEY_ENTER)
	await ticks(2)
	var tried := basketball.screen as ShootoutScreen
	check(tried != screen and not tried.practice and tried.rules.running, "Thử Arcade 60 giây starts an Arcade round")
	check(not (tried.get_node("%Hud") as ShootoutHud).arcade_button().visible, "which does not offer it")
	await _tap_key(KEY_ESCAPE)
	(tried.get_node("%Pause/%Leave") as Button).pressed.emit()
	await ticks(2)
	menu = await _open_menu()
	(menu.get_node("%PlayPractice") as Button).pressed.emit()
	await ticks(2)
	screen = basketball.screen as ShootoutScreen
	check(screen.practice and not (screen.get_node("%Hud") as ShootoutHud).arcade_button().visible, "A new Luyện tập session waits for its own first make")
	await _tap_key(KEY_ESCAPE)
	var pause := screen.get_node("%Pause") as ShootoutPause
	check_eq((pause.get_node("%Replay") as Button).text, "Chơi Arcade", "The pause offers Chơi Arcade")
	(pause.get_node("%Replay") as Button).pressed.emit()
	await ticks(2)
	var arcade := basketball.screen as ShootoutScreen
	check(arcade != screen and not arcade.practice and arcade.rules.running, "Chơi Arcade starts an Arcade round")
	await _tap_key(KEY_ESCAPE)
	(arcade.get_node("%Pause/%Leave") as Button).pressed.emit()
	await ticks(2)
	check(not basketball.is_open() and gameplay.modes.is_exploring(), "Rời sân in the pause leaves the court")


## A press and a swipe at the rim that keep holding; returns where the pointer is.
func _hold_aim(screen: ShootoutScreen) -> Vector2:
	var from := Vector2(500, 200)
	await _press(from, MOUSE_BUTTON_LEFT, true)
	var motion := InputEventMouseMotion.new()
	motion.position = from + screen.camera.swipe_for_rim(screen.ball.position)
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion, true)
	await ticks(1)
	return motion.position


## SEC-02 (audit 2026-12-11): a player faster than any person, who presses, pulls at the rim and lets go in the same
## frame the moment the ball can be aimed, plays a whole Arcade round; it holds no more throws than
## ShootoutRules.max_attempts(), and the server's replay of its throws (SEC-H2) gives the screen's own summary.
func _test_fastest_round() -> void:
	var screen := await _start("%PlayShootout")
	var params := screen.params
	var finishes := record(screen.round_finished)
	var at := Vector2(500, 200)
	for frame in 5400:
		if not finishes.is_empty():
			break
		if screen._can_press_aim() and not screen.aiming:
			var drag := screen.camera.swipe_for_rim(screen.params.spot_point(screen.rules.spot_index))
			for step in 3:
				var event: InputEvent
				if step == 1:
					var motion := InputEventMouseMotion.new()
					motion.position = at + drag
					motion.button_mask = MOUSE_BUTTON_MASK_LEFT
					event = motion
				else:
					var button := InputEventMouseButton.new()
					button.button_index = MOUSE_BUTTON_LEFT
					button.pressed = step == 0
					button.position = at if step == 0 else at + drag
					event = button
				root.push_input(event, true)
		await ticks(1)
	var summary: Dictionary = finishes[0][0] if not finishes.is_empty() else {}
	var most := ShootoutRules.max_attempts(params, params.duration)
	var expected := summary.duplicate()
	expected.erase("throws")
	expected["mismatches"] = 0
	var replayed := ShootoutRules.replay(summary.get("throws", PackedFloat32Array()), params, params.duration)
	check(not summary.is_empty() and replayed == expected,
			"The server's replay of the fastest round gives its summary: %d/%d, %d points, best streak %d (%s, replay %s)" % [
			int(summary.get("makes", 0)), int(summary.get("attempts", 0)), int(summary.get("points", 0)),
			int(summary.get("best_streak", 0)), expected, replayed])
	check(int(summary.get("attempts", 0)) <= most and int(summary.get("attempts", 0)) >= most - 10,
			"with no more than the %d throws a round holds, and not far below them (%d)" % [most, int(summary.get("attempts", 0))])
	basketball.close()
	await ticks(1)


## From 0:40 left the hoop slides: announced once, drawn where the flying ball meets it, one point more for a make; it
## waits while the game is paused.
func _test_moving_hoop() -> void:
	var screen := await _start("%PlayShootout")
	var fx := screen.get_node("%ShotFx") as ShotFx
	var hoop := screen.get_node("%HoopView") as CourtView
	var grades := await _shoot_at_rim(screen)
	await _ready_for_ball(screen)
	check(screen.hoop_x() == 0.0 and hoop.hoop_x == 0.0, "The hoop stands still at first")
	var stage := screen.params.hoop_stages[0]
	screen.rules.time_left = screen.params.duration - stage.x + 0.02
	await ticks(3)
	var word := ShotFx.MOVING_WORD % screen.params.moving_bonus
	check(fx.texts().count(word) == 1 and screen.audio.played.has(&"whistle"), "The moving hoop is announced (%s)" % [fx.texts()])
	await ticks(60)
	check(hoop.hoop_x != 0.0 and hoop.hoop_x == screen.hoop_x() and not fx.texts().has(word), "and slides")
	screen.pause()
	var stays := screen.hoop_x()
	await ticks(30)
	check_eq(screen.hoop_x(), stays, "but not while paused")
	screen.resume()
	# Half a flight before it turns, a swipe straight at the hoop goes in.
	screen.rules.time_left = screen.params.duration - (stage.x + stage.z * 1.25 - ShotSolver.seconds_to_rim(screen.params) / 2.0)
	await ticks(1)
	grades = record(screen.shot_resolved)
	await _drag(screen, screen.camera.swipe_for_rim(screen.ball.position, screen.hoop_x()), Vector2(500, 200))
	var apart := 0.0
	while grades.is_empty() and screen.ball.phase == BallSim.Phase.FLYING:
		await ticks(1)
		if screen.ball.phase == BallSim.Phase.FLYING:
			apart = maxf(apart, absf(hoop.hoop_x - screen.params.hoop_x(screen.ball.clock)))
	check_eq(apart, 0.0, "The hoop is drawn where the ball meets it")
	var result: Dictionary = grades[0][1] if not grades.is_empty() else {}
	check(not grades.is_empty() and ShootoutRules.is_make(grades[0][0]) and int(result.extra) >= screen.params.moving_bonus,
			"A swipe at the hoop just before it turns scores, with the extra point (%s)" % [grades])
	basketball.close()
	await ticks(1)


## A phone that draws 8 to 25 frames a second: the quickest player's whole round is still one the server takes, with the
## screen's own numbers.
func _test_slow_frames() -> void:
	for frames: int in [8, 12, 15, 25]:
		var screen := await _start("%PlayShootout")
		screen.set_process(false)
		for frame in 90 * frames:
			if not screen.rules.running:
				break
			if screen._can_press_aim() and not screen.aiming:
				screen._begin_aim(Vector2(500, 200))
				screen._end_aim(Vector2(500, 200) + screen.camera.swipe_for_rim(screen.ball.position, screen.hoop_x()))
			screen._process(1.0 / frames)
		check(not screen.rules.running, "The round ends")
		var summary := screen.rules.summary()
		var replayed := ShootoutRules.replay(summary.get("throws", PackedFloat32Array()), screen.params, screen.params.duration)
		check(int(summary.get("points", -1)) == int(replayed.get("points", -2)) and int(replayed.get("mismatches", -1)) == 0,
				"%d frames a second: %d throws, %d points, the server counts %d" % [frames, int(summary.get("attempts", 0)),
				int(summary.get("points", -1)), int(replayed.get("points", -2))])
		basketball.close()
		await ticks(1)


func _start(button: String) -> ShootoutScreen:
	var menu := await _open_menu()
	(menu.get_node(button) as Button).pressed.emit()
	await ticks(2)
	return basketball.screen as ShootoutScreen


## Changing the spot in the middle of a swipe drops the aim and frees the pointer.
## Cú ném hôm nay (PX-37): ten throws, its result, the best kept, a text to pass on, yesterday's set.
func _test_daily() -> void:
	var day := [20445]  # Toàn ném xa: no wind, so a swipe at the rim goes in
	basketball.today = func() -> int: return day[0]
	var menu := await _open_menu()
	var play := menu.get_node("%PlayDaily") as Button
	check_eq(play.text, "Cú ném hôm nay", "The court menu offers Cú ném hôm nay")
	play.pressed.emit()
	await ticks(2)
	var screen := basketball.screen as ShootoutScreen
	var hud := screen.get_node("%Hud") as ShootoutHud
	_check_screen(hud, {"%Score": "0/0", "%Caption": "Toàn ném xa", "%Clock": "Quả 1/10"}, "Daily HUD")
	var rounds := record(basketball.round_finished)
	var best := basketball.best_points
	for index in DailyShot.SHOTS:
		check(await _ready_for_ball(screen) and _at_spot(screen, index), "Daily throw %d from its spot" % (index + 1))
		if index == 1:
			await _drag(screen, Vector2(0, -30))
			await _wait_for(func() -> bool: return screen.rules.shots.size() == 2)
		else:
			await _shoot_at_rim(screen)
	check(await _wait_for(func() -> bool: return basketball.screen is DailyShotResult), "The tenth throw ends the set")
	var result := basketball.screen as DailyShotResult
	_check_screen(result, {"%DayLabel": "Đề ngày 23/12 · Toàn ném xa", "%Makes": "9/10 vào rổ", "%Best": "Tốt nhất của bạn với đề này: 9/10", "%OtherDay": "Đề hôm qua"}, "Daily result")
	check(rounds.is_empty() and basketball.best_points == best, "It is no Arcade round")
	(result.get_node("%Copy") as Button).pressed.emit()
	await ticks(1)
	_check_screen(result, {"%Note": DailyShotResult.COPIED}, "Daily result, copied")
	result.set_touch_enabled(true)
	await ticks(1)
	_check_screen(result, {}, "Daily result, touch")
	(result.get_node("%OtherDay") as Button).pressed.emit()
	await ticks(2)
	screen = basketball.screen as ShootoutScreen
	check(screen != null and screen.rules.daily and screen.params.spots == DailyShot.params_for(screen.params, 20444).spots, "Yesterday's set can still be played")
	screen.pause()
	(screen.get_node("%Pause/%Leave") as Button).pressed.emit()
	await ticks(2)
	menu = await _open_menu()
	check_eq((menu.get_node("%PlayDaily") as Button).text, "Cú ném hôm nay 9/10", "The menu shows the best try")
	_check_screen(menu, {}, "Menu with a daily best")
	menu.set_touch_enabled(true)
	await ticks(1)
	_check_screen(menu, {}, "Menu, touch")
	check(menu.get_node("Cards/ShootoutCard").size.y <= 244.0, "and the card keeps its size (%s)" % menu.get_node("Cards/ShootoutCard").size)
	basketball.close()
	day[0] = 20446
	menu = await _open_menu()
	check_eq((menu.get_node("%PlayDaily") as Button).text, "Cú ném hôm nay", "A new day starts without one")
	basketball.close()
	await ticks(1)


func _test_cancelled_aim() -> void:
	var screen := await _start("%PlayPractice")
	var finishes := record(screen.round_finished)
	var at := await _hold_aim(screen)
	check(screen.aiming and screen.can_throw(), "Holding a swipe in Luyện tập")
	await _tap_key(KEY_RIGHT)
	check(not screen.aiming, "Changing the spot drops the aim")
	await _press(at, MOUSE_BUTTON_LEFT, false)
	check_eq(screen.rules.attempts, 0, "and letting go throws nothing")
	check(await _ready_for_ball(screen) and _at_spot(screen, 1), "The camera reaches the new spot")
	var grades := await _shoot_at_rim(screen)
	check(grades.size() == 1 and screen.rules.attempts == 1, "and the next swipe throws at once")
	check(finishes.is_empty(), "Luyện tập never reports a round")
	basketball.close()
	await ticks(1)


## Alt-Tab or another tab: before the first throw nothing is spent, in the middle of a flight the ball waits.
func _test_left_window() -> void:
	var screen := await _start("%PlayShootout")
	var at := await _hold_aim(screen)
	screen.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	check(screen.paused and not screen.aiming, "Leaving the window cancels the aim and pauses")
	await _press(at, MOUSE_BUTTON_LEFT, false)
	screen.resume()
	await _press(at, MOUSE_BUTTON_LEFT, false)
	await ticks(10)
	check(screen.rules.attempts == 0 and not screen.rules.clock_started and screen.rules.time_left == screen.params.duration,
			"Before the first throw it spends no throw and no clock")
	var grades := record(screen.shot_resolved)
	await _drag(screen, screen.camera.swipe_for_rim(screen.ball.position), Vector2(500, 200))
	await ticks(10)
	check(screen.ball.phase == BallSim.Phase.FLYING, "The ball is in the air")
	screen.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	screen.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	var ball_at := screen.ball.position
	var left := screen.rules.time_left
	await ticks(90)
	check(screen.ball.position == ball_at and screen.rules.time_left == left and grades.is_empty(), "Leaving the window holds the ball and the clock")
	screen.resume()
	check(await _wait_for(func() -> bool: return not grades.is_empty()), "Back in the game it flies on")
	await ticks(60)
	var gained := int((grades[0][1] as Dictionary).gained) if not grades.is_empty() else -1
	check(grades.size() == 1 and screen.rules.attempts == 1 and screen.rules.points == gained, "and is counted once (%s)" % [grades])
	basketball.close()
	await ticks(1)


## A press before the next ball came: held, it aims from where it pressed once the ball is there; let go early, it throws
## nothing, and the next press aims again.
func _test_early_press() -> void:
	var screen := await _start("%PlayShootout")
	var at := Vector2(500, 200)
	await _drag(screen, screen.camera.swipe_for_rim(screen.ball.position), at)
	await _press(at, MOUSE_BUTTON_LEFT, true)
	check(not screen.aiming and screen.ball.phase == BallSim.Phase.FLYING, "A press while the ball flies does not aim")
	await _press(at, MOUSE_BUTTON_LEFT, false)
	check(await _ready_for_ball(screen), "The next ball comes")
	await ticks(2)
	check(not screen.aiming and screen.rules.attempts == 1, "and a press let go before that is forgotten")
	await _drag(screen, screen.camera.swipe_for_rim(screen.ball.position), at)
	await _hold_aim(screen)
	check(not screen.aiming, "A press held while the ball flies")
	check(await _wait_for(func() -> bool: return screen.aiming), "aims as soon as the next ball is there")
	check(screen.can_throw() and screen.ball.phase == BallSim.Phase.HELD, "with the swipe made so far")
	await _press(at + Vector2(0, -80), MOUSE_BUTTON_LEFT, false)
	check(screen.rules.attempts == 3 and screen.ball.phase == BallSim.Phase.FLYING, "and letting go throws once")
	await _press(at, MOUSE_BUTTON_LEFT, true)
	await _tap_key(KEY_ESCAPE)
	check(not screen.paused, "Esc drops an early press before it pauses")
	await _ready_for_ball(screen)
	await ticks(2)
	check(not screen.aiming and screen.rules.attempts == 3, "and it never aims")
	await _press(at, MOUSE_BUTTON_LEFT, false)
	basketball.close()
	await ticks(1)


## A ball that left the hands before 0:00 counts once; no ball is thrown after it.
func _test_buzzer_beater() -> void:
	var screen := await _start("%PlayShootout")
	var grades := record(screen.shot_resolved)
	var finishes := record(screen.round_finished)
	await _drag(screen, screen.camera.swipe_for_rim(screen.ball.position), Vector2(500, 200))
	screen.rules.time_left = 0.05
	check(await _wait_for(func() -> bool: return screen.rules.buzzer_pending), "The clock reaches 0:00 with the ball in the air")
	await _drag(screen, Vector2(0, -60), Vector2(500, 200))
	check(await _wait_for(func() -> bool: return not grades.is_empty()), "The ball still lands")
	await _drag(screen, Vector2(0, -60), Vector2(500, 200))
	check(await _wait_for(func() -> bool: return basketball.screen is ShootoutResult), "and then the round ends")
	var summary: Dictionary = finishes[0][0] if not finishes.is_empty() else {}
	check(grades.size() == 1 and finishes.size() == 1 and int(summary.get("attempts", -1)) == 1 and int(summary.get("makes", -1)) == 1,
			"The last ball counts once and nothing is thrown after it (%s)" % [summary])
	basketball.close()
	await ticks(1)


## A streak of 3: the net, then the words, then "Nóng tay!" and the cheer; aiming again clears them. With less motion
## nothing shakes, bursts or slows down, and the words still show.
func _test_hot_streak() -> void:
	for reduced: bool in [false, true]:
		basketball.settings.set_value(SettingsPage.SECTION, SettingsPage.FOOTBALL_REDUCED, reduced)
		var screen := await _start("%PlayShootout")
		var fx := screen.get_node("%ShotFx") as ShotFx
		var label := "Less motion" if reduced else "Full motion"
		screen.rules.streak = 2
		var grades := await _shoot_at_rim(screen)
		check(grades.size() == 1 and screen.rules.streak == 3, "%s: the third make in a row" % label)
		check_eq(fx._bits.is_empty(), reduced, "%s: confetti" % label)
		check_eq(fx._shake_left <= 0.0, reduced, "%s: shake" % label)
		check_eq(screen._slow_left <= 0.0, reduced, "%s: slow motion" % label)
		check(not fx.texts().has(ShotFx.HOT_WORD) and not screen.audio.played.has(&"cheer"), "%s: the net comes first" % label)
		check(await _wait_for(func() -> bool: return fx.texts().has(ShotFx.HOT_WORD) and screen.audio.played.has(&"cheer"), 30),
				"%s: then Nóng tay! and the cheer (%s, %s)" % [label, fx.texts(), screen.audio.played])
		check(await _wait_for(func() -> bool: return screen.ready_to_aim(), 60), "%s: the next ball comes" % label)
		check(fx.texts().has(ShotFx.HOT_WORD), "%s: while the word still shows" % label)
		await _hold_aim(screen)
		check(screen.aiming and screen.can_throw() and not fx.texts().has(ShotFx.HOT_WORD), "%s: aiming at once clears it" % label)
		basketball.close()
		await ticks(1)
	basketball.settings.set_value(SettingsPage.SECTION, SettingsPage.FOOTBALL_REDUCED, false)


## A spot that went badly: the result names it and Tập góc này opens Luyện tập there.
func _test_weak_spot() -> void:
	var screen := await _start("%PlayShootout")
	screen.rules.spot_index = 5
	screen._glide_to_spot()
	for i in 3:
		await _ready_for_ball(screen)
		var misses := record(screen.shot_resolved)
		await _drag(screen, Vector2(0, -30), Vector2(400, 250))
		await _wait_for(func() -> bool: return not misses.is_empty())
	screen.rules.time_left = 0.1
	check(await _wait_for(func() -> bool: return basketball.screen is ShootoutResult), "The round ends")
	var result := basketball.screen as ShootoutResult
	await ticks(1)
	check((result.get_node("%SpotRow") as Control).visible, "A spot missed three times is offered for practice")
	check_eq((result.get_node("%SpotLabel") as Label).text, "Góc phải 3 điểm: vào 0/3", "by its name")
	(result.get_node("%SpotLabel") as Label).text = "Chính giữa 2 điểm: vào 20/40"
	_check_screen(result, {"%PracticeSpot": "Tập góc này"}, "Weak spot")
	var row := (result.get_node("%SpotRow") as Control).get_global_rect()
	check(SAFE.encloses(row) and row.position.y >= (result.get_node("Card") as Control).get_global_rect().end.y, "under the card, inside the safe margin (%s)" % row)
	check((result.get_node("%Replay") as Button).has_focus(), "Chơi lại keeps the keyboard")
	check(await _wait_for(func() -> bool: return not result.has_node("ResultSlide"), 40), "The result has slid into its place")
	await _tap_key(KEY_DOWN)
	check((result.get_node("%PracticeSpot") as Button).has_focus(), "↓ goes to Tập góc này")
	await _tap_key(KEY_ENTER)
	await ticks(2)
	var practice := basketball.screen as ShootoutScreen
	check(practice != null and practice.practice and _at_spot(practice, 5), "which opens Luyện tập at that spot")
	basketball.close()
	await ticks(1)


func gameplay_look() -> AvatarLook:
	return game.gameplay.player.paperdoll().look
