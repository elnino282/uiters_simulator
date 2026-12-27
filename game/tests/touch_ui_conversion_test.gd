extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/touch_ui_conversion_test.gd
## Comprehensive verification of Figma A00–A42 mobile/touch UI conversions across onboarding,
## campus HUD/menus/dialogues, minigames (Shootout, Versus Basketball, Head Football, Piano),
## and Classroom, plus clean desktop parity when touch mode is disabled.

const TEST_SETTINGS := "user://test_touch_ui_conversion_settings.cfg"


func run_tests() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	TouchSettings.reset_session_touch()
	await _test_title_login_connection()
	await _test_character_and_room_compose_bars()
	await _test_compose_bar_finger_tap()
	await _test_campus_hud_prompt_quest_dialogue_sign()
	await _test_chat_and_menus()
	await _test_reward_dialog()
	await _test_discord_touch_actions()
	await _test_shootout_and_versus_menus()
	await _test_piano_touch_conversion()
	await _test_classroom_touch_conversion()
	TouchSettings.reset_session_touch()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


func _press_at(pos: Vector2, index: int = 0) -> void:
	var down := InputEventScreenTouch.new()
	down.index = index
	down.pressed = true
	down.position = pos
	Input.parse_input_event(down)
	await ticks(1)
	var up := InputEventScreenTouch.new()
	up.index = index
	up.pressed = false
	up.position = pos
	Input.parse_input_event(up)
	await ticks(1)


func _hit_rect(control: Control) -> Rect2:
	if control is TouchHitButton:
		return (control as TouchHitButton).global_touch_hit_rect()
	return control.get_global_rect()


func _has_min_hit(control: Control, min_size: Vector2 = Vector2(44.0, 44.0)) -> bool:
	return _hit_rect(control).size.x >= min_size.x - 0.1 and _hit_rect(control).size.y >= min_size.y - 0.1


## A finger's tap as a phone sends it: the engine adds the emulated click before each touch event.
func _finger_tap(pos: Vector2) -> void:
	for pressed: bool in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.pressed = pressed
		touch.position = root.get_final_transform() * pos
		Input.parse_input_event(touch)
		await ticks(2)


func _finger_swipe(from: Vector2, travel: Vector2) -> void:
	# ScrollContainer checks whether the display supports touch before acting on the emulated drag.
	var was_emulating := Input.emulate_touch_from_mouse
	Input.emulate_touch_from_mouse = true
	var transform := root.get_final_transform()
	var press := InputEventScreenTouch.new()
	press.pressed = true
	press.position = transform * from
	Input.parse_input_event(press)
	await ticks(2)
	var step := travel / 4.0
	for n: int in range(1, 5):
		var drag := InputEventScreenDrag.new()
		drag.position = transform * (from + step * n)
		drag.relative = transform.basis_xform(step)
		drag.screen_relative = drag.relative
		Input.parse_input_event(drag)
		await ticks(2)
	var release := InputEventScreenTouch.new()
	release.position = transform * (from + travel)
	Input.parse_input_event(release)
	await ticks(2)
	Input.emulate_touch_from_mouse = was_emulating


func _test_title_login_connection() -> void:
	var title := await mount_control("res://scenes/ui/title_screen.tscn") as TitleScreen
	title.animate = false
	title.handle_navigation = false
	title.set_touch_enabled(true)
	await ticks(1)
	check_eq((title.get_node("%Start") as Control).size.y, 44.0, "A03: Title Bắt đầu is 44 px tall on touch")
	title.set_touch_enabled(false)
	await ticks(1)
	check_eq((title.get_node("%Start") as Control).size.y, 24.0, "Title restores 24 px desktop height")
	title.get_parent().free()

	var login := await mount_control("res://scenes/ui/login_screen.tscn") as LoginScreen
	login.set_touch_enabled(true)
	login.open(true, "client-id", "", "", true)
	await ticks(2)
	check((login.get_node("%Google") as Control).size.y >= 44.0, "A04: Google login button >= 44 px tall on touch")
	var dev_name := login.get_node("%DevName") as LineEdit
	check(dev_name.size.y >= 44.0 and (login.get_node("%DevLogin") as Control).size.y >= 44.0,
			"A04: DevName and DevLogin >= 44 px tall on touch")
	check(not dev_name.has_focus(), "A04: LoginScreen skips auto-focusing DevName on touch so IME waits for tap")
	await tap_gui(dev_name.get_global_rect().get_center())
	var login_bar := login.get_node("TouchComposeBar") as TouchComposeBar
	check(login_bar.visible and login_bar.is_open_for(dev_name), "A04: Tapping DevName opens top TouchComposeBar")
	login_bar._field.text = "Lan Anh"
	login_bar._field.text_changed.emit("Lan Anh")
	var logins := record(login.dev_login_requested)
	await _finger_tap((login.get_node("%DevLogin") as Control).get_global_rect().get_center())
	check(not login_bar.visible, "RESP-02: A finger tap on Vào outside the compose bar closes it")
	check_eq(logins, [["Lan Anh"]], "RESP-02: and the same tap logs in with the typed name")
	login.show_refusal(LoginRules.Refusal.ALREADY_ONLINE)
	login.set_touch_enabled(false)
	login.open(true, "", "", "Lan", false)
	await ticks(1)
	check(dev_name.has_focus(), "Desktop LoginScreen keeps DevName focus on open")
	login.get_parent().free()

	var conn := await mount_control("res://scenes/ui/connection_screen.tscn") as ConnectionScreen
	conn.set_touch_enabled(true)
	conn.open(NetClient.FAILED_TEXT, false)
	await ticks(2)
	check((conn.get_node("Card") as Control).size.x >= 340.0, "A05: Connection card widens for touch")
	check((conn.get_node("%Retry") as Control).size.y >= 44.0, "A05: Retry button >= 44 px on touch")
	check((conn.get_node("%Offline") as Control).size.y >= 44.0, "A05: Offline button >= 44 px on touch")
	conn.set_touch_enabled(false)
	await ticks(1)
	check_eq((conn.get_node("Card") as Control).size.x, 300.0, "Connection card restores 300 px desktop width")
	conn.get_parent().free()


func _test_character_and_room_compose_bars() -> void:
	var char_scr := await mount_control("res://scenes/ui/character_screen.tscn") as CharacterScreen
	char_scr.set_touch_enabled(true)
	char_scr.open("An", &"major_se")
	await ticks(2)
	check_eq((char_scr.get_node("%HairStylePrev") as Control).size, Vector2(32, 32), "A06: Hair arrow is 32x32 on touch")
	var first_swatch := (char_scr.get_node("%HairColourSwatches") as Node).get_child(0) as Control
	check_eq(first_swatch.size, Vector2(28, 28), "A06: Hair swatch is 28x28 on touch")
	for path: String in ["%RotateLeft", "%RotateRight"]:
		var turn := (char_scr.get_node(path) as Control).size
		check(turn.x <= 26.0 and turn.y <= 26.0, "A06: %s stays small in the box's corner, clear of the character (%s)" % [path, turn])
	for path: String in ["%RotateLeft", "%RotateRight", "%SchoolMode", "%SportMode", "%Random", "%NameInput", "%Continue"]:
		var target := char_scr.get_node(path) as Control
		check(_has_min_hit(target), "A06: %s has a 44x44 touch target" % path)
		check(char_scr.get_global_rect().encloses(target.get_global_rect()), "A06: %s stays on screen" % path)
	var preview := char_scr.get_node("PreviewPanel") as Control
	var random := char_scr.get_node("%Random") as Control
	check(preview.get_global_rect().encloses(random.get_global_rect()), "A06: Ngẫu nhiên stays inside the preview panel")
	var customize := char_scr.get_node("CustomPanel") as Control
	for panel: Control in [preview, customize, char_scr.get_node("CardPanel") as Control]:
		check(Rect2(0, 0, 640, 352).encloses(panel.get_global_rect()), "A06: %s keeps the 8 px bottom margin" % panel.name)
	check(not preview.get_global_rect().intersects(customize.get_global_rect()), "A06: Preview controls do not widen over the customization panel")
	# A phone shows no tooltip: the chosen colour's name is under each colour row's title.
	var hair_title := char_scr.get_node("CustomPanel/Rows/HairColourRow/Label") as Label
	var skin_title := char_scr.get_node("CustomPanel/Rows/SkinRow/Label") as Label
	char_scr.pick(&"hair_colour", &"hair_dark_brown")
	char_scr.pick(&"skin", char_scr.catalog.choosable(&"skin")[1].id)
	await ticks(1)
	check_eq(hair_title.text, "Màu tóc\nNâu đậm", "A06: The hair colour row names the chosen colour on touch")
	check_eq(skin_title.text, "Màu da\nTrung bình", "A06: and so does the skin row")
	for title: Label in [hair_title, skin_title]:
		check(title.get_line_count() == 2 and title.get_minimum_size().x <= title.size.x
				and customize.get_global_rect().encloses((title.get_parent() as Control).get_global_rect()),
				"A06: %s fits its row on two lines (%s)" % [title.text.replace("\n", " / "), title.size])
	check(Rect2(0, 0, 640, 352).encloses(customize.get_global_rect())
			and customize.get_global_rect().encloses((char_scr.get_node("%Accessories") as Control).get_global_rect()),
			"A06: The customization panel still keeps its content and the 8 px bottom margin")
	char_scr.set_touch_enabled(false)
	check(hair_title.text == "Màu tóc" and skin_title.text == "Màu da", "A06: Off touch the colour rows keep their titles alone")
	char_scr.set_touch_enabled(true)
	var name_input := char_scr.get_node("%NameInput") as LineEdit
	await tap_gui(name_input.get_global_rect().get_center())
	var char_bar := char_scr.get_node("TouchComposeBar") as TouchComposeBar
	check(char_bar.visible and char_bar.is_open_for(name_input), "A06: Tapping NameInput opens top TouchComposeBar")
	check(_has_min_hit(char_bar._field) and _has_min_hit(char_bar._action), "Compose field and action have 44x44 touch targets")
	char_bar._field.text = "Minh Khôi"
	char_bar._field.text_changed.emit("Minh Khôi")
	check_eq((char_scr.get_node("%CardName") as Label).text, "Minh Khôi", "A06: Compose bar updates CardName live")
	char_bar._action.pressed.emit()
	await ticks(1)
	check(not char_bar.visible, "A06: Pressing Xong closes compose bar")
	char_scr.set_touch_enabled(false)
	await ticks(1)
	check_eq((char_scr.get_node("%HairStylePrev") as Control).custom_minimum_size, Vector2(22, 22), "Character arrows restore desktop minimum size")
	char_scr.get_parent().free()

	var room := await mount_control("res://scenes/ui/room_screen.tscn") as RoomScreen
	room.set_touch_enabled(true)
	room.open("Lan", true)
	await ticks(2)
	for path: String in ["%JoinPublic", "%JoinCode", "%Create", "%Private", "%Listed", "%Back", "%Settings", "%Logout", "%NameInput", "%CodeInput"]:
		var target := room.get_node(path) as Control
		check(target.visible and _has_min_hit(target), "A07: %s has a visible 44x44 touch target" % path)
		check(room.get_global_rect().encloses(target.get_global_rect()), "A07: %s stays on screen" % path)
	for card_buttons: Array in [["CardPublic", "%JoinPublic"], ["CardCode", "%JoinCode"], ["CardCreate", "%Create", "%Listed"]]:
		var card := room.get_node(card_buttons[0]) as Control
		for path: String in card_buttons.slice(1):
			var target := room.get_node(path) as Control
			check(card.get_global_rect().encloses(target.get_global_rect()), "A07: %s stays inside %s" % [path, card.name])
	var old_code_row := room.get_node("%CodeInput").get_parent() as Control
	var joins := record(room.join_requested)
	var code_input := room.get_node("%CodeInput") as LineEdit
	await tap_gui(code_input.get_global_rect().get_center())
	var room_bar := room.get_node("TouchComposeBar") as TouchComposeBar
	check(room_bar.visible and room_bar.is_open_for(code_input), "A07: Tapping CodeInput opens top TouchComposeBar")
	check(room_bar._panel.offset_top <= 20.0, "A07: Compose bar stays at top above mobile keyboard")
	room_bar._field.text = "k7f2qa"
	room_bar._field.text_changed.emit("k7f2qa")
	check_eq((room.get_node("%Code1") as Label).text, "K", "A07: Code boxes mirror compose bar live")
	room_bar._action.pressed.emit()
	await ticks(1)
	check_eq(joins, [["Lan", "K7F2QA"]], "A07: Vào button submits the entered room code")
	room.set_touch_enabled(false)
	await ticks(2)
	check_eq(old_code_row.custom_minimum_size.y, 28.0, "A07: Room code row restores desktop height")
	var top_actions := room.get_node("TopActions") as Control
	check_eq(top_actions.size.y, 26.0, "A07: TopActions restores desktop height")
	check_eq(top_actions.get_global_rect().end.x, 612.0, "A07: TopActions preserves right edge on desktop restore")
	room.get_parent().free()


func _test_compose_bar_finger_tap() -> void:
	var char_scr := await mount_control("res://scenes/ui/character_screen.tscn") as CharacterScreen
	char_scr.set_touch_enabled(true)
	char_scr.open("An", &"major_se")
	await ticks(2)
	var name_input := char_scr.get_node("%NameInput") as LineEdit
	var bar := char_scr.get_node("TouchComposeBar") as TouchComposeBar
	var name_at := name_input.get_global_rect().get_center()
	var closes := record(bar.closed)
	var presses: Array[String] = []
	var note_press := func(event: InputEvent) -> void:
		if event.is_pressed():
			presses.append("%s %s" % [event.get_class(), event.device == InputEvent.DEVICE_ID_EMULATION])
	name_input.gui_input.connect(note_press)

	await _finger_tap(name_at)
	check_eq(presses, ["InputEventMouseButton true", "InputEventScreenTouch false"],
			"One finger tap reaches the field as an emulated click, then the touch")
	check(bar.is_open_for(name_input), "A finger tap on the field opens the compose bar and it stays open")
	check_eq(closes.size(), 0, "The second event of the tap does not close the bar")
	check(bar._field.has_focus(), "The bar's own field has the focus, for the phone's keyboard")

	var sent := record(char_scr.profile_submitted)
	await _finger_tap((char_scr.get_node("%Continue") as Control).get_global_rect().get_center())
	check(not bar.visible and closes.size() == 1, "A finger tap outside the bar closes it once")
	check_eq(sent.size(), 1, "RESP-02: and that one tap reaches the button under it")

	await _finger_tap(name_at)
	check(bar.is_open_for(name_input), "Tapping the field again opens the bar again")
	await _finger_tap(name_at)
	check(not bar.visible, "A tap over the field's place, under the scrim, closes the bar and does not reopen it")
	char_scr.get_parent().free()


func _test_campus_hud_prompt_quest_dialogue_sign() -> void:
	var hud := await mount_control("res://scenes/ui/touch/campus_touch_hud.tscn") as CampusTouchHud
	hud.configure(true, true, false)
	await ticks(1)
	var stick_at := (hud.get_node("%Stick") as Control).get_global_rect()
	var menu_at := (hud.get_node("%MenuBtn") as Control).get_global_rect()
	var interact := hud.get_node("%InteractBtn") as TouchActionButton
	check((hud.get_node("%Stick") as VirtualStick).base_texture != null and (hud.get_node("%Stick") as VirtualStick).knob_texture != null,
			"The campus stick uses separate base and moving knob artwork")
	check(menu_at.position.y < interact.get_global_rect().position.y
			and (hud.get_node("%MenuBtn") as TouchActionButton).skin_texture != null,
			"The textured Menu sits above the interaction controls")
	check(interact.skin_texture != null and interact.skin_caption_size > 0, "The hand icon has a live action caption")
	var caption_font := interact.get_theme_font(&"font", &"UiInkLabel")
	for word: String in ["Tương tác", "Xuống", "Chơi"]:
		var fitted := TouchActionButton.fitted_caption_size(caption_font, word, interact.skin_caption_size, interact.size.x)
		check(fitted <= interact.skin_caption_size and caption_font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fitted).x
				<= interact.size.x - TouchActionButton.CAPTION_MARGIN * 2.0,
				"The caption %s fits inside the round interaction button" % word)
	check_eq(TouchActionButton.fitted_caption_size(caption_font, "Ra", interact.skin_caption_size, interact.size.x),
			interact.skin_caption_size, "A short caption keeps its authored size")
	var interact_at := interact.get_global_rect()
	hud.configure(true, true, true)
	await ticks(1)
	check_eq((hud.get_node("%Stick") as Control).get_global_rect(), stick_at, "The joystick stays in place when Chat appears")
	check_eq((hud.get_node("%MenuBtn") as Control).get_global_rect(), menu_at, "Menu keeps its position")
	check_eq(interact.get_global_rect(), interact_at, "The interaction button stays under the same thumb")
	for path: String in ["%ChatBtn", "%MenuBtn", "%InteractBtn"]:
		check(_has_min_hit(hud.get_node(path) as Control, Vector2(50, 50)), "A08: %s has a 50 px touch target" % path)
	check(hud.get_node_or_null("%MapBtn") == null, "The map has no separate touch HUD button")
	hud.set_has_focus(true, &"interact_alt", "Ra sân")
	check_eq(interact.label_text, "Ra", "Touch interaction shows an action word")
	hud.set_has_focus(true, &"interact", "Xem phòng A118")
	check_eq(interact.label_text, "Xem", "also for a room that is only looked into")
	hud.set_has_focus(true, &"interact_alt", "Ra sân")
	var detector := InteractionDetector.new()
	var exit := Interactable.new()
	exit.interact_action = &"interact_alt"
	detector.fallback = exit
	hud.add_child(detector)
	hud.add_child(exit)
	var requests := record(detector.interaction_requested)
	interact._set_pressed(true)
	await ticks(1)
	check(requests.is_empty() and not Input.is_action_pressed(&"interact_alt"), "Touch waits to distinguish a tap from a hold")
	interact._set_pressed(false)
	await ticks(1)
	check_eq(requests, [[exit]], "A short release sends the focused target's alternate action exactly once")
	interact._set_pressed(true)
	hud.set_has_focus(false)
	interact._set_pressed(false)
	await ticks(1)
	check(requests.size() == 1 and not Input.is_action_pressed(&"interact_alt") and interact.label_text == "Tương tác",
			"Changing focus cancels the pending tap and restores the touch label")
	hud.get_parent().free()

	var prompt := await mount_control("res://scenes/ui/interaction_prompt.tscn") as InteractionPrompt
	prompt.set_touch_enabled(true)
	var target := Interactable.new()
	target.prompt = "Ngồi vào chỗ"
	target.position = Vector2(280, 200)
	prompt.get_parent().add_child(target)
	prompt.show_target(target, false)
	await ticks(1)
	check(not (prompt.get_node("%Key") as Control).visible, "A09/A39: Touch mode hides [E] keycap above target")
	check_eq((prompt.get_node("%Tag") as Control).position.x, 0.0, "A09/A39: Prompt tag starts at x=0")
	check_eq(prompt.size.y, 19.0, "InteractionPrompt keeps 19 px visual bar height on touch")
	var hit_rect := prompt.touch_hit_rect()
	check(hit_rect.size.x >= 44.0 and hit_rect.size.y >= 44.0, "InteractionPrompt expands hit area to >= 44x44 on touch")
	var prompt_clicks := record(prompt.prompt_clicked)
	# Tap inside expanded top hit margin (above the 19 px visual rect) via Viewport GUI touch dispatch.
	var margin_tap := prompt.get_global_rect().get_center() - Vector2(0.0, 18.0)
	var p_down := InputEventScreenTouch.new()
	p_down.index = 0
	p_down.pressed = true
	p_down.position = margin_tap
	root.push_input(p_down, true)
	var p_up := InputEventScreenTouch.new()
	p_up.index = 0
	p_up.pressed = false
	p_up.position = margin_tap
	root.push_input(p_up, true)
	await ticks(1)
	check_eq(prompt_clicks.size(), 1, "Tapping expanded 44x44 hit margin triggers prompt_clicked")
	# Emulated mouse duplicate must be ignored cleanly.
	var emu := InputEventMouseButton.new()
	emu.button_index = MOUSE_BUTTON_LEFT
	emu.pressed = true
	emu.device = InputEvent.DEVICE_ID_EMULATION
	emu.position = prompt.get_global_rect().get_center()
	emu.global_position = emu.position
	root.push_input(emu, true)
	await ticks(1)
	check_eq(prompt_clicks.size(), 1, "InteractionPrompt ignores DEVICE_ID_EMULATION click")
	prompt.set_touch_enabled(false)
	await ticks(1)
	check_eq(prompt.touch_hit_rect().size.y, 19.0, "InteractionPrompt restores 19 px hit rect on desktop")
	await tap_gui(margin_tap)
	check_eq(prompt_clicks.size(), 1, "Desktop prompt does not trigger outside its 19 px rect")
	prompt.get_parent().free()

	var qhud := await mount_control("res://scenes/ui/quest_hud.tscn") as QuestHud
	var state := GameState.new()
	var quest := QuestDefinition.new()
	quest.quest_id = &"q1"
	quest.title = "Khám phá"
	var obj := QuestObjective.new()
	obj.description = "Đi cổng A"
	quest.objectives.append(obj)
	var tracker := QuestTracker.new(state, [quest])
	qhud.bind(tracker)
	qhud.set_touch_enabled(true)
	qhud.show_daily([{"text": "Đi cổng A", "progress": 0, "target": 1, "done": false}])
	qhud.view = QuestHud.View.CHIP
	await ticks(1)
	check_eq((qhud.get_node("%Chip/Label") as Label).text, "Hôm nay 0/1 · chạm để mở", "A28: Touch mode says to tap the chip, not Tab")
	await tap_gui((qhud.get_node("%Chip") as Control).get_global_rect().get_center())
	check_eq(qhud.view, QuestHud.View.CARD, "A28: Tapping Quest chip expands card")
	await tap_gui(qhud.get_global_rect().get_center())
	check_eq(qhud.view, QuestHud.View.CHIP, "A28: Tapping Quest card folds back to chip")
	var chip := qhud.get_global_rect()
	var below_chip := Vector2(chip.get_center().x, chip.end.y + 4.0)
	await _finger_tap(below_chip)
	check_eq(qhud.view, QuestHud.View.CARD, "A28: A finger just below the visual chip opens the quest once")
	await _finger_tap(qhud.get_global_rect().get_center())
	check_eq(qhud.view, QuestHud.View.CHIP, "A28: A finger folds the card once even with mouse emulation")
	check_eq(Toast.MAP_UNLOCKED_TOUCH, "Đã có bản đồ trong Menu", "A28: Touch map-unlock toast copy")
	qhud.get_parent().free()

	var dbox := await mount_control("res://scenes/ui/dialogue_box.tscn") as DialogueBox
	dbox.set_touch_enabled(true)
	dbox.chars_per_second = 0.0
	var runner := DialogueRunner.new(GameState.new())
	dbox.bind(runner)
	var data := DialogueData.new()
	var line := DialogueLine.new()
	line.speaker = "An"
	line.text = "Chọn?"
	for label: String in ["Đồng ý", "Hỏi thêm", "Quay lại"]:
		var choice := DialogueChoice.new()
		choice.text = label
		line.choices.append(choice)
	data.lines.append(line)
	runner.start(data, &"npc_test")
	await ticks(2)
	for button: Button in dbox.choice_buttons():
		check(_has_min_hit(button), "A10: Dialogue choice buttons have 44x44 touch targets")
		check(Rect2(0, 0, 640, 360).encloses(button.get_global_rect()), "A10: Three choices fit above the dialogue")
	dbox.get_parent().free()

	var sign := await mount_control("res://scenes/ui/sign_view.tscn") as SignView
	sign.set_touch_enabled(true)
	var tex := ImageTexture.create_from_image(Image.create(64, 32, false, Image.FORMAT_RGBA8))
	sign.show_sign(tex)
	await ticks(1)
	check(not (sign.get_node("%Hint") as Control).visible, "A11: SignView hides [E] Đóng on touch")
	var close_btn := sign.get_node("%TouchClose") as Button
	check(close_btn.visible and close_btn.size.x >= 44.0 and close_btn.size.y >= 44.0, "A11: SignView shows >= 44x44 TouchClose")
	await _press_at(Vector2(16, 16))
	check(not sign.visible, "A11: Tapping outside the image closes SignView")
	sign.get_parent().free()


## Nhận vật phẩm: its buttons are finger-height on touch and the box with four items still fits the screen.
func _test_reward_dialog() -> void:
	var dialog := await mount_control("res://scenes/ui/reward_dialog.tscn") as RewardDialog
	var items: Array[ItemDefinition] = []
	for id: String in ["item_club_shirt", "item_youth_union_shirt", "item_freshman_cap", "item_faculty_shirt"]:
		items.append(load("res://data/items/%s.tres" % id) as ItemDefinition)
	dialog.add_reward(items, 2, 50, true)
	await ticks(2)
	var buttons: Array[Button] = []
	for path: String in ["OpenWardrobe", "WearNow", "Accept"]:
		buttons.append(dialog.find_child(path, true, false) as Button)
	var desktop := buttons[2].size.y
	check(desktop < 44.0, "Reward dialog: desktop buttons keep their compact height (%.0f)" % desktop)
	dialog.set_touch_enabled(true)
	await ticks(2)
	var screen := Rect2(0, 0, 640, 360)
	for button in buttons:
		check(button.visible and _has_min_hit(button), "Reward dialog: %s is >= 44x44 on touch (%s)" % [button.name, button.size])
		check(screen.encloses(button.get_global_rect()), "Reward dialog: %s stays on screen" % button.name)
	check(screen.encloses((dialog.get_node("Panel") as Control).get_global_rect()), "Reward dialog: the box with four items fits the screen on touch")
	dialog.set_touch_enabled(false)
	await ticks(2)
	check_eq(buttons[2].size.y, desktop, "Reward dialog: desktop height comes back")
	dialog.get_parent().free()
	await ticks(1)


func _test_chat_and_menus() -> void:
	var chat := await mount_control("res://scenes/ui/chat_panel.tscn") as ChatPanel
	chat.set_touch_enabled(true)
	chat.enabled = true
	await ticks(1)
	check_eq((chat.get_node("%Input") as LineEdit).placeholder_text, ChatPanel.TOUCH_PLACEHOLDER, "A08: Touch chat placeholder says a line is written here")
	chat.open()
	await ticks(2)
	var send_btn := chat.get_node("%Send") as Button
	check(send_btn.visible and send_btn.size.y >= 44.0 and send_btn.size.x >= 44.0, "A12: Send button >= 44x44 when typing on touch")
	check(chat.get_global_rect().position.y <= 80.0 and chat.get_global_rect().end.y <= 180.0, "A12: Chat moves above mobile keyboard")
	var emoji_btn := chat.get_node("%Emoji") as Button
	var quick_btn := chat.get_node("%Quick") as Button
	var prefix_btn := chat.get_node("%Prefix") as Button
	check(emoji_btn.size.x >= 44.0 and emoji_btn.size.y >= 44.0, "Chat Emoji toggle >= 44x44 on touch")
	check(quick_btn.size.x >= 44.0 and quick_btn.size.y >= ChatPanel.TOUCH_TARGET and _has_min_hit(quick_btn),
			"Chat Quick toggle keeps compact bar height and >= 44x44 touch hit rect")
	check(prefix_btn.size.y >= ChatPanel.TOUCH_TARGET and _has_min_hit(prefix_btn),
			"Chat Prefix target button is finger-height and >= 44x44 touch hit rect")
	var sent := record(chat.message_submitted)
	(chat.get_node("%Input") as LineEdit).text = "Xin chào"
	await _finger_tap(send_btn.get_global_rect().end - Vector2(3.0, 3.0))
	check_eq(sent, [["Xin chào"]], "A12: Tapping bottom-right edge of 44px Send submits chat message")
	chat._toggle_drawer(ChatPanel.Drawer.EMOJI)
	await ticks(2)
	var emoji_input := chat.get_node("%Input") as LineEdit
	check(not emoji_input.has_focus(), "Opening the emoji drawer gives the virtual keyboard back")
	var emoji_rects: Array[Rect2] = []
	for slot: Button in chat._emoji_drawer.get_children():
		if not slot.visible:
			continue
		var hit := _hit_rect(slot)
		check(_has_min_hit(slot), "Emoji %s has a 44x44 touch target" % slot.text)
		for prior: Rect2 in emoji_rects:
			if hit.intersects(prior):
				check(false, "Emoji %s does not overlap another touch target" % slot.text)
				break
		emoji_rects.append(hit)
		emoji_input.clear()
		await _finger_tap(Vector2(hit.end.x - 2.0, hit.get_center().y))
		check_eq(emoji_input.text, slot.text, "Touch at the right edge inserts only %s" % slot.text)
	check_eq(emoji_rects.size(), 16, "Landscape chat shows two rows of eight emoji")
	check(not emoji_input.has_focus() and chat._emoji_drawer.visible, "Picking an emoji leaves the picker open and keyboard closed")
	emoji_input.grab_focus()
	await ticks(2)
	check(not chat._emoji_drawer.visible and chat._log.visible, "Tapping the input again closes the emoji drawer")
	emoji_input.clear()
	chat._toggle_drawer(ChatPanel.Drawer.QUICK)
	await ticks(2)
	check(not emoji_input.has_focus(), "Opening quick phrases gives the virtual keyboard back")
	var q0 := chat._quick_row.get_child(0) as Button
	check(q0.size.y >= 44.0, "Chat QuickRow action buttons >= 44 px tall on touch")
	await _finger_tap(q0.get_global_rect().get_center())
	check_eq(sent.size(), 2, "Tapping QuickRow button sends quick phrase immediately")
	chat._toggle_drawer(ChatPanel.Drawer.NONE)
	var outbox := ChatOutbox.new()
	chat.bind_outbox(outbox)
	var fid := outbox.add(ChatOutbox.ROOM, "", "Thử lỗi")
	outbox.fail(fid, "Mất mạng")
	await ticks(1)
	var retry_btn := chat.get_node("%Retry") as Button
	var drop_btn := chat.get_node("%Drop") as Button
	check(retry_btn.size.y >= 44.0 and drop_btn.size.y >= 44.0 and drop_btn.size.x >= 44.0,
			"Chat Retry/Drop action buttons >= 44 px on touch")
	var retries := record(chat.retry_requested)
	await _finger_tap(retry_btn.get_global_rect().get_center())
	check_eq(retries, [[fid]], "Tapping Gửi lại triggers retry_requested")
	chat._toggle_drawer(ChatPanel.Drawer.NONE)
	var notch4 := {"left": 36.0, "top": 24.0, "right": 28.0, "bottom": 20.0}
	chat.apply_safe_area(notch4)
	chat.apply_safe_area(notch4)
	await ticks(2)
	var open_safe := Rect2(36.0, 24.0, 640.0 - 36.0 - 28.0, 360.0 - 24.0 - 20.0)
	check(open_safe.encloses(chat.get_global_rect()), "Open ChatPanel stays inside all 4 safe-area edges (%s)" % chat.get_global_rect())
	chat.keyboard_height_override_px = 210
	await ticks(2)
	check(chat.get_global_rect().end.y <= 360.0 - 20.0, "Open ChatPanel shrinks log above virtual keyboard + bottom inset")
	chat.set_friends({1: true, 2: true, 3: true, 4: true, 5: true}, {1: "An", 2: "Bình", 3: "Chi", 4: "Dũng", 5: "Hà"})
	await _finger_tap(_hit_rect(prefix_btn).get_center())
	await ticks(2)
	var finder_scroll := chat.get_node_or_null("%FinderScroll") as ScrollContainer
	check(finder_scroll != null and finder_scroll.visible, "Tapping Prefix opens friend Finder inside FinderScroll")
	check(chat.get_global_rect().end.y <= 360.0 - 20.0,
			"Open ChatPanel Finder clamps FinderScroll above virtual keyboard + bottom inset (%s)" % chat.get_global_rect())
	await _finger_tap(_hit_rect(prefix_btn).get_center())
	await ticks(1)
	chat.keyboard_height_override_px = -1
	var host_cell := chat.get_parent() as Control
	var orig_scale := root.content_scale_size
	root.content_scale_size = Vector2i(320, 480)
	host_cell.size = Vector2(320, 480)
	chat.get_viewport().size_changed.emit()
	await ticks(2)
	check(chat.get_global_rect().end.x <= 320.0 - 28.0 and chat.get_global_rect().position.x >= 36.0 + ChatPanel.TOUCH_LEFT,
			"ChatPanel adapts width across portrait/resize rotation inside left/right safe-area")
	chat._toggle_drawer(ChatPanel.Drawer.EMOJI)
	await ticks(2)
	check(chat.get_global_rect().end.x <= 320.0 - 28.0 and chat._emoji_drawer.columns < 8,
			"Emoji drawer uses fewer columns when the safe width cannot fit eight")
	chat._toggle_drawer(ChatPanel.Drawer.EMOJI)
	root.content_scale_size = orig_scale
	host_cell.size = Vector2(640, 360)
	chat.get_viewport().size_changed.emit()
	await ticks(2)
	chat.close()
	await ticks(1)
	var folded_bottom := 360.0 - 20.0 - ChatPanel.TOUCH_RECENT_BOTTOM
	check(not (chat.get_node("%Send") as Button).visible and is_equal_approx(chat.get_global_rect().end.y, folded_bottom),
			"A12: Closing fits the chat preview above the joystick and bottom safe-area")
	check(chat.get_global_rect().position.x >= 36.0 + ChatPanel.LEFT, "Folded ChatPanel respects left safe-area")
	chat.add_whisper(77, "Lan", "Tin nhắn chờ", false)
	await ticks(1)
	var priv_btn := chat.get_node("%PrivateUnread") as Button
	check(priv_btn.visible and priv_btn.size.y >= 44.0 and priv_btn.size.x >= 44.0, "Folded PrivateUnread button >= 44x44 on touch")
	chat.apply_safe_area({"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0})
	chat.set_touch_enabled(false)
	await ticks(1)
	check_eq(chat.offset_left, ChatPanel.LEFT, "ChatPanel restores desktop left offset when touch & safe-area clear")
	chat.get_parent().free()

	var inv := await mount_control("res://scenes/ui/invite_card.tscn") as InviteCard
	inv.set_touch_enabled(true)
	inv.show_invite(9, "An mời bạn tới Cổng A")
	await ticks(1)
	var inv_acc := inv.get_node("%Accept") as Button
	var inv_dec := inv.get_node("%Decline") as Button
	check(inv_acc.size.y >= 44.0 and inv_dec.size.y >= 44.0, "InviteCard Đồng ý / Bỏ qua >= 44 px tall on touch")
	var inv_ans := record(inv.answered)
	await _finger_tap(inv_acc.get_global_rect().end - Vector2(4.0, 3.0))
	check_eq(inv_ans, [[9, true]], "Tapping bottom edge of InviteCard Đồng ý triggers accept")
	inv.set_touch_enabled(false)
	inv.show_invite(10, "An mời lại")
	await ticks(1)
	check_eq(inv_acc.size.y, 33.0, "InviteCard restores 33 px button height on desktop")
	inv.get_parent().free()

	var menu := await mount_control("res://scenes/ui/game_menu.tscn") as GameMenu
	menu.set_touch_enabled(true)
	menu.open(GameMenu.Tab.SETTINGS)
	await ticks(2)
	check(not (menu.get_node("CloseHint") as Control).visible, "A13: GameMenu hides Esc CloseHint on touch")
	var mclose := menu.get_node("%Close") as Button
	check_eq(mclose.text, "Đóng", "A13: GameMenu Close says Đóng")
	check(mclose.size.x >= 44.0 and mclose.size.y >= 44.0, "A13: GameMenu Close is >= 44x44 px")
	check((menu.get_node("%Tabs") as Control).size.y >= 44.0, "A13: GameMenu tabs enlarged to >= 44 px for touch")
	var settings := menu.page(GameMenu.Tab.SETTINGS) as SettingsPage
	check(not (settings.get_node("%Columns/Right/Key0") as Control).visible, "A17: Settings hides PC key rows on touch")
	var touch_guide := settings.get_node("%Columns/Right/TouchGuide") as Control
	check(touch_guide.visible, "A17: Settings shows TouchGuide on touch")
	check(not touch_guide.get_children().any(func(n: Node) -> bool: return n is Label and (n as Label).text.contains("[E]")),
			"A17: Settings TouchGuide omits [E] PC keycap")
	for sbtn_path: String in ["%Defaults", "%Privacy", "%Calibrate", "%SwitchRoom", "%Logout", "%TouchOn", "%TouchOff", "%MusicSlider"]:
		var sbtn := settings.get_node(sbtn_path) as Control
		check(_has_min_hit(sbtn, Vector2(50, 50)), "SettingsPage %s has a 50 px touch target" % sbtn_path)
	var settings_scroll := settings.get_node("%SettingsScroll") as ScrollContainer
	check(settings.get_global_rect().encloses(settings_scroll.get_global_rect()) and settings_scroll.get_v_scroll_bar().visible,
			"Settings scrolls inside the 300 px panel")
	var swipe_start := (settings.get_node("%TouchOn") as Button).get_global_rect().get_center()
	await _finger_swipe(swipe_start, Vector2(0.0, -58.0))
	check(settings_scroll.scroll_vertical > 0, "Swiping from a settings toggle scrolls the page")
	var privacy := settings.get_node("%Privacy") as Button
	settings_scroll.ensure_control_visible(privacy)
	await ticks(2)
	check(settings_scroll.get_global_rect().encloses(privacy.get_global_rect()),
			"Scrolling reveals the whole Quyền riêng tư button")
	await _finger_tap(privacy.get_global_rect().get_center())
	await ticks(1)
	check((settings.get_node("%PrivacyInfo") as Control).visible, "Real tap on Quyền riêng tư opens PrivacyInfo")
	settings.open(LocalSettings.new(TEST_SETTINGS), "Lan", true)
	settings.show_privacy(true)
	await ticks(1)
	for pbtn_path: String in ["%PrivacyBack", "%PrivacyPage", "%Credits", "%DeleteAccount"]:
		var pbtn := settings.get_node(pbtn_path) as Control
		check(pbtn.size.y >= 44.0, "SettingsPage %s >= 44 px tall on touch" % pbtn_path)
	var credits := settings.get_node("%Credits") as Button
	check(credits.is_visible_in_tree() and credits.pressed.is_connected(CreditsPage.open)
			and CreditsPage.URL.ends_with("/credits.html"), "LEGAL-01: Quyền riêng tư offers Ghi công, which opens credits.html")
	check((settings.get_node("PrivacyInfo/Buttons") as Control).get_global_rect().end.x <= settings.get_global_rect().end.x + 0.5,
			"LEGAL-01: the four buttons of Quyền riêng tư fit the page on touch")
	settings.show_privacy(false)
	menu.open(GameMenu.Tab.FRIENDS)
	await ticks(1)
	var friends := menu.page(GameMenu.Tab.FRIENDS) as FriendsPage
	check(not (friends.get_node("%FriendName") as LineEdit).has_focus(),
			"A15: Switching to Friends tab skips auto-focusing FriendName on touch")
	check((friends.get_node("%SendRequest") as Control).size.y >= 44.0, "A15: Friends SendRequest >= 44 px tall on touch")
	check(friends.get_node_or_null("TouchComposeBar") != null, "A15: FriendsPage mounts TouchComposeBar")
	friends.set_touch_enabled(false)
	friends.show_list({}, true)
	friends.focus_default()
	await ticks(1)
	var join_match := friends.get_node("%JoinMatch") as Button
	check(join_match.has_focus(), "Desktop FriendsPage focuses a button, not the name field: the digits stay tab keys")
	join_match.release_focus()
	friends.show_list({"friends": [{"id": 11, "name": "Minh Anh", "online": false}]}, true)
	friends.focus_default()
	await ticks(1)
	var first_head := friends.get_node("%FriendList").get_child(0).find_child("Head", true, false) as Button
	check(first_head.has_focus(), "and the first friend when there is one")
	first_head.release_focus()
	friends.show_invites([{"id": 5, "text": "Huy mời gặp ở Sân bóng rổ", "status": ""}])
	friends.show_list({"friends": [{"id": 11, "name": "Minh Anh", "online": true, "room": "Phòng UIT", "here": true, "peer": 501}],
			"incoming": [{"id": 21, "name": "Bảo Ngọc"}], "outgoing": [{"id": 31, "name": "Thu Hà"}]}, true)
	await ticks(1)
	friends.set_touch_enabled(true)
	await ticks(1)
	var inv_buttons := friends.get_node("%Invites").find_children("*", "Button", true, false)
	check(inv_buttons.size() == 2 and (inv_buttons[0] as Button).size.y >= 44.0 and (inv_buttons[1] as Button).size.y >= 44.0,
			"FriendsPage rebuilds pending invite Đồng ý / Bỏ qua >= 44 px when set_touch_enabled toggles")
	var inv_hits := record(friends.invite_answered)
	await _finger_tap((inv_buttons[0] as Button).get_global_rect().end - Vector2(4.0, 3.0))
	check_eq(inv_hits, [[5, true]], "Tapping bottom edge of FriendsPage invite Đồng ý triggers invite_answered")
	var head0 := friends.get_node("%FriendList").get_child(0).get_child(0).get_child(0) as Button
	check(head0.size.y >= 44.0, "FriendsPage friend head row >= 44 px tall on touch")
	head0.pressed.emit()
	await ticks(1)
	for fbtn: Button in friends.get_node("%FriendList").get_child(0).find_children("*", "Button", true, false):
		check(fbtn.size.y >= 44.0, "FriendsPage expanded row button '%s' >= 44 px tall" % fbtn.text)
	menu.get_parent().free()

	var wardrobe := await mount_control("res://scenes/ui/wardrobe_screen.tscn") as WardrobeScreen
	wardrobe.set_touch_enabled(true)
	wardrobe.open(AvatarLook.new(), "Lan", &"major_se", false, [])
	await ticks(2)
	check(not (wardrobe.get_node("CloseHint") as Control).visible, "A13: Wardrobe hides Esc CloseHint on touch")
	check((wardrobe.get_node("%Tabs") as Control).size.y >= 44.0, "A13: Wardrobe tabs enlarged to >= 44 px on touch")
	var wclose := wardrobe.get_node("%Close") as Button
	check(wclose.size.x >= 44.0 and wclose.size.y >= 44.0, "A13: Wardrobe Close is >= 44x44 px")
	var change_title := wardrobe.find_child("ChangeTitle", true, false) as TouchHitButton
	check(change_title != null and _has_min_hit(change_title), "Wardrobe ChangeTitle has >= 44x44 touch hit rect")
	await _finger_tap(change_title.global_touch_hit_rect().position + Vector2(2.0, 2.0))
	await ticks(1)
	check_eq(wardrobe.page, WardrobeScreen.Page.WARDROBE, "Tapping expanded ChangeTitle hit margin switches to WardrobePage")
	check(_has_min_hit(wardrobe.find_child("RotateLeft", true, false) as Control), "Wardrobe RotateLeft >= 44x44 hit rect")
	check(_has_min_hit(wardrobe.find_child("Wear", true, false) as Control), "Wardrobe Wear button >= 44x44")
	wardrobe.get_parent().free()

	var mcard := await mount_control("res://scenes/ui/mini_card.tscn") as MiniCard
	mcard.set_touch_enabled(true)
	var mnotch := {"left": 24.0, "top": 12.0, "right": 20.0, "bottom": 16.0}
	mcard.apply_safe_area(mnotch)
	var profile := {"peer": 8, "name": "Huy", "major": "major_se", "cohort": 2024, "badge": 1, "drl": 50,
			"friend": "friend", "hidden": false, "common": ["Cùng ngành"], "greeting": ChatRules.Greeting.OPEN}
	mcard.show_profile(profile, Vector2(620, 350))
	await ticks(2)
	check(Rect2(32.0, 20.0, 624.0 - 44.0, 344.0 - 28.0).encloses(mcard.get_global_rect()),
			"MiniCard fits inside notch-inset safe rect (%s)" % mcard.get_global_rect())
	var mc_more := mcard.find_child("More", true, false) as TouchHitButton
	await _finger_tap(mc_more.global_touch_hit_rect().get_center())
	await ticks(1)
	check(Rect2(32.0, 20.0, 624.0 - 44.0, 344.0 - 28.0).encloses(mcard.get_global_rect()), "and so does it with the row behind ··· open")
	for cname: String in ["Greet", "Meet", "Whisper", "More", "Hide", "Block", "Report"]:
		var mcbtn := mcard.find_child(cname, true, false) as Control
		check(mcbtn != null and _has_min_hit(mcbtn), "MiniCard %s has >= 44x44 touch hit target" % cname)
	var hidden_sigs := record(mcard.hide_toggled)
	var hide_btn := mcard.find_child("Hide", true, false) as TouchHitButton
	var whisper := mcard.find_child("Whisper", true, false) as TouchHitButton
	var whisper_sigs := record(mcard.whisper_requested)
	check(not _hit_rect(whisper).intersects(_hit_rect(hide_btn)), "Nhắn riêng and Ẩn tin have separate touch targets")
	var whisper_at := whisper.get_global_rect()
	await _finger_tap(Vector2(whisper_at.get_center().x, whisper_at.end.y - 2.0))
	check(whisper_sigs == [[8, "Huy"]] and hidden_sigs.is_empty(), "A tap on the lower edge of Nhắn riêng only opens chat")
	mcard.show_profile(profile, Vector2(620, 350))
	await ticks(1)
	await _finger_tap(mc_more.global_touch_hit_rect().get_center())
	await ticks(2)
	var swipe_at := hide_btn.get_global_rect().get_center()
	await _finger_swipe(swipe_at, Vector2(0.0, -52.0))
	check(hidden_sigs.is_empty() and mcard._scroll.scroll_vertical > 0,
			"Swiping from Ẩn tin scrolls without activating it")
	mcard._scroll.ensure_control_visible(hide_btn)
	await ticks(2)
	await _finger_tap(Vector2(hide_btn.global_touch_hit_rect().get_center().x, hide_btn.global_touch_hit_rect().position.y + 2.0))
	check_eq(hidden_sigs, [[8, true]], "Tapping Ẩn tin after scrolling only hides room chat")
	mcard.get_parent().free()

	var clap := await mount_control("res://scenes/ui/clap_card.tscn") as ClapCard
	clap.offer("Minh Khoa", 1)
	clap.set_touch_enabled(true)
	await ticks(1)
	check(not (clap.get_node("%ClapKey") as Control).visible, "ClapCard hides V keycap on touch")
	check((clap.get_node("%Clap") as Control).size.y >= 44.0, "ClapCard button >= 44 px tall on touch")
	clap.set_touch_enabled(false)
	await ticks(1)
	check((clap.get_node("%ClapKey") as Control).visible and (clap.get_node("%Clap") as Control).size.y == 33.0,
			"ClapCard restores V keycap and 33 px button on desktop")
	clap.get_parent().free()


func _test_discord_touch_actions() -> void:
	var menu := await mount_control("res://scenes/ui/game_menu.tscn") as GameMenu
	menu.set_touch_enabled(true)
	menu.open(GameMenu.Tab.SETTINGS)
	var settings := menu.page(GameMenu.Tab.SETTINGS) as SettingsPage
	settings.show_linked(true)
	settings.show_discord({"action": DiscordLinkState.ACTION_REOPEN, "action_text": DiscordLinkState.REOPEN,
		"action_enabled": true, "cancel_visible": true,
		"hint": DiscordLinkState.LINKED_HINT})
	await ticks(2)
	var actions := record(settings.discord_action_requested)
	for path: String in ["%DiscordAction", "%DiscordCancel", "%JoinServer", "%LinkedBack"]:
		check(_has_min_hit(settings.get_node(path) as Control), "Cài đặt › Liên kết: %s is a 44 px touch target" % path)
	await _finger_tap((settings.get_node("%DiscordCancel") as Control).get_global_rect().get_center())
	check_eq(actions, [[DiscordLinkState.ACTION_CANCEL]], "The Cancel touch target emits its action")
	check(Rect2(0, 0, 640, 360).encloses(settings.get_global_rect()), "Linked accounts stay within the viewport")
	var scroll := settings.get_node("%LinkedScroll") as ScrollContainer
	var back := settings.get_node("%LinkedBack") as Button
	var back_at := back.get_global_rect()
	var community := settings.get_node("%JoinServer") as Button
	check(scroll.get_v_scroll_bar().visible, "Long Linked accounts content can scroll")
	scroll.ensure_control_visible(community)
	await ticks(2)
	check(scroll.get_global_rect().encloses(community.get_global_rect()) and back.get_global_rect() == back_at,
			"Scrolling reveals the whole community button and keeps Quay lại in place")
	var community_requests := record(settings.community_requested)
	await _finger_tap(community.get_global_rect().get_center())
	check_eq(community_requests.size(), 1, "Tham gia is tappable after scrolling")
	await _finger_tap(back_at.get_center())
	check(not (settings.get_node("%LinkedInfo") as Control).visible, "Quay lại leaves Linked accounts")
	menu.get_parent().free()

	var wardrobe := await mount_control("res://scenes/ui/wardrobe_screen.tscn") as WardrobeScreen
	wardrobe.set_touch_enabled(true)
	wardrobe.open(AvatarLook.new(), "Lan", &"major_se", false, [])
	var view := {"shown": true, "linked": true, "username": "lan.uit", "visible": false, "enabled": true}
	wardrobe.show_discord(view)
	await ticks(2)
	var on := wardrobe.find_child("DiscordOn", true, false) as TouchHitButton
	var off := wardrobe.find_child("DiscordOff", true, false) as TouchHitButton
	check(_has_min_hit(on) and _has_min_hit(off) and not _hit_rect(on).intersects(_hit_rect(off)),
			"Thẻ SV: Discord switches have separate 44 px targets")
	check(Rect2(0, 0, 640, 360).encloses((wardrobe.get_node("MenuPanel") as Control).get_global_rect()),
			"The linked student card fits in the viewport")
	var visibility := record(wardrobe.discord_visibility_pressed)
	await _finger_tap(Vector2(_hit_rect(on).end.x - 2.0, _hit_rect(on).get_center().y))
	view.visible = true
	wardrobe.show_discord(view)
	await _finger_tap(_hit_rect(off).position + Vector2(2.0, 10.0))
	check_eq(visibility.size(), 2, "Thẻ SV: tapping adjacent edges turns visibility on and off")
	wardrobe.get_parent().free()

	var card := await mount_control("res://scenes/ui/mini_card.tscn") as MiniCard
	card.set_touch_enabled(true)
	card.apply_safe_area({"left": 24.0, "top": 12.0, "right": 20.0, "bottom": 16.0})
	card.show_profile({"peer": 8, "name": "Huy", "friend": "friend", "common": ["Cùng ngành"],
			"discord": "@ten.discord.dai.nhat.1234567890"}, Vector2(620, 350))
	await ticks(2)
	check(Rect2(32, 20, 580, 316).encloses(card.get_global_rect()), "A friend's card with Discord fits inside the cutout margins")
	var copy := card.find_child("DiscordCopy", true, false) as TouchHitButton
	var meet := card.find_child("Meet", true, false) as TouchHitButton
	check(_has_min_hit(copy) and not _hit_rect(copy).intersects(_hit_rect(meet)), "Chép has a 44 px target apart from Rủ gặp")
	var copied := record(card.discord_copied)
	await _finger_tap(_hit_rect(copy).get_center())
	check_eq(copied, [["@ten.discord.dai.nhat.1234567890"]], "Chép sends the full Discord name on tap")
	card.set_touch_enabled(false)
	await ticks(2)
	check((card.find_child("Discord", true, false) as Control).get_global_rect().position.y >= card.card().get_global_rect().end.y,
			"Desktop keeps the Discord strip below the student card")
	card.get_parent().free()


func _check_touch_back_center(menu: Control) -> void:
	var panel := menu.get_node("BackPanel") as Control
	var label := panel.get_node("Row/BackLabel") as Label
	var delta := label.get_global_rect().get_center() - panel.get_global_rect().get_center()
	check(absf(delta.x) <= 0.5 and absf(delta.y) <= 0.5, "%s centers the touch back label (offset %s)" % [menu.name, delta])


## Sân bóng rổ: the cards end together and their buttons line up, also online, where Ném bóng has one more line than
## Đối kháng and the taller touch buttons need more than the desktop card.
func _test_court_menu_cards(court: CourtMenu) -> void:
	var play := court.get_node("%PlayShootout") as Control
	var left := play.get_node("../..") as Control
	var right := court.get_node("%PlayNow/../..") as Control
	court.show_elo(1200)
	court.show_board({"week": {"top": [{"name": "Mo Quynh", "score": 35}]}, "watching": 0})
	for online: bool in [true, false]:
		court.show_online(online)
		for touch: bool in [true, false]:
			court.set_touch_enabled(touch)
			await ticks(2)
			var what := "Court menu (%s, %s)" % ["touch" if touch else "desktop", "online" if online else "offline"]
			var a := left.get_global_rect()
			var b := right.get_global_rect()
			check(a.position.y == b.position.y and a.end.y == b.end.y, "%s: both cards have the same top and bottom (%s, %s)" % [what, a, b])
			check_eq(a.end.y, 320.0, "%s: the cards end above the court's line" % what)
			for row: Array in [["%PlayShootout", "%PlayNow"], ["%PlayDaily", "%PlayVersus"], ["%PlayPractice", "%PlayVersus"]]:
				var first := (court.get_node(row[0]) as Control).get_global_rect()
				var second := (court.get_node(row[1]) as Control).get_global_rect()
				check(first.position.y == second.position.y and first.end.y == second.end.y,
						"%s: %s lines up with %s (%s, %s)" % [what, row[0], row[1], first, second])
				check_eq(first.size.y, 44.0 if touch else 33.0, "%s: height of %s" % [what, row[0]])
			for path: String in ["BackPanel", "TitleFrame"]:
				var top := (court.get_node(path) as Control).get_global_rect()
				check(not top.intersects(a) and not top.intersects(b), "%s: the cards stay clear of %s" % [what, path])
			if not touch:
				check_eq([a, b], [Rect2(77, 78, 234, 242), Rect2(328, 78, 234, 242)], "%s: the cards of Figma 61:49" % what)


func _test_shootout_and_versus_menus() -> void:
	var local := LocalSettings.new(TEST_SETTINGS)
	TouchSettings.set_mode(local, TouchSettings.Mode.ON)

	var court := await mount_control("res://scenes/minigames/basketball/court_menu.tscn") as CourtMenu
	court.set_touch_enabled(true)
	await ticks(1)
	_check_touch_back_center(court)
	await _test_court_menu_cards(court)
	court.get_parent().free()

	var shootout := (load("res://scenes/minigames/basketball/shootout.tscn") as PackedScene).instantiate() as ShootoutScreen
	shootout.settings = local
	root.add_child(shootout)
	shootout.start(10, false)
	await ticks(2)
	var pause_btn := shootout.get_node("Hud/%PauseButton") as Button
	check_eq(pause_btn.size, Vector2(44, 44), "A18: Shootout pause button is 44x44 on touch")
	pause_btn.pressed.emit()
	await ticks(1)
	check(shootout.paused and not (shootout.get_node("Pause/Card/Rows/EscRow") as Control).visible, "A30: ShootoutPause hides EscRow")
	var spause := shootout.get_node("Pause") as ShootoutPause
	for pbtn_path: String in ["%Resume", "%Replay", "%Leave"]:
		check((spause.get_node(pbtn_path) as Control).size.y >= 44.0, "A30: ShootoutPause %s >= 44 px tall on touch" % pbtn_path)
	spause.set_touch_enabled(false)
	await ticks(1)
	check_eq((spause.get_node("%Resume") as Control).size.y, 33.0, "ShootoutPause restores 33 px button height on PC")
	spause.set_touch_enabled(true)
	await ticks(1)
	pause_btn.pressed.emit()
	await ticks(1)
	check(not shootout.paused, "A30: Tapping II again resumes Shootout")

	# Touch swipe aiming/throwing + multi-finger guard + emulation guard + 44x44 practice arrows.
	shootout.start(10, true)
	await ticks(2)
	var prev_spot := shootout.get_node("Hud/%PrevSpot") as Button
	var next_spot := shootout.get_node("Hud/%NextSpot") as Button
	check_eq(prev_spot.size, Vector2(44, 44), "ShootoutHud PrevSpot expands to 44x44 on touch")
	check_eq(next_spot.size, Vector2(44, 44), "ShootoutHud NextSpot expands to 44x44 on touch")
	check(not prev_spot.tooltip_text.contains("phím"), "ShootoutHud touch PrevSpot tooltip hides PC key hint")
	var arcade_hint := shootout.get_node("Hud/%ArcadeHint") as Button
	check(arcade_hint.size.y == 44.0 and arcade_hint.size.x >= 44.0, "ShootoutHud Thử Arcade 60 giây is a >= 44x44 target on touch (%s)" % arcade_hint.size)
	shootout.get_node("Hud").call(&"set_touch_enabled", false)
	await ticks(1)
	check_eq(prev_spot.size, Vector2(28, 28), "ShootoutHud PrevSpot restores 28x28 on PC")
	check_eq(next_spot.size, Vector2(28, 28), "ShootoutHud NextSpot restores 28x28 on PC")
	check_eq(arcade_hint.size.y, 28.0, "ShootoutHud Thử Arcade 60 giây restores 28 px high on PC")
	check(prev_spot.tooltip_text.contains("phím trái"), "ShootoutHud restores PC PrevSpot tooltip")
	shootout.get_node("Hud").call(&"set_touch_enabled", true)
	await ticks(1)
	var aim_start := Vector2(320, 290)
	var aim_end := aim_start + shootout.camera.swipe_for_rim(shootout.ball.position)
	var down0 := InputEventScreenTouch.new()
	down0.index = 0
	down0.pressed = true
	down0.position = aim_start
	root.push_input(down0, true)
	await ticks(1)
	check(shootout.aiming, "Touch down starts Shootout aiming")
	# Second finger + emulated mouse must not disturb active finger 0 aim.
	var down1 := InputEventScreenTouch.new()
	down1.index = 1
	down1.pressed = true
	down1.position = Vector2(100, 100)
	root.push_input(down1, true)
	var emu_shot := InputEventMouseButton.new()
	emu_shot.button_index = MOUSE_BUTTON_LEFT
	emu_shot.pressed = false
	emu_shot.device = InputEvent.DEVICE_ID_EMULATION
	emu_shot.position = aim_start
	root.push_input(emu_shot, true)
	var drag0 := InputEventScreenDrag.new()
	drag0.index = 0
	drag0.position = aim_end
	root.push_input(drag0, true)
	await ticks(1)
	check(shootout.aiming and shootout.swipe.length() > 10.0, "Touch drag updates Shootout swipe for active finger 0")
	var up0 := InputEventScreenTouch.new()
	up0.index = 0
	up0.pressed = false
	up0.position = aim_end
	root.push_input(up0, true)
	await ticks(1)
	check_eq(shootout.rules.attempts, 1, "Touch release throws shot in Shootout")

	# Focus loss mid-aim pauses and releases _aim_finger so subsequent touch aiming never gets stuck.
	shootout.start(10, false)
	await ticks(2)
	root.push_input(down0, true)
	await ticks(1)
	check(shootout.aiming, "Touch starts Shootout aim before focus loss")
	shootout.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await ticks(1)
	check(shootout.paused and not shootout.aiming and shootout._aim_finger == -1,
			"Shootout focus loss pauses and clears touch aim state")
	shootout.resume()
	await ticks(1)
	var down_after := InputEventScreenTouch.new()
	down_after.index = 2
	down_after.pressed = true
	down_after.position = aim_start
	root.push_input(down_after, true)
	await ticks(1)
	check(shootout.aiming, "Touch aiming works cleanly after focus-loss resume")

	# A touch the system takes away (a phone call, an edge gesture) throws nothing; another finger's keeps the aim.
	shootout.start(10, false)
	await ticks(2)
	var up1 := InputEventScreenTouch.new()
	up1.index = 1
	up1.canceled = true
	up1.position = Vector2(100, 100)
	root.push_input(down0, true)
	root.push_input(down1, true)
	root.push_input(drag0, true)
	root.push_input(up1, true)
	await ticks(1)
	check(shootout.aiming and shootout.can_throw(), "Cancelling another finger keeps the aim")
	up0.canceled = true
	root.push_input(up0, true)
	await ticks(1)
	check(not shootout.aiming and shootout.rules.attempts == 0 and not shootout.rules.clock_started,
			"Cancelling the aiming finger throws nothing and starts no clock")
	up0.canceled = false
	root.push_input(down0, true)
	root.push_input(drag0, true)
	await ticks(1)
	# What the Web build does: TouchInput hears touchcancel, then Godot reports a plain release.
	TouchInput.cancel_touch(1)
	await ticks(1)
	check(shootout.aiming, "The browser cancelling another touch keeps the aim")
	TouchInput.cancel_touch(0)
	await ticks(1)
	check(not shootout.aiming, "The browser cancelling the aiming touch drops the aim")
	root.push_input(up0, true)
	await ticks(1)
	check(not shootout.aiming and shootout.rules.attempts == 0, "The browser cancelling the aiming touch throws nothing")
	root.push_input(down0, true)
	root.push_input(drag0, true)
	root.push_input(up0, true)
	await ticks(1)
	check_eq(shootout.rules.attempts, 1, "and the next swipe throws")

	# A phone has no right click or Esc: a finger brought back to where it pressed and let go cancels the aim.
	shootout.start(10, false)
	await ticks(2)
	var back0 := InputEventScreenDrag.new()
	back0.index = 0
	back0.position = aim_start + Vector2(0, -(ShootoutScreen.TOUCH_CANCEL_PIXELS - 2.0))
	up0.position = back0.position
	root.push_input(down0, true)
	root.push_input(drag0, true)
	await ticks(1)
	check(shootout.can_throw(), "The swipe is long enough to throw")
	root.push_input(back0, true)
	root.push_input(up0, true)
	await ticks(1)
	check(not shootout.aiming and shootout.rules.attempts == 0 and not shootout.rules.clock_started,
			"A finger let go back where it pressed throws nothing and starts no clock")
	check(not (shootout.get_node("%BallView") as BallView).aiming, "and the aim's drawing is gone")
	back0.position = aim_start + Vector2(0, -(ShootoutScreen.TOUCH_CANCEL_PIXELS + 2.0))
	up0.position = back0.position
	root.push_input(down0, true)
	root.push_input(back0, true)
	root.push_input(up0, true)
	await ticks(1)
	check_eq(shootout.rules.attempts, 1, "A finger let go just outside that circle still throws")
	up0.position = aim_end

	shootout.queue_free()
	await ticks(1)

	var sresult := await mount_control("res://scenes/minigames/basketball/shootout_result.tscn") as ShootoutResult
	sresult.set_touch_enabled(true)
	sresult.show_weak_spot("Góc phải 3 điểm", 1, 4)
	await ticks(1)
	for btn_path: String in ["%Replay", "%Leave", "%PracticeSpot"]:
		check((sresult.get_node(btn_path) as Button).size.y >= 44.0, "ShootoutResult %s >= 44 px tall on touch" % btn_path)
	var spot_row := sresult.get_node("%SpotRow") as Control
	var s_card := sresult.get_node("Card") as Control
	check(spot_row.get_global_rect().position.y >= s_card.get_global_rect().end.y and spot_row.get_global_rect().end.y <= 360.0,
			"ShootoutResult 44px SpotRow stays below Card and inside 360 px (%s)" % spot_row.get_global_rect())
	var prac_hits := record(sresult.practice_requested)
	var prac_btn := sresult.get_node("%PracticeSpot") as Button
	await _finger_tap(prac_btn.get_global_rect().end - Vector2(4.0, 3.0))
	check_eq(prac_hits.size(), 1, "Tapping bottom edge of Tập góc này emits practice_requested")
	sresult.set_touch_enabled(false)
	await ticks(1)
	check_eq(prac_btn.size.y, 33.0, "ShootoutResult restores 33 px Tập góc này when touch is OFF")
	var sleaves := record(sresult.leave_requested)
	await tap_action(&"pause")
	check_eq(sleaves.size(), 1, "ShootoutResult handles Back (&\"pause\") by emitting leave_requested")
	sresult.get_parent().free()

	# End-to-end BasketballWiring flow: Shootout weak spot -> Tập góc này -> ShootoutScreen practice at weak spot.
	var bmodes := ModeController.new()
	var bhost := Control.new()
	bhost.size = Vector2(640, 360)
	root.add_child(bhost)
	var bwiring := BasketballWiring.new(bmodes, bhost)
	bwiring.settings = local
	bwiring.open(&"court_main")
	bwiring._start_shootout(false)
	var active_shoot := bwiring.screen as ShootoutScreen
	var weak_spot_name := active_shoot.params.spot_name(2)
	active_shoot.rules.spot_tries[2] = 4
	active_shoot.rules.spot_makes[2] = 0
	active_shoot.rules.attempts = 4
	bwiring._show_result(active_shoot.rules.summary())
	await ticks(2)
	var wired_result := bwiring.screen as ShootoutResult
	var wprac_btn := wired_result.get_node("%PracticeSpot") as Button
	check(wprac_btn.size.y >= 44.0 and wired_result.get_node("%SpotLabel").text.contains(weak_spot_name),
			"BasketballWiring enables 44px touch buttons on ShootoutResult with weak spot")
	await _finger_tap(wprac_btn.get_global_rect().end - Vector2(4.0, 3.0))
	await ticks(2)
	var prac_screen := bwiring.screen as ShootoutScreen
	check(prac_screen != null and prac_screen.practice and prac_screen.rules.spot_index == 2,
			"Tapping Tập góc này opens ShootoutScreen in practice at the weak spot")
	bwiring.close()
	bhost.queue_free()
	await ticks(1)

	var mode_menu := await mount_control("res://scenes/minigames/basketball/versus_mode_menu.tscn") as VersusModeMenu
	mode_menu.set_touch_enabled(true)
	await ticks(1)
	check(not (mode_menu.get_node("BackPanel/Row/EscKey") as Control).visible, "A32: ModeMenu hides EscKey on touch")
	check((mode_menu.get_node("BackPanel") as Control).size.y >= 44.0, "A32: BackPanel >= 44 px tall")
	check_eq((mode_menu.get_node("BackPanel/Row/BackLabel") as Label).text, "‹ Quay lại", "A32: BackPanel shows ‹ Quay lại")
	_check_touch_back_center(mode_menu)
	var chosen := record(mode_menu.mode_chosen)
	await tap_gui((mode_menu.get_node("%Npc1v1") as Control).get_global_rect().position + Vector2(12, 12))
	check_eq(chosen, [[&"npc_1v1"]], "A32: Tapping Chơi ngay starts the match")
	mode_menu.get_parent().free()

	var how_to := await mount_control("res://scenes/minigames/basketball/versus_how_to.tscn") as VersusHowTo
	how_to.set_touch_enabled(true)
	await ticks(2)
	_check_touch_back_center(how_to)
	check(not (how_to.get_node("Panel/Rows/Columns") as Control).visible, "A20: VersusHowTo shows no keys on touch")
	check((how_to.get_node("%AndroidColumns") as Control).visible, "A20: AndroidColumns shows mini diagram")
	check(how_to.get_node("%AndroidColumns").get_node_or_null("DiagramWrap/MiniLayout") != null, "A20: MiniLayout diagram exists")
	how_to.android_enabled = false
	how_to.set_touch_enabled(true)
	await ticks(2)
	check((how_to.get_node("%TouchSoon") as Control).visible, "VersusHowTo shows TouchSoon when android_enabled = false")
	how_to.get_parent().free()

	for path: String in ["res://scenes/minigames/basketball/versus_tutorial_menu.tscn",
			"res://scenes/minigames/head_football/football_tutorial_menu.tscn"]:
		var course := await mount_control(path) as VersusTutorialMenu
		var note := course.get_node("NotePanel/Note") as Label
		course.set_touch_enabled(true)
		await ticks(1)
		_check_touch_back_center(course)
		check(note.text.contains("Chạm II") and not note.text.contains("Esc"), "Học chơi names the pause button on touch")
		course.set_touch_enabled(false)
		check(note.text.contains("Esc"), "Học chơi restores the keyboard hint")
		course.get_parent().free()

	var vtouch := await mount_control("res://scenes/minigames/basketball/versus_touch_hud.tscn") as VersusTouchHud
	check_eq((vtouch.get_node("%PauseBtn") as Control).size, Vector2(44, 44), "A19: VersusTouchHud PauseBtn is 44x44")
	vtouch.get_parent().free()
	var ftouch := await mount_control("res://scenes/minigames/head_football/football_touch_hud.tscn") as FootballTouchHud
	check_eq((ftouch.get_node("%PauseBtn") as Control).size, Vector2(44, 44), "A21: FootballTouchHud PauseBtn is 44x44")
	ftouch.get_parent().free()


func _test_piano_touch_conversion() -> void:
	var pmenu := await mount_control("res://scenes/minigames/piano/piano_menu.tscn") as PianoMenu
	var charts: Array[PianoChart] = [PianoChart.load_song(PianoChart.SONG_IDS[0]), PianoChart.load_song(PianoChart.SONG_IDS[1])]
	pmenu.setup(charts, false)
	pmenu.set_touch_enabled(true)
	await ticks(1)
	check(not (pmenu.get_node("Card/Rows/Hints") as Control).visible, "A23: PianoMenu hides Enter/Esc hints on touch")
	var play_hint := pmenu.get_node("%TouchHint") as Label
	check(play_hint.is_visible_in_tree() and play_hint.text.contains("vạch đỏ"), "Piano explains when to tap a note")
	var tclose := pmenu.get_node("%TouchClose") as Button
	check(tclose.visible and tclose.size.x >= 44.0 and tclose.size.y >= 44.0, "A23: PianoMenu shows >= 44x44 TouchClose")
	for path: String in ["%Search", "%Easy", "%Normal", "%Hard", "%Jam", "%Play", "%Duet"]:
		check(_has_min_hit(pmenu.get_node(path) as Control), "A23: Piano %s has a 44x44 touch target" % path)
	check(not (pmenu.get_node("%Back") as Control).visible and not (pmenu.get_node("%EscKey") as Control).visible, "A23: Đóng takes the place of Esc and Rời đàn")
	var top: Array = range(1, 6).map(func(rank: int) -> Dictionary: return {"rank": rank, "name": "Nguyễn Văn An", "score": 9000 - rank})
	pmenu.online = true
	pmenu.show_board(PianoChart.board_key(pmenu.song_id(), pmenu.difficulty()), {"week": {"top": top, "own": {"rank": 9, "score": 10}}, "all": {},
			"rival": {"name": "Bảo Ngọc", "score": 20}, "best": 10})
	await ticks(2)
	check_eq(pmenu.board().row_count(), 5, "A23: The song list's leaderboard has five lines, the player's own too")
	var detail := pmenu.get_node("Detail") as Control
	check(detail.get_global_rect().end.y <= 354.0, "A23: A full leaderboard stays on the screen (%s)" % detail.get_global_rect())
	var played := record(pmenu.play_requested)
	var row0 := (pmenu.get_node("%Songs") as Node).get_child(0) as Button
	var row1 := (pmenu.get_node("%Songs") as Node).get_child(1) as Button
	for down: bool in [true, false]:  # a finger: Godot sends the touch and an emulated click
		var touch := InputEventScreenTouch.new()
		touch.position = root.get_final_transform() * row1.get_global_rect().get_center()
		touch.pressed = down
		Input.parse_input_event(touch)
		Input.flush_buffered_events()
		await ticks(1)
	check(played.is_empty() and pmenu.song_id() == PianoChart.SONG_IDS[1], "A23: One tap picks a song and does not start it")
	await tap_gui(row0.get_global_rect().get_center())
	await tap_gui(row0.get_global_rect().get_center())
	check_eq(played.size(), 1, "A23: Double-tapping a song row starts play")
	check_eq(row0.size.y, PianoMenu.TOUCH_ROW_HEIGHT, "A23: Song rows are 44 px tall")
	var find := pmenu.get_node("%Search") as LineEdit
	await tap_gui(find.get_global_rect().get_center())
	var bar := pmenu.get_node("TouchComposeBar") as TouchComposeBar
	check(bar.is_open_for(find), "A23: Tapping the search opens the compose bar above the keyboard")
	bar._field.text = "canon"
	bar._field.text_changed.emit("canon")
	check_eq(pmenu.shown_songs(), [PianoChart.SONG_IDS[1]] as Array[StringName], "A23: and finds songs while typing")
	bar._field.text_submitted.emit("canon")
	check(not bar.visible and pmenu.shown_songs().size() == 1, "A23: Tìm closes it and keeps what it found")
	# Touch (which Godot also pairs with an emulated mouse click over the now-visible backdrop) keeps the compose bar open.
	for down: bool in [true, false]:
		var search_touch := InputEventScreenTouch.new()
		search_touch.index = 0
		search_touch.pressed = down
		search_touch.position = root.get_final_transform() * find.get_global_rect().get_center()
		Input.parse_input_event(search_touch)
		Input.flush_buffered_events()
		await ticks(1)
	var emu_backdrop := InputEventMouseButton.new()
	emu_backdrop.button_index = MOUSE_BUTTON_LEFT
	emu_backdrop.pressed = true
	emu_backdrop.device = InputEvent.DEVICE_ID_EMULATION
	emu_backdrop.position = find.get_global_rect().get_center()
	emu_backdrop.global_position = emu_backdrop.position
	root.push_input(emu_backdrop, true)
	await ticks(1)
	check(bar.is_open_for(find), "A23: TouchComposeBar stays open past DEVICE_ID_EMULATION backdrop click")
	bar.dismiss(true)
	pmenu.get_parent().free()

	var local := LocalSettings.new(TEST_SETTINGS)
	TouchSettings.set_mode(local, TouchSettings.Mode.ON)
	var pscreen := (load("res://scenes/minigames/piano/piano_screen.tscn") as PackedScene).instantiate() as PianoScreen
	pscreen.settings = local
	root.add_child(pscreen)
	pscreen.start(PianoRun.full(charts[0], &"normal"), 0)
	await ticks(1)
	check(not pscreen._lanes.show_letters, "A24: PianoScreen hides PC KeyCap letters on touch")
	var ptouch := pscreen.get_node("%TouchHud") as PianoTouchHud
	check_eq((ptouch.get_node("%PauseBtn") as Control).size, Vector2(44, 44), "A24: Piano PauseBtn is 44x44 II button")
	pscreen.queue_free()
	await ticks(1)

	var pcal := await mount_control("res://scenes/minigames/piano/piano_calibration.tscn") as PianoCalibration
	pcal.set_touch_enabled(true)
	pcal.open(0)
	await ticks(1)
	check_eq((pcal.get_node("Card/Rows/Hint") as Label).text, PianoCalibration.HINT_TOUCH, "A25: Calibration uses touch hint")
	check((pcal.get_node("%BigKey") as Control).size.x >= 140.0, "A25: BigKey expands into wide CHẠM button")
	pcal.get_parent().free()

	var jam := await mount_control("res://scenes/minigames/piano/piano_jam.tscn") as PianoJam
	jam.set_touch_enabled(true)
	await ticks(2)
	var jam_note := jam.get_node("%Note") as Label
	check(jam_note.text.contains("Chạm") and not (jam.get_node("%Hints") as Control).visible,
			"Đàn tự do explains the touch pads")
	for path: String in ["%Record", "%Listen", "%Send", "%Mail", "%Back"]:
		var button := jam.get_node(path) as Button
		check(button.size.y >= 50.0 and jam.get_global_rect().encloses(button.get_global_rect()),
				"Đàn tự do %s is 50 px high and visible" % path)
	jam.set_touch_enabled(false)
	await ticks(2)
	check_eq(jam_note.text, PianoJam.FREE_NOTE, "Đàn tự do restores the PC copy")
	jam.get_parent().free()


func _test_classroom_touch_conversion() -> void:
	var scr := ClassroomScreen.new()
	root.add_child(scr)
	await ticks()
	var data := {"phase":"question", "number":1, "run":1, "ms":10000, "who":"Lan", "line":"Câu 1",
			"mine":true,"screen":{},"hidden":[],"used":[],"text":"1 + 1 = ?", "choices":["1","2","3","4"]}
	scr.apply_safe_area({"left":30,"right":30,"top":8,"bottom":8})
	scr.show_state(data)
	await ticks()
	for button: Button in scr._buttons.values():
		check(_has_min_hit(button), "Touch target " + button.text)
		check(Rect2(30,8,580,344).encloses(button.get_global_rect()), "Inside safe area")
	await _finger_tap(scr._tiles[1].get_global_rect().get_center())
	check_eq(scr.picked, 1, "Select by touch")
	scr.queue_free()
	await ticks()
