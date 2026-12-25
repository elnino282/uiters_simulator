extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/dialogue_box_test.gd
## DialogueBox over a real DialogueRunner and the real input pipeline (docs/art/UI_STYLE.md, "Hộp thoại"):
## typing, the two-beat E, burst and echo presses, pages, the ▼ marker, the portrait slot, the gate
## conversations and the gallery preview scene.

const BOX_SCENE := "res://scenes/ui/dialogue_box.tscn"
const PREVIEW_SCENE := "res://scenes/tests/gallery/dialogue_preview.tscn"
const DIALOGUE_DIR := "res://data/dialogue"
const BODY := "#c46c56"
const SHADOW := "#914b4b"
const TWO_LINES := "Chào bạn! Mình là An, tình nguyện viên đón tân sinh viên hôm nay. Bạn đi qua Cổng A nhé."
## 10 characters: six of them fill one 608 px line, so N * 6 of them wrap to exactly N lines.
const WORD := "Thư viện, "
const BOX_SHORT := Rect2(8, 302, 624, 50)
const BOX_TALL := Rect2(8, 284, 624, 68)
## Full-width text area: the box minus the panel and frame margins.
const TEXT_WIDTH := 608.0

var ui: Control
var box: DialogueBox
var text: Label
var cursor: Control
var portrait: TextureRect
var runner: DialogueRunner


func run_tests() -> void:
	await _test_structure()
	await _test_typing()
	await _test_two_beats()
	await _test_input_lock()
	await _test_burst()
	await _test_echo()
	await _test_tap()
	await _test_pages()
	await _test_page_counts()
	await _test_cursor()
	await _test_portrait()
	await _test_gate()
	await _test_choices()
	await _test_choice_burst()
	await _test_npc_lines()
	await _test_preview()


func _open_box(state: GameState = null) -> void:
	ui = Control.new()
	ui.size = Vector2(640, 360)
	root.add_child(ui)
	box = (load(BOX_SCENE) as PackedScene).instantiate() as DialogueBox
	ui.add_child(box)
	text = box.get_node("%Text") as Label
	cursor = box.get_node("%Cursor") as Control
	portrait = box.get_node("%Portrait") as TextureRect
	runner = DialogueRunner.new(state)
	box.bind(runner)


func _close_box() -> void:
	ui.free()
	await ticks(1)


func _data(lines: Array[String]) -> DialogueData:
	var data := DialogueData.new()
	for line_text in lines:
		var line := DialogueLine.new()
		line.speaker = "An"
		line.text = line_text
		data.lines.append(line)
	return data


## Words that fill exactly `lines` wrapped lines of the full-width text (measured with the theme font, G2f).
func _words(lines: int) -> String:
	return WORD.repeat(lines * _words_per_line()).strip_edges()


func _words_per_line() -> int:
	var font := text.get_theme_font(&"font")
	var font_size := text.get_theme_font_size(&"font_size")
	var count := 1
	while font.get_string_size(WORD.repeat(count + 1).strip_edges(), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= TEXT_WIDTH:
		count += 1
	return count


func _unlocked() -> void:
	while box.is_input_locked():
		await ticks(1)


func _typed() -> void:
	while box.is_typing():
		await ticks(1)


## An accepted press: waits out the input lock first.
func _press() -> void:
	await _unlocked()
	await tap_action(&"interact")


func _test_structure() -> void:
	_open_box()
	check(box is PanelContainer, "DialogueBox stays a PanelContainer")
	check(box.get_node_or_null("%Hint") == null, "The temporary hint is gone")
	check(not box.visible and not cursor.visible and not portrait.visible, "Everything starts hidden")
	check_eq(text.visible_characters_behavior, TextServer.VC_CHARS_AFTER_SHAPING, "Typing never changes the wrap")
	runner.start(_data(["Chào bạn!"]), &"npc_x")
	await ticks(3)
	var speaker := box.get_node("%Speaker") as Label
	check_eq(speaker.text, "An", "Speaker shows the name")
	check_eq(speaker.theme_type_variation, &"UiSpeakerLabel", "Speaker uses the theme tag")
	check_eq(box.get_rect(), BOX_SHORT, "One line keeps the short box")
	check_eq(speaker.global_position, Vector2(24, BOX_SHORT.position.y - 15), "Speaker tag sits 16 px in and 15 px above the box")
	check_eq(speaker.size.y, 19.0, "Speaker tag is 19 px tall")
	check_eq(text.get_global_rect(), Rect2(16, 310, 608, 34), "One line starts at the top of the text area")
	await _close_box()


func _test_typing() -> void:
	_open_box()
	box.chars_per_second = 30.0
	var line := _words(3)
	runner.start(_data([line]), &"npc_x")
	await ticks(2)
	check(box.visible and box.is_typing(), "A new line starts typing")
	check_eq(text.text, line, "%Text keeps the whole line")
	var lines := text.get_line_count()
	var rect := box.get_rect()
	var start := text.visible_characters
	check(start >= 0 and start < 4, "Typing starts near the first character")
	for i in 30:
		await ticks(1)
		check_eq(text.get_line_count(), lines, "Wrap stays put while typing")
		check_eq(box.get_rect(), rect, "Box stays put while typing")
		check(not cursor.visible, "Marker is hidden while typing")
	check(absi(text.visible_characters - start - 15) <= 1, "30 characters per second over half a second (got %d)" % (text.visible_characters - start))
	await _typed()
	check_eq(text.visible_characters, -1, "Everything shows at the end")
	check(cursor.visible, "Marker shows when typing ends")
	check_eq(text.text, line, "%Text still holds the whole line")
	await _close_box()

	_open_box()
	box.chars_per_second = 0.0
	runner.start(_data([line]), &"npc_x")
	check(not box.is_typing() and text.visible_characters == -1 and cursor.visible, "Speed 0 shows the page at once")
	await _close_box()


func _test_two_beats() -> void:
	_open_box()
	var lines := record(runner.line_started)
	var finished := record(runner.finished)
	runner.start(_data([TWO_LINES, "Hẹn gặp lại!"]), &"npc_x")
	await _press()
	check(not box.is_typing() and text.visible_characters == -1, "First E shows the whole line")
	check_eq(lines.size(), 1, "First E does not move on")
	await _press()
	check_eq(lines.size(), 2, "Second E moves to the next line")
	check(box.is_typing() and text.text == "Hẹn gặp lại!", "The next line types")
	await _unlocked()
	await tap_action(&"ui_accept")
	check(not box.is_typing(), "ui_accept also finishes the typing")
	check(finished.is_empty(), "Last line waits for a press")
	await _press()
	check_eq(finished.size(), 1, "Second E on the last line closes the dialogue")
	check(not box.visible and not cursor.visible, "Box hides on finish")
	await _close_box()


func _test_input_lock() -> void:
	_open_box()
	var lines := record(runner.line_started)
	runner.start(_data(["Chào bạn!", "Hẹn gặp lại!"]), &"npc_x")
	check(box.is_input_locked(), "A new line locks input")
	await tap_action(&"interact")
	check(box.is_typing(), "A press during the lock does not finish the typing")
	await _typed()
	check(box.is_input_locked(), "Typing that ends by itself locks input")
	await tap_action(&"interact")
	check_eq(lines.size(), 1, "A press right after the text ends does not skip the line")
	await _press()
	check_eq(lines.size(), 2, "A press after the lock moves on")
	await _close_box()


## Mashing E: every line and page still shows in full, in order, before the box moves on.
func _test_burst() -> void:
	_open_box()
	var lines := record(runner.line_started)
	var conversation: Array[String] = [TWO_LINES, _words(4), "Hẹn gặp lại!"]
	runner.start(_data(conversation), &"npc_x")
	await _unlocked()
	for i in 3:
		var press := InputEventAction.new()
		press.action = &"interact"
		press.pressed = true
		Input.parse_input_event(press)
		var release := InputEventAction.new()
		release.action = &"interact"
		Input.parse_input_event(release)
	await ticks(2)
	check(not box.is_typing() and lines.size() == 1, "Three presses in one frame only finish the typing")

	var read := {}
	var taps := 0
	while runner.is_active() and taps < 600:
		await tap_action(&"interact")
		taps += 1
		if runner.is_active() and not box.is_typing():
			var now := "%s/%d" % [runner.current_line().text, text.lines_skipped]
			read[now] = true
	check(not runner.is_active(), "Spam reaches the end")
	check_eq(lines.size(), 3, "Spam keeps one line_started per line")
	for i in lines.size():
		check_eq((lines[i][0] as DialogueLine).text, conversation[i], "Spam keeps the authored order")
	check(read.has("%s/0" % TWO_LINES), "Spam shows line 1 in full")
	check(read.has("%s/0" % conversation[1]), "Spam shows page 1 of the long line in full")
	check(read.has("%s/3" % conversation[1]), "Spam shows page 2 of the long line in full")
	check(read.has("Hẹn gặp lại!/0"), "Spam shows the last line in full")
	await _close_box()


func _key(pressed: bool, echo: bool) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_E
	key.pressed = pressed
	key.echo = echo
	Input.parse_input_event(key)
	await ticks(1)


func _test_echo() -> void:
	_open_box()
	var lines := record(runner.line_started)
	runner.start(_data(["Chào bạn!", "Hẹn gặp lại!"]), &"npc_x")
	await _unlocked()
	await _key(true, true)
	check(box.is_typing(), "Echo does not finish the typing")
	await _typed()
	await _unlocked()
	for i in 3:
		await _key(true, true)
	check_eq(lines.size(), 1, "Echo does not move on")
	await _key(true, false)
	await _key(false, false)
	check_eq(lines.size(), 2, "The same key without echo moves on")
	await _close_box()


## A finger tap outside every control: the touch, then the mouse click the engine makes from it (both reach the box).
func _tap(at: Vector2) -> void:
	for pressed: bool in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.position = at
		touch.pressed = pressed
		Input.parse_input_event(touch)
		await ticks(1)


## One tap is one press, whatever the input lock: the click the engine emulates from the touch does not count again.
func _test_tap() -> void:
	check(Input.emulate_mouse_from_touch, "The engine makes a mouse click from every touch")
	for lock: float in [0.15, 0.0]:
		_open_box()
		ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.input_lock_seconds = lock
		var lines := record(runner.line_started)
		var finished := record(runner.finished)
		runner.start(_data([TWO_LINES, "Hẹn gặp lại!"]), &"npc_x")
		await _unlocked()
		await _tap(Vector2(320, 100))
		check(not box.is_typing() and lines.size() == 1, "A tap shows the whole line and does not move on (lock %.2f)" % lock)
		await _unlocked()
		await _tap(Vector2(320, 100))
		check(lines.size() == 2 and box.is_typing(), "The next tap moves one line on, which types (lock %.2f)" % lock)
		await _typed()
		await _unlocked()
		check(finished.is_empty(), "and the last line waits for its own tap (lock %.2f)" % lock)
		# A real mouse click on the desktop still counts.
		for pressed: bool in [true, false]:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = pressed
			click.position = Vector2(320, 100)
			click.global_position = click.position
			Input.parse_input_event(click)
			await ticks(1)
		check_eq(finished.size(), 1, "A mouse click advances too (lock %.2f)" % lock)
		await _close_box()


func _test_pages() -> void:
	_open_box()
	var lines := record(runner.line_started)
	var finished := record(runner.finished)
	var line := _words(4)
	runner.start(_data([line]), &"npc_x")
	await ticks(3)
	check_eq(text.get_line_count(), 4, "The sample wraps to four lines")
	check_eq(text.get_visible_line_count(), 3, "At most three lines show")
	check_eq(text.lines_skipped, 0, "First page starts at the top")
	check_eq(box.get_rect(), BOX_TALL, "Three lines grow the box upward by 18 px")
	var speaker := box.get_node("%Speaker") as Label
	check_eq(speaker.global_position.y, BOX_TALL.position.y - 15, "Speaker tag rises with the box")
	await _press()
	check(text.visible_characters == -1 and cursor.visible, "Marker shows at the end of a page")
	await _press()
	await ticks(3)
	check_eq(lines.size(), 1, "Turning the page does not touch the runner")
	check(finished.is_empty() and runner.is_active(), "Conversation goes on across pages")
	check_eq(text.lines_skipped, 3, "Second page skips the first three lines")
	check(box.is_typing() and not cursor.visible, "The next page types with the marker hidden")
	check(text.visible_characters >= 3 * _words_per_line() * WORD.length(), "The next page starts after the first page's characters")
	check_eq(text.text, line, "%Text keeps the whole line across pages")
	check_eq(box.get_rect(), BOX_SHORT, "One line on the page: the box shrinks back")
	await _press()
	check(cursor.visible, "Marker shows at the end of the last page")
	await _press()
	check_eq(finished.size(), 1, "E on the last page advances the runner")
	await _close_box()


func _pages_of(line: String) -> int:
	runner.start(_data([line]), &"npc_x")
	await ticks(2)
	var pages := 0
	while runner.is_active():
		pages += 1
		await tap_action(&"interact")
	return pages


## Pages break exactly where %Text wraps, at the three-line boundaries too.
func _test_page_counts() -> void:
	_open_box()
	box.chars_per_second = 0.0
	box.input_lock_seconds = 0.0
	var cases := {3: 1, 4: 2, 6: 2, 7: 3}
	for count: int in cases:
		var line := _words(count)
		check_eq(await _pages_of(line), cases[count], "%d wrapped lines" % count)
		check_eq(text.get_line_count(), count, "%%Text wraps to %d lines" % count)
	check_eq(await _pages_of("Dòng một\nDòng hai\nDòng ba\nDòng bốn"), 2, "Line breaks in the text count as lines")
	await _close_box()


func _pixels(parts: Array[String]) -> Array[Vector2i]:
	var pixels: Array[Vector2i] = []
	for part in parts:
		var rect := Rect2i((cursor.get_node(part) as ColorRect).get_rect())
		for x in range(rect.position.x, rect.end.x):
			for y in range(rect.position.y, rect.end.y):
				pixels.append(Vector2i(x, y))
	return pixels


func _test_cursor() -> void:
	_open_box()
	box.chars_per_second = 0.0
	box.cursor_blink_seconds = 0.1
	check(not (load("res://assets/ui/ui_theme.tres") as Theme).default_font.has_char("▼".unicode_at(0)), "The font has no ▼, so the marker is drawn")
	var body: Array[String] = ["Top", "Middle", "Tip"]
	var shadow: Array[String] = ["ShadowTop", "ShadowMiddle", "ShadowTip"]
	var expected: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1), Vector2i(2, 2)]
	check_eq(_pixels(body), expected, "Marker is a 5x3 pixel triangle")
	var shifted: Array[Vector2i] = []
	for pixel in expected:
		shifted.append(pixel + Vector2i(0, 1))
	check_eq(_pixels(shadow), shifted, "Marker shadow sits 1 px below")
	for part in body:
		check_eq((cursor.get_node(part) as ColorRect).color.to_html(false), Color(BODY).to_html(false), part + " color")
	for part in shadow:
		check_eq((cursor.get_node(part) as ColorRect).color.to_html(false), Color(SHADOW).to_html(false), part + " color")

	runner.start(_data(["Chào bạn!"]), &"npc_x")
	await ticks(3)
	check_eq(cursor.size, Vector2(5, 4), "Marker with its shadow is 5x4 px")
	check_eq(cursor.get_global_rect().end, text.get_global_rect().end, "Marker sits in the bottom right corner of the text area")
	check_eq(text.size.x, 608.0, "Text area is 608 px wide")
	var flips := 0
	var was_visible := cursor.visible
	for i in 40:
		await ticks(1)
		if cursor.visible != was_visible:
			flips += 1
			was_visible = cursor.visible
		check_eq(cursor.modulate.a, 1.0, "Blinking does not use alpha")
	check(flips >= 4 and flips <= 8, "Marker blinks every 0.1 s (%d flips in 40 frames)" % flips)
	await _close_box()


func _test_portrait() -> void:
	_open_box()
	var line := _words(2)
	runner.start(_data([line]), &"npc_x")
	await ticks(3)
	check(not portrait.visible, "Portrait stays hidden without a texture")
	check_eq(text.get_global_rect(), Rect2(16, 310, 608, 34), "A hidden portrait takes no room from the text")
	check_eq(text.get_line_count(), 2, "Sample fits two lines without a portrait")
	runner.advance()
	await ticks(1)

	var image := Image.create(48, 48, false, Image.FORMAT_RGBA8)
	var texture := ImageTexture.create_from_image(image)
	box.set_portrait(texture)
	runner.start(_data([line]), &"npc_x")
	await ticks(3)
	check(portrait.visible and portrait.texture == texture, "Portrait shows its texture")
	check_eq(portrait.get_global_rect(), Rect2(16, 292, 48, 48), "Portrait sits at the left of the text area")
	check_eq(text.get_global_rect().position.x, 68.0, "Text starts 4 px after the portrait")
	check_eq(text.get_global_rect().end.x, 624.0, "Text keeps its right edge")
	check_eq(text.get_line_count(), 3, "The narrower text wraps again")
	check_eq(box.get_rect(), BOX_TALL, "Box height follows the narrower text")
	await _press()
	await _press()
	check(not runner.is_active(), "Three lines beside the portrait stay one page")

	box.set_portrait(null)
	runner.start(_data([line]), &"npc_x")
	await ticks(3)
	check(not portrait.visible, "Null hides the portrait")
	check_eq(text.get_global_rect(), Rect2(16, 310, 608, 34), "The text takes the room back")
	await _press()
	check(not box.is_typing(), "Typing finished before the portrait changes")
	box.set_portrait(texture)
	await ticks(3)
	check(box.is_typing(), "A portrait set during a line wraps it again and restarts it")
	check_eq(text.get_line_count(), 3, "The running line wraps to the new width")
	await _close_box()


## The lines NPCs pick from (PX-32), with the longest words they may hold, and their replies fit one page.
func _test_npc_lines() -> void:
	_open_box()
	box.chars_per_second = 0.0
	var facts := DialogueFacts.new()
	facts.words = {"day": "hôm nay", "game": "bóng bàn", "opponent": "Quốc Bảo", "year": "4"}
	for file: String in DirAccess.get_files_at("res://data/npcs"):
		var npc := load("res://data/npcs/" + file) as NPCDefinition
		if npc == null or npc.dialogue == null or not npc.dialogue.one_at_a_time:
			continue
		box.set_portrait(npc.portrait_for())
		for line in npc.dialogue.lines:
			var texts: Array[String] = [facts.fill(line.text)]
			for choice in line.choices:
				texts.append_array(Array(choice.reply))
			for said in texts:
				runner.start(_data([said]), &"npc_x")
				await ticks(2)
				check(text.get_line_count() <= DialogueBox.MAX_LINES, "%s fits one page: %s" % [npc.display_name, said])
				runner.advance()
	await _close_box()


func _play_gate(id: String, count: int) -> void:
	var data := load(DIALOGUE_DIR.path_join(id + ".tres")) as DialogueData
	var lines := record(runner.line_started)
	var finished := record(runner.finished)
	var authored := runner.available_lines(data)
	check_eq(authored.size(), count, id + " line count")
	check(runner.start(data, &"npc_gate_guard"), id + " starts")
	var replies := 0
	var i := 0
	while runner.is_active():
		await ticks(3)
		check(box.visible, "%s line %d shows the box" % [id, i + 1])
		check_eq(lines.size(), i + 1, "%s line %d is the current one" % [id, i + 1])
		check_eq((box.get_node("%Speaker") as Label).text, "Bảo vệ", id + " shows the speaker")
		check_eq(box.get_rect(), BOX_SHORT, id + " keeps the box layout")
		await _press()
		check(not box.is_typing() and text.visible_characters == -1, id + " shows the whole line")
		if box.is_choosing():
			# The first choice is focused once the menu arms; its reply is one more line.
			check(not cursor.visible, id + " shows the choice menu instead of the marker")
			replies += runner.current_choices()[0].reply.size()
		else:
			check(cursor.visible, id + " waits with the marker")
		await _press()
		i += 1
	check_eq(i, count + replies, id + " plays every authored line and the chosen reply")
	check_eq(finished.size(), 1, id + " finishes once")
	check(not box.visible and not runner.is_active(), id + " closes after %d lines" % count)


func _test_gate() -> void:
	var state := GameState.new()
	_open_box(state)
	await _play_gate("gate_no_card", 2)
	state.has_admission_letter = false
	await _play_gate("gate_refused", 2)
	await _close_box()


func _test_preview() -> void:
	var preview := (load(PREVIEW_SCENE) as PackedScene).instantiate() as Control
	check(preview.theme == null, "Preview inherits the project theme")
	root.add_child(preview)
	await process_frame
	await process_frame
	await process_frame
	check_eq(preview.size, Vector2(1920, 360), "Preview is three screens wide")
	var samples: Array[Control] = []
	samples.assign(preview.get("samples"))
	check_eq(samples.size(), 3, "Preview has three samples")
	var rects: Array[Rect2] = [Rect2(8, 302, 624, 50), Rect2(648, 284, 624, 68), Rect2(1288, 302, 624, 50)]
	var speakers: Array[String] = ["An", "An", "Bảo vệ"]
	for frames in [0, 60]:
		await ticks(frames)
		for i in samples.size():
			var sample := samples[i] as DialogueBox
			check(sample.is_visible_in_tree(), "%s shows after %d frames" % [sample.name, frames])
			check_eq(sample.get_global_rect(), rects[i], sample.name + " keeps its rect")
			check(not sample.is_typing(), sample.name + " has finished typing")
			check_eq((sample.get_node("%Text") as Label).visible_characters, -1, sample.name + " shows all its text")
			check((sample.get_node("%Cursor") as Control).visible, sample.name + " shows a steady marker")
			check_eq((sample.get_node("%Speaker") as Label).text, speakers[i], sample.name + " speaker")
	check_eq((samples[1].get_node("%Text") as Label).get_line_count(), 3, "Long sample wraps to three lines")
	check((samples[2].get_node("%Text") as Label).text.contains("Ẩ Ỗ ợ ữ Đ"), "Marks sample has stacked marks")
	preview.free()
	await ticks(1)


func _choice_data() -> DialogueData:
	var data := _data(["Em có thẻ sinh viên chưa?", "Vào đi em!"] as Array[String])
	for label in ["Dạ, em có giấy báo ạ", "Em là sinh viên năm... 0", "Mặt em là dân IT mà chú"]:
		var choice := DialogueChoice.new()
		choice.text = label
		choice.reply = PackedStringArray(["Đáp: " + label])
		data.lines[0].choices.append(choice)
	return data


## Someone who skims the lines meets the menu in the middle of a burst: nothing is picked before a pause, however the
## presses come, and the first press after it picks at once.
func _test_choice_burst() -> void:
	_open_box()
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var made := record(runner.choice_made)
	var data := _choice_data()
	for how: String in ["E", "a click", "a tap"]:
		for period: int in [6, 8, 12, 20]:
			made.clear()
			runner.start(data, &"npc_test")
			await ticks(2)
			var on_choice := Vector2.ZERO
			for i in int(180.0 / period):
				if box.is_choosing():
					on_choice = box.choice_buttons()[0].get_global_rect().get_center()
				if how == "E":
					await tap_action(&"interact")
				elif how == "a click":
					await tap_gui(on_choice)
				else:
					await _tap(on_choice)
				await ticks(period - 2)
			var label := "%s every %.2f s" % [how, period / 60.0]
			check(box.is_choosing() and made.is_empty(), "%s picks nothing unseen" % label)
			await ticks(24)
			check(box.choice_buttons()[0].has_focus(), "%s: the menu takes a pick 0.4 s after the last press" % label)
			await tap_action(&"interact")
			check_eq(made.size(), 1, "%s: then one press picks" % label)
			while runner.is_active():
				runner.advance()
			await ticks(1)
	# ↓ before the menu armed: it moves, so the E after it does not pick the first choice.
	made.clear()
	runner.start(data, &"npc_test")
	await ticks(2)
	await _press()
	check(box.is_choosing() and box.is_input_locked(), "The menu has just opened")
	await tap_action(&"ui_down")
	check(box.choice_buttons()[1].has_focus(), "An arrow key moves at once")
	await tap_action(&"interact")
	check(made.size() == 1 and made[0][0] == 1, "and E picks the choice it moved to")
	await _close_box()


func _test_choices() -> void:
	_open_box()
	var made := record(runner.choice_made)
	check(runner.start(_choice_data(), &"npc_test"), "Choice dialogue starts")
	await ticks(2)
	check(not box.is_choosing(), "No menu while the line types")
	await _press()
	check(box.is_choosing() and not cursor.visible, "The menu replaces the marker once the line is read")
	var buttons := box.choice_buttons()
	check_eq(buttons.size(), 3, "One button per choice")
	check(buttons.all(func(b: Button) -> bool: return not b.has_focus()), "No button is focused during the lock")
	await tap_action(&"interact")
	check(made.is_empty() and box.is_choosing(), "A press during the lock picks nothing")
	await _unlocked()
	await ticks(1)
	check(buttons[0].has_focus(), "The first choice is focused once the menu arms")
	var menu := box.get_node("%Choices") as Control
	var rect := menu.get_global_rect()
	check(Rect2(8, 8, 624, 344).encloses(rect), "The menu stays in the safe margin (%s)" % rect)
	check_eq(rect.position, rect.position.round(), "The menu sits on whole pixels")
	check(rect.end.y <= box.get_global_rect().position.y + 4.0, "The menu sits above the box")
	await tap_action(&"ui_down")
	check(buttons[1].has_focus(), "ui_down moves to the next choice")
	# A pause (the pause menu takes focus) disarms the menu; it comes back on the same row after a fresh lock.
	paused = true
	await ticks(1)
	buttons[1].release_focus()
	paused = false
	await ticks(1)
	check(box.is_input_locked() and not buttons[1].has_focus(), "Resuming re-locks the menu")
	await tap_action(&"interact")
	check(made.is_empty(), "The key that closes the pause menu picks nothing")
	await _unlocked()
	await ticks(1)
	check(buttons[1].has_focus(), "The focused row comes back after the pause")
	await tap_action(&"interact")
	check_eq(made.size(), 1, "E picks the focused choice")
	check_eq(made[0][0], 1, "The second choice was picked")
	await ticks(2)
	check(not box.is_choosing(), "The menu closes after a pick")
	check_eq(text.text, "Đáp: Em là sinh viên năm... 0", "The reply plays next")
	# Mouse: the same menu, picked by a click.
	await _press()
	await _press()
	await _press()
	await _press()
	check(not runner.is_active(), "The conversation finishes")
	check(runner.start(_choice_data(), &"npc_test"), "Choice dialogue starts again")
	await ticks(2)
	await _press()
	await _unlocked()
	await ticks(1)
	var third := box.choice_buttons()[2]
	var at := third.get_global_rect().get_center()
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = at
		click.global_position = at
		Input.parse_input_event(click)
		await ticks(1)
	check_eq(made.size(), 2, "A click picks a choice")
	check_eq(made[1][0], 2, "The clicked choice was picked")
	await _close_box()
