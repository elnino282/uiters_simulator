class_name ClassroomScreen
extends Control
## The hot seat's HUD (PD-111, UI_STYLE.md §11), rebuilt from each server snapshot: a header, the MC (Thầy Đông's bust
## and what he says), the projector board with the question, four answers, one row of actions, and on the right the
## ladder under the three lifelines. Built from the theme's type variations; only an answer's picked, right and wrong
## grounds are painted here. The local selection is provisional: only a server snapshot can lock or reveal it.
signal leave_requested
signal action(run: int, number: int, command: int, value: int)
signal resumed
signal practice_tick(now: int)

const A := ClassRules.Action
const MC: TeacherLines = preload("res://data/minigames/classroom/teacher_lines.tres")
const LECTURER: NPCDefinition = preload("res://data/npcs/npc_lecturer_bien.tres")
const DOLL := preload("res://scenes/characters/paperdoll.tscn")
const REWARDS := preload("res://scenes/minigames/shared/reward_strip.tscn")
const UNSAVED := "Không lưu điểm"
## The height the result keeps for the RewardStrip under it.
const REWARDS_HEIGHT := 34.0
const INK := Color("222034")
const PAPER := Color("eee5cf")
const GOLD := Color("e5ac69")
const GREEN := Color("365b3d")
const RED := Color("914b4b")
const DIM := Color("3f3f55")
## Narrower than this (a phone's safe area), the ladder folds into a button and the MC shows as the 48 px portrait.
const WIDE := 590.0
const LADDER_WIDTH := 116.0
const HELPS := [A.HALF, A.POLL, A.FRIEND]
const HELP_NAMES := ["50:50", "Hỏi lớp", "Hỏi bạn"]
const HELP_KEYS := ["cl_half", "cl_poll", "cl_friend"]
const HELP_HINTS := ["F", "P", "H"]
var settings: LocalSettings
var practice: bool = false
## What the player's own lesson brought (ClassroomWiring), told under its result.
var report: GameReport
var state: Dictionary = {}
var number: int = 0
var picked: int = -1
var feel := GameFeel.new()
var audio := ClassroomAudio.new()
var music := MillionaireAudioController.new()
var _body := Control.new()
var _board: Dictionary = {}
var _last: Dictionary = {}
var _menu: String = ""
var _end: int = 0
var _clock: Label
var _tiles: Array[Button] = []
var _buttons: Dictionary = {}
var _last_frame: int = 0
var _bar: ColorRect
var _duration: int = 1
var _page: int = 0
## The MC's expression at the last render, so a change bounces the bust once.
var _face: StringName = &""
## The clock's colour outside the last 3 seconds: paper on the stage, ink on a card.
var _clock_ink: Color = PAPER
## The answer this watcher voted for in the poll under way (-1: none), so its tile shows it.
var _vote: int = -1
## The last 3 seconds of the player's own time to answer: the MC and the lock hurry it.
var _urgent: bool = false
## The run's end plays over the last question (GameFeel.finish); the result is drawn once it is over.
var _held: bool = false
## Where the stage's nodes begin in _body (what slides up with the result).
var _stage_from: int = 0


static func reduced_motion(stored: LocalSettings) -> bool:
	return stored != null and bool(stored.value(SettingsPage.SECTION, SettingsPage.FOOTBALL_REDUCED, false))


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_body)
	add_child(audio)
	add_child(music)
	add_child(feel)
	feel.follow(settings)
	MobilePlatform.bind_viewport_safe_area(self, _safe_area)
	_safe_area()


func _safe_area() -> void:
	var insets := MobilePlatform.viewport_safe_insets(self)
	# Desktop multi-monitor safe rectangles may have a global screen origin.
	if insets.top + insets.bottom > 60 or insets.left + insets.right > 160:
		insets = {}
	apply_safe_area(insets)


func apply_safe_area(insets: Dictionary) -> void:
	_body.position = Vector2(insets.get("left", 0), insets.get("top", 0))
	feel.bind(_body)
	_body.size = Vector2(640, 360) - _body.position - Vector2(insets.get("right", 0), insets.get("bottom", 0))
	_render()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if practice:
		practice_tick.emit(now)
	elif _last_frame > 0 and now - _last_frame > 1000:
		resumed.emit()
	_last_frame = now
	if _held and not feel.holds_result():
		_show_result()
	if is_instance_valid(_clock):
		var ms := maxi(0, _end - now)
		var seconds := ceili(ms / 1000.0)
		var time_text := "%02d s" % seconds
		if _clock.text != time_text:
			_clock.text = time_text
			_clock.add_theme_color_override("font_color", Color("c46c56") if ms <= 3000 else _clock_ink)
		if is_instance_valid(_bar):
			_bar.size.x = floorf(_bar.get_parent_control().size.x * clampf(float(ms) / _duration, 0, 1))
			_bar.color = Color("c46c56") if ms <= 3000 else DIM
		audio.follow_countdown(ms)
		var urgent: bool = ms > 0 and ms <= 3000 and state.get("mine", false) and state.get("phase") == "question"
		if urgent != _urgent:
			_urgent = urgent
			_render()


func show_board(data: Dictionary) -> void:
	_board = data
	if _menu in ["week", "all"]:
		_render()


func show_state(data: Dictionary) -> void:
	if data.has("race"):
		_show_race(data)
		return
	if state.has("race"):
		state = {}
		_menu = ""
	# Online the state comes through JSON, whose numbers are floats, and has() tells 3.0 from 3.
	data = data.duplicate()
	for key: String in ["used", "hidden", "distribution"]:
		if data.has(key):
			data[key] = (data[key] as Array).map(func(value: Variant) -> int: return int(value))
	var changed: bool = data.phase != state.get("phase") or data.run != state.get("run") or data.number != number
	# A lifeline pauses the question and gives it back: the provisional pick stays through it.
	var same_question: bool = data.run == state.get("run") and data.number == number \
			and state.get("phase") in ["question", "help"] and data.phase in ["question", "help"]
	# Somebody who comes in on a result only sees it: its end was played before.
	var watched: bool = data.run == state.get("run") and state.get("phase") in ["question", "locked", "reveal", "help"]
	state = data
	number = int(data.number)
	_end = Time.get_ticks_msec() + int(data.ms)
	music.apply(data)
	if data.phase == "question":
		_duration = maxi(1, int(data.get("total_ms", data.ms)))
	elif changed:
		_duration = maxi(1, int(data.ms))
	if changed:
		if not same_question:
			picked = -1
		_vote = -1
		_urgent = false
		if not (state.phase == "lobby" and _menu in ["week", "all", "review", "guide"]):
			_menu = ""
		audio.stop_countdown()
		if _held:
			_held = false
			feel.stop()
		match data.phase:
			"help":
				if data.get("hint", false) or data.get("poll", false):
					audio.play(&"tick")
			"intro":
				feel.stop()
				feel.miss()
			"question":
				audio.start_countdown(int(data.ms))
			"reveal":
				if data.answer == data.choice:
					var hit := feel.play(GameFeel.Tier.MEDIUM, Vector2(300, 140), ClassRules.LADDER[number],
							{"shake": false, "hit_stop": false, "sound": false})
					audio.play(&"ting", float(hit.pitch))
				else:
					feel.miss()
					audio.play(&"bup")
			"result":
				_last = data.result
				if int(_last.step) == 15:
					audio.play(&"applause")
				if watched:
					_play_end()
	if state.hidden.has(picked):
		picked = -1
	_render()


func _show_race(data: Dictionary) -> void:
	var previous: Dictionary = state.get("race", {})
	var race: Dictionary = data.race
	if previous.is_empty():
		_menu = ""
		_held = false
		feel.stop()
		music.apply({"phase": "lobby", "run": race.run, "number": 0})
	if race.phase == "result":
		_menu = ""
	if race.phase != previous.get("phase") or race.number != previous.get("number"):
		audio.stop_countdown()
		if race.phase == "question":
			audio.start_countdown(int(race.ms))
	state = data
	number = int(race.number)
	_end = Time.get_ticks_msec() + int(race.ms)
	_duration = maxi(1, int(race.get("total_ms", race.ms)))
	_render()


## The shared end over the last question: the million is a win, nothing is the player's loss, and a kept score (or
## somebody else's run) says its points.
func _play_end() -> void:
	_held = true
	var step := int(_last.step)
	var word := "%s ĐIỂM" % ClassRules.points(step)
	if step == 15:
		feel.finish(GameFeel.Outcome.WIN, {"word": word, "line": state.who})
	elif step == 0 and state.mine:
		feel.finish(GameFeel.Outcome.LOSS)
	else:
		feel.finish(GameFeel.Outcome.EVEN, {"word": word, "line": "" if state.mine else str(state.who)})


## The end is over: the result, sliding up unless the player skipped it.
func _show_result() -> void:
	_held = false
	var slides := feel.slides()
	feel.stop()
	_render()
	var cards: Array[CanvasItem] = []
	for node in _body.get_children().slice(_stage_from):
		cards.append(node as CanvasItem)
	ResultSlide.attach(self, cards, slides)


func _act(command: int, value: int = -1) -> void:
	var card := _menu != ""
	_menu = ""
	action.emit(int(state.run), number, command, value)
	if card:
		_render()  # the card closes even when the server lets the action drop


func _race_act(command: int, value: int = -1) -> void:
	_menu = ""
	if command == A.RACE_JOIN:
		action.emit(int(state.race_run), 0, command, value)
	elif state.has("race"):
		if command == A.RACE_ANSWER:
			for tile in _tiles:
				tile.disabled = true
		action.emit(int(state.race.run), int(state.race.number), command, value)


func _open(menu: String) -> void:
	_menu = menu
	_page = 0
	_render()


func _input(event: InputEvent) -> void:
	if not visible or not event.is_pressed() or event.is_echo():
		return
	if event.is_action_pressed(&"pause"):
		if _menu != "":
			_open("")
		elif state.has("race"):
			if state.race.phase in ["waiting", "result"]:
				_race_act(A.RACE_LEAVE)
			else:
				_open("withdraw")
		elif state.get("mine", false) and state.phase != "result":
			_open("leave")
		else:
			leave_requested.emit()
	else:
		var used := false
		for key: String in _buttons:
			var button: Button = _buttons[key]
			if event.is_action_pressed(key) and not button.disabled:
				button.pressed.emit()
				used = true
				break
		if not used:
			return
	get_viewport().set_input_as_handled()


func _put(control: Control, rect: Rect2) -> void:
	control.position = rect.position
	control.size = rect.size
	_body.add_child(control)


func _fill(rect: Rect2, color: Color) -> ColorRect:
	var block := ColorRect.new()
	block.color = color
	block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_put(block, rect)
	return block


## A frame of the UI kit (OnlinePanel: wood around paper).
func _panel(rect: Rect2, variation: StringName = &"OnlinePanel") -> void:
	var frame := PanelContainer.new()
	frame.theme_type_variation = variation
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_put(frame, rect)


## A line of text in a type variation of the theme (UI_STYLE.md §5); `color` only where the ground is not paper.
func _text(line: String, rect: Rect2, variation: StringName = &"", color: Variant = null) -> Label:
	var label := Label.new()
	label.text = line
	label.theme_type_variation = variation
	if color != null:
		label.add_theme_color_override("font_color", color)
	# A wrapped label hides a line taller than itself, so a one-line slot (a ladder row, a name plate) does not wrap.
	if rect.size.y >= 20:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_put(label, rect)
	return label


func _button(title: String, rect: Rect2, callback: Callable, variation: StringName = &"OnlineButton", key: String = "") -> Button:
	var button := Button.new()
	button.text = title
	button.theme_type_variation = variation
	button.focus_mode = Control.FOCUS_NONE
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if key.begins_with("cl_answer_"):
		button.set_meta(&"custom_press_sound", true)
	button.pressed.connect(callback)
	if key != "":
		_buttons[key] = button
	_put(button, rect)
	return button


## An answer's own ground (picked, right, wrong): the one place a button leaves the theme's four states.
func _paint(button: Button, ground: Color, ink: Color) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = ground
	style.border_color = INK
	style.set_border_width_all(1)
	style.set_content_margin_all(4)
	for mode: String in ["normal", "hover", "pressed", "disabled"]:
		button.add_theme_stylebox_override(mode, style)
	for mode: String in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
		button.add_theme_color_override(mode, ink)


## A key's name after a label, on a keyboard only (UI_STYLE.md §12: touch hides key names).
func _keyed(label: String, key: String) -> String:
	return label if TouchSettings.is_enabled(settings) else "%s · %s" % [label, key]


func _render() -> void:
	if _held:
		return
	_clock = null
	_clock_ink = PAPER
	_bar = null
	_tiles.clear()
	_buttons.clear()
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	var w := _body.size.x
	var h := _body.size.y
	_fill(Rect2(0, 0, w, h), INK)
	if state.is_empty():
		_text("Đang nhận ghế…", Rect2(0, 0, w, h), &"OnlineSubheading", PAPER)
		return
	if state.has("race"):
		ClassRaceView.render(self, state.race, w, h)
		if _menu != "":
			_overlay(w, h)
		return
	var playing: bool = state.phase in ["question", "locked", "reveal", "help"]
	var wide := w >= WIDE
	var width := w - LADDER_WIDTH if wide else w
	_header(width, playing, wide)
	if wide:
		_ladder(Rect2(width, 0, LADDER_WIDTH, h), true)
	if playing:
		_question(width, h, wide)
	else:
		_stage_from = _body.get_child_count()
		_stage(width, h, wide)
	if _menu != "":
		_overlay(w, h)


func _header(width: float, playing: bool, wide: bool) -> void:
	var leave: Callable = _open.bind("leave") if state.mine and state.phase != "result" else leave_requested.emit
	_button("Rời lớp", Rect2(width - 82, 1, 80, 44), leave)
	if playing and not wide:
		_button("Tháp · Câu %d / 15" % number, Rect2(2, 1, 150, 44), _open.bind("ladder"))
	else:
		_text("UITERS BILLIONAIRE", Rect2(4, 0, 150, 46), &"UiSection", GOLD)
	if state.phase != "lobby" and state.has("race_run") and state.race_count >= 0:
		_race_button(Rect2(156, 1, width - 316, 44))
	else:
		_text("%s  •  Câu %02d / 15" % [state.who, number] if number else "Lớp CLC · Tòa C", Rect2(156, 0, width - 316, 46),
				&"OnlineTitle", PAPER)
	if playing or (state.phase == "lobby" and not state.queue.is_empty()):
		_clock = _text("", Rect2(width - 158, 0, 72, 46), &"OnlineSubheading", PAPER)


## The MC on the left of the stage: the 96 px bust (the 48 px portrait when narrow) over a name plate, and what he
## says in a paper bubble under the board. Returns the width the MC takes.
func _mc(top: float, bottom: float, width: float, wide: bool, speech: String) -> float:
	var face := &"default"
	if state.phase == "locked":
		face = &"thinking"
	elif state.phase == "reveal":
		face = &"happy" if state.answer == state.choice else &"sorry"
	elif state.phase == "result":
		face = &"happy" if int(state.result.step) > 0 else &"sorry"
	var side := 96.0 if wide else 48.0
	var bust := TextureRect.new()
	bust.name = "Mc"
	bust.texture = MC.busts[face] if wide else LECTURER.portraits[face if LECTURER.portraits.has(face) else &"default"]
	bust.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bust.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bust.set_meta(&"face", face)
	var bubble := 36.0 if wide else 20.0
	var bubble_top := bottom - bubble - 2
	var plate_top := minf(top + side + 2, bubble_top - 16)
	_put(bust, Rect2(4, plate_top - 2 - side, side, side))
	if face != _face and _face != &"" and not feel.reduced_motion:
		var rest := roundf(bust.position.y)
		bust.position.y = rest - 3
		bust.create_tween().tween_method(func(y: float) -> void: bust.position.y = roundf(y), rest - 3, rest, 0.18)
	_face = face
	_fill(Rect2(4, plate_top, side, 14), GOLD)
	_text(MC.speaker if wide else "Thầy", Rect2(4, plate_top, side, 14), &"OnlineTitle", INK)
	# The bubble: paper, with a tail up to the MC.
	_fill(Rect2(4, bubble_top, width - 8, bubble), INK)
	_fill(Rect2(5, bubble_top + 1, width - 10, bubble - 2), PAPER)
	_fill(Rect2(side / 2, bubble_top - 3, 6, 4), INK)
	_fill(Rect2(side / 2 + 1, bubble_top - 2, 4, 4), PAPER)
	_text(speech, Rect2(10, bubble_top + 1, width - 20, bubble - 2), &"", INK).name = "Speech"
	return side + 8


## The three lifelines: on top of the ladder when wide, a row over the answers when narrow.
func _helps(rect: Rect2, across: bool) -> void:
	var choosing: bool = state.get("mine", false) and state.phase == "question"
	for i in 3:
		var used: bool = state.get("used", []).has(HELPS[i])
		var slot := Rect2(rect.position + Vector2(i * rect.size.x / 3, 0), Vector2(rect.size.x / 3 - 2, rect.size.y)) if across \
				else Rect2(rect.position + Vector2(0, i * 46), Vector2(rect.size.x, 44))
		var button := _button(HELP_NAMES[i] + " · Hết" if used else _keyed(HELP_NAMES[i], HELP_HINTS[i]), slot,
				_command.bind(HELPS[i]), &"OnlineButton", HELP_KEYS[i])
		button.disabled = used or not choosing


## The ladder of 15 steps, the safe ones marked; `helps` puts the lifelines on top of it.
func _ladder(rect: Rect2, helps: bool) -> void:
	_fill(rect, INK)
	_fill(Rect2(rect.position, Vector2(1, rect.size.y)), DIM)
	var top := rect.position.y + 2
	if helps:
		_helps(Rect2(rect.position + Vector2(4, 2), Vector2(rect.size.x - 8, 136)), false)
		top += 140
	var row := floorf((rect.end.y - top - 2) / 15.0)
	var result: bool = state.phase == "result"
	for i in range(1, 16):
		var r := Rect2(rect.position.x + 4, top + (15 - i) * row, rect.size.x - 8, row)
		var safe := i in [5, 10, 15]
		var active: bool = i == number if not result else i == state.result.step or state.result.step == 15
		var passed: bool = not result and i < number
		if active:
			_fill(r.grow_individual(0, 0, 0, -1), GOLD)
		var ink := INK if active else (GOLD if safe else (Color("9b9c91") if passed else PAPER))
		var variation := &"OnlineTitle" if row >= 16 else &"UiSmall"
		_text("%02d" % i, Rect2(r.position, Vector2(26, row)), variation, ink)
		_text(ClassRules.points(i), Rect2(r.position + Vector2(26, 0), Vector2(r.size.x - 28, row)), variation, ink)
		if safe and not active:
			_fill(Rect2(r.position + Vector2(24, row / 2 - 2), Vector2(3, 3)), GOLD)


func _stage(w: float, h: float, wide: bool) -> void:
	var lobby: bool = state.phase == "lobby"
	var bottom := h - (104.0 if lobby else 54.0)
	var speech: String = str(state.line)
	if speech == "":
		speech = "15 câu • Mốc an toàn ở câu 5 và 10 • Mỗi trợ giúp dùng một lần."
	var left := _mc(48, bottom, w, wide, speech)
	var board := Rect2(left, 48, w - left - 4, bottom - (42.0 if wide else 26.0) - 48)
	_panel(board)
	var inner := board.grow(-8)
	if lobby:
		var names: Array = state.queue
		var heading := "Chinh phục 1.000.000 điểm" if practice else "Hàng chờ"
		if state.position == 0:
			heading = "Đến lượt bạn! Bấm Vào ghế nóng"
		elif not names.is_empty():
			heading = "Hàng chờ · Đang mời %s" % names[0]
		_text(heading, Rect2(inner.position, Vector2(inner.size.x, 16)), &"UiSection").name = "QueueTitle"
		var lines: Array[String] = []
		if practice:
			lines.append("Chơi ngoại tuyến cùng NPC · Không lưu điểm")
			lines.append("Đăng nhập và vào phòng để được xếp hạng.")
		for i in mini(names.size(), 6):
			lines.append("%d.  %s%s" % [i + 1, names[i], "  (bạn)" if i == state.position else ""])
		if names.size() > 6:
			lines.append("… và %d bạn nữa" % (names.size() - 6))
		_text("\n".join(lines) if not lines.is_empty() else "Ghế nóng đang trống.\nEm lên trước nhé!",
				Rect2(inner.position + Vector2(0, 18), inner.size - Vector2(0, 18)))
		if state.has("race_run") and not practice:
			_queue_button(Rect2(4, h - 100, w / 2 - 6, 46))
			_race_button(Rect2(w / 2 + 2, h - 100, w / 2 - 6, 46))
		else:
			_queue_button(Rect2(4, h - 100, w - 8, 46))
		var more: Array = [["Cách chơi", "guide"]]
		if not practice:
			more.append(["Bảng xếp hạng", "week"])
		if not _last.is_empty():
			more.append(["Xem lại lượt vừa rồi", "review"])
		var slot := (w - 4) / more.size()
		for i in more.size():
			_button(more[i][0], Rect2(4 + i * slot, h - 50, slot - 4, 46), _open.bind(more[i][1]))
		return
	var doll := DOLL.instantiate() as Paperdoll
	doll.name = "Contestant"
	doll.look = AvatarLook.from_json(state.look, doll.catalog)
	doll.raising_hand = state.phase == "result" and state.result.step == 15
	doll.scale = Vector2.ONE * (3 if inner.size.y >= 100 else 2)
	doll.position = Vector2(inner.end.x - 40, inner.end.y - 10)
	_body.add_child(doll)
	var words := Rect2(inner.position, inner.size - Vector2(84, 0))
	if state.phase != "result":
		_text("%s\nlên ghế nóng!" % state.who, words, &"OnlineSubheading")
		return
	_text(str(state.who), Rect2(words.position, Vector2(words.size.x, 18)), &"UiSection")
	_text("%s điểm" % ClassRules.points(int(_last.step)), Rect2(words.position + Vector2(0, 18), Vector2(words.size.x, 34)),
			&"OnlineHeading")
	var detail: String = str(_last.reason)
	if state.mine and practice:
		detail += "\nKhông lưu điểm"
	elif state.mine:
		if _last.get("saved", false):
			detail += "\nKỷ lục %s  ·  Hạng tuần %d" % [ClassRules.dotted(int(_last.best)), _last.week_rank]
		if report != null:
			var rewards := REWARDS.instantiate() as RewardStrip
			rewards.tells_record = false
			rewards.centred = true
			_put(rewards, Rect2(words.position.x, words.end.y - REWARDS_HEIGHT, words.size.x, REWARDS_HEIGHT))
			rewards.follow(report)
			words.size.y -= REWARDS_HEIGHT
	var detail_top := 54.0
	if state.mine and _last.get("saved", false) and _last.get("new_record", false):
		var chip := Rect2(words.position.x + words.size.x / 2 - 55, words.position.y + 54, 110, 16)
		_fill(chip, GOLD)
		_text("KỶ LỤC MỚI!", chip, &"OnlineTitle", INK).name = "Record"
		detail_top = 72.0
	_text(detail, Rect2(words.position + Vector2(0, detail_top), words.size - Vector2(0, detail_top)), &"OnlineMeta")
	var action_width := floorf((w - 4) / (2 if practice else 3))
	if state.mine:
		_queue_button(Rect2(4, h - 50, action_width - 4, 46))
	_button("Xem lại", Rect2(4 + action_width, h - 50, action_width - 4, 46), _open.bind("review"))
	if not practice:
		_button("Xếp hạng", Rect2(4 + action_width * 2, h - 50, action_width - 4, 46), _open.bind("week"))


func _race_button(rect: Rect2) -> void:
	var count := int(state.race_count)
	var title := "Đấu kiến thức · %d/4" % count if count >= 0 else "Đang thi đấu"
	var button := _button(title, rect, _race_act.bind(A.RACE_JOIN), &"OnlinePrimary")
	button.disabled = count < 0 or count >= ClassRace.MAX_PLAYERS


func _queue_button(rect: Rect2) -> void:
	if state.phase == "result" and state.get("queue", []).is_empty():
		_button("Chơi lại", rect, _act.bind(A.JOIN), &"OnlinePrimary", "cl_lock")
	elif state.phase == "lobby" and (state.queue.is_empty() or state.position == 0):
		_button("Vào ghế nóng", rect, _act.bind(A.JOIN), &"OnlinePrimary", "cl_lock")
	elif int(state.get("position", -1)) >= 0:
		_button("Rời hàng chờ  ·  #%d" % (state.position + 1), rect, _act.bind(A.UNQUEUE))
	else:
		_button("Đăng ký ghế nóng", rect, _act.bind(A.JOIN), &"OnlinePrimary")


## The same board, time bar and optional clip in both modes.
func _project_question(data: Dictionary, board: Rect2) -> void:
	var clip: Dictionary = data.screen if data.screen.has("clip") else {}
	_panel(board)
	var inner := board.grow(-8)
	if data.phase in ["question", "help"]:
		var track := _fill(Rect2(inner.position.x, inner.end.y - 3, inner.size.x, 3), Color("c49a6c"))
		_bar = ColorRect.new()
		_bar.size = track.size
		track.add_child(_bar)
		inner.size.y -= 5
	var text_width := inner.size.x if clip.is_empty() else floorf(inner.size.x * 0.5)
	var long: bool = str(data.text).length() > 60 or inner.size.y < 60
	_text(data.text, Rect2(inner.position, Vector2(text_width, inner.size.y)), &"UiSection" if long else &"OnlineSubheading").name = "Question"
	if not clip.is_empty():
		var view := ProjectorView.new()
		view.reduced = feel.reduced_motion
		_put(view, Rect2(inner.position.x + text_width + 4, inner.position.y, inner.size.x - text_width - 4, inner.size.y))
		view.play(clip.clip, int(clip.beat))


func _style_answer(tile: Button, ground: Variant, hidden: bool = false) -> void:
	if ground != null:
		_paint(tile, ground, INK if ground == GOLD else PAPER)
	elif not hidden:
		# A watcher reads the answers too: only an answer 50:50 removed looks locked.
		tile.add_theme_stylebox_override("disabled", tile.get_theme_stylebox("normal"))
		tile.add_theme_color_override("font_disabled_color", tile.get_theme_color("font_color"))
	_tiles.append(tile)


func _question(w: float, h: float, wide: bool) -> void:
	var reveal: bool = state.phase == "reveal"
	var choosing: bool = state.mine and state.phase == "question"
	var answering: bool = choosing or state.get("poll", false) or state.get("hint", false)
	var tiles_top := h - 148
	var stage_bottom := tiles_top - (4.0 if wide else 50.0)
	var speech: String = MC.confirm if picked >= 0 and choosing else str(state.line)
	if choosing and _urgent:
		speech = "Bấm Chốt đi em!" if picked >= 0 else "Sắp hết giờ, chọn một đáp án nhé!"
	elif state.get("hint", false):
		speech = "%s nhờ bạn giúp! Chạm đáp án bạn tin là đúng." % state.who
	elif state.get("poll", false):
		speech = "Cả lớp bình chọn giúp %s nhé! Chạm một đáp án." % state.who
	var left := _mc(48, stage_bottom, w, wide, speech)
	var board := Rect2(left, 48, w - left - 4, stage_bottom - (42.0 if wide else 26.0) - 48)
	_project_question(state, board)
	if not wide:
		_helps(Rect2(4, tiles_top - 48, w - 6, 44), true)
	# The four answers.
	var votes: Array = state.get("distribution", [])
	for i in 4:
		var hidden: bool = state.hidden.has(i)
		var mark := ""
		var ground: Variant = null
		if reveal and state.answer == i:
			mark = "Đúng · "
			ground = GREEN
		elif reveal and state.choice == i:
			mark = "Sai · "
			ground = RED
		elif (picked == i and state.get("mine", false)) or state.get("choice", -1) == i:
			mark = "Chọn · "
			ground = GOLD
		elif _vote == i and state.phase == "help":
			mark = "Phiếu · "
			ground = GOLD
		var rect := Rect2(4 + (i % 2) * (w - 4) / 2, tiles_top + (i / 2) * 48, (w - 4) / 2 - 4, 46)
		var tile := _button("—" if hidden else mark + "ABCD"[i] + ".  " + str(state.choices[i]), rect, _pick.bind(i),
				&"OnlineButton", "cl_answer_%d" % (i + 1))
		tile.disabled = hidden or not answering
		_style_answer(tile, ground, hidden)
		if votes.size() == 4 and not hidden:
			var percent := int(votes[i])
			_fill(Rect2(rect.position + Vector2(3, 40), Vector2(floorf((rect.size.x - 6) * percent / 100.0), 3)), RED if ground == null else PAPER)
			_text("%d%%" % percent, Rect2(rect.end.x - 40, rect.position.y + 2, 36, 16), &"OnlineTitle", INK if ground != GREEN and ground != RED else PAPER)
		if ground == GOLD and state.phase == "locked" and not feel.reduced_motion:
			tile.modulate = Color(1, 0.72, 0.42)
			tile.create_tween().tween_property(tile, "modulate", Color.WHITE, 0.8)
		elif not tile.disabled and not choosing and not feel.reduced_motion:
			# Asked to help: the answers call for a tap.
			var pulse := tile.create_tween().set_loops(4)
			pulse.tween_property(tile, "modulate", Color(1, 0.8, 0.5), 0.35)
			pulse.tween_property(tile, "modulate", Color.WHITE, 0.35)
	_actions(w, h, choosing, reveal)


## The bottom row: what is going on (left), and the one thing to press (right).
func _actions(w: float, h: float, choosing: bool, reveal: bool) -> void:
	var y := h - 50
	var info: String = state.get("advice", "")
	if reveal:
		info = state.why
	elif state.get("hint", false):
		info = "Bạn được hỏi · Chạm một đáp án để gợi ý riêng"
	elif state.get("poll", false):
		info = "Bình chọn · Chạm một đáp án"
	elif _vote >= 0 and state.phase == "help":
		info = "Đã gửi phiếu · Cảm ơn bạn"
	elif state.phase == "help":
		info = "Đồng hồ câu hỏi tạm dừng" if state.mine else "Đang chờ trợ giúp…"
	elif info == "" and choosing:
		info = "Câu này %s · Sai về %s" % [ClassRules.points(number), ClassRules.points(ClassRules.floor_step(number - 1))]
		if number > 1:
			info += " · Dừng giữ %s" % ClassRules.points(number - 1)
	elif info == "":
		info = "Câu này · %s điểm" % ClassRules.points(number)
		if not state.mine and state.phase == "question":
			info = "Đang xem %s · %s" % [state.who, info]
	var right := minf(200, w * 0.38)
	var left := 4.0
	if choosing:
		var stop := _button(_keyed("Dừng", "X"), Rect2(4, y, 84, 46), _command.bind(A.STOP), &"OnlineButton", "cl_stop")
		stop.disabled = number <= 1
		left = 92
	_text(info, Rect2(left, y, w - right - left - 8, 46), &"OnlineTitle", GOLD).name = "Info"
	var slot := Rect2(w - right - 4, y, right, 46)
	if choosing:
		var lock := _button(_keyed("Chốt", "Space"), slot, _command.bind(A.LOCK), &"OnlinePrimary", "cl_lock")
		lock.disabled = picked < 0
		if _urgent and picked >= 0 and not feel.reduced_motion:
			var blink := lock.create_tween().set_loops()
			blink.tween_property(lock, "modulate", Color(1, 0.75, 0.45), 0.25)
			blink.tween_property(lock, "modulate", Color.WHITE, 0.25)
	elif state.get("hint", false):
		_button("Từ chối", slot, _act.bind(A.HINT, -1))
	elif not state.mine:
		_queue_button(slot)
	else:
		var status := "Cả lớp đang bình chọn…"
		if state.phase == "help" and not state.get("used", []).is_empty() and int(state.used.back()) == A.FRIEND:
			status = "Đang chờ bạn trả lời…"
		if reveal:
			var correct: bool = state.answer == state.choice
			status = "Đúng · Mốc an toàn!" if correct and number in [5, 10] else ("Đúng!" if correct else ("Hết giờ" if state.choice < 0 else "Sai"))
		elif state.phase == "locked":
			status = "Đã khóa"
		_text(status, slot, &"OnlineSubheading", PAPER)


func _pick(index: int) -> void:
	if state.get("poll", false) or state.get("hint", false):
		if state.get("poll", false):
			_vote = index
		_act(A.VOTE if state.get("poll", false) else A.HINT, index)
		return
	picked = index
	feel.play(GameFeel.Tier.SMALL, Vector2(300, 220))
	_render()


func _command(command: int) -> void:
	match command:
		A.FRIEND:
			_open("friend")  # with no friend seated, the card asks before the NPC answers
		A.STOP:
			_open("stop")
		A.LOCK:
			_act(command, picked)
		_:
			_act(command)


func _confirmation(w: float, h: float) -> void:
	var width := minf(w - 8, 328)
	var origin := Vector2((w - width) / 2, (h - 144) / 2).floor()
	_panel(Rect2(origin, Vector2(width, 144)))
	var title := "Bỏ lượt và rời lớp?"
	var confirm := "Xác nhận"
	var callback := leave_requested.emit
	if _menu == "withdraw":
		title = "Rút khỏi trận này?"
		confirm = "Xác nhận dừng"
		callback = _race_act.bind(A.RACE_LEAVE)
	elif _menu == "stop":
		title = "Dừng và nhận %s điểm?" % ClassRules.points(number - 1)
		callback = _act.bind(A.STOP)
	_text(title, Rect2(origin + Vector2(16, 12), Vector2(width - 32, 30)), &"OnlineSubheading")
	var detail := Rect2(origin + Vector2(16, 42), Vector2(width - 32, 34))
	if _menu == "withdraw":
		_text("Bạn sẽ về sảnh lớp và không thể vào lại trận đang chơi.", detail)
	else:
		_clock = _text("", detail, &"OnlineSubheading", INK)
		_clock_ink = INK
	var action := Rect2(origin + Vector2(16, 84), Vector2((width - 40) / 2, 44))
	_button("Quay lại", action, _open.bind(""))
	action.position.x += action.size.x + 8
	_button(confirm, action, callback, &"OnlinePrimary")


## A card over the dimmed stage: the ladder (narrow), confirmations, boards, review and friends.
func _overlay(w: float, h: float) -> void:
	_buttons.clear()
	var shield := ColorRect.new()
	shield.color = Color(INK, 0.86)
	_put(shield, Rect2(0, 0, w, h))
	if _menu in ["withdraw", "leave", "stop"]:
		_confirmation(w, h)
		return
	var card := Rect2(maxf(4, w / 2 - 220), 4, minf(w - 8, 440), h - 8)
	var mid := card.get_center().x
	if _menu == "ladder":
		_ladder(Rect2(mid - 70, 50, 140, h - 54), false)
		_clock = _text("", Rect2(card.position.x, 4, 90, 44), &"OnlineSubheading", PAPER)
		_button("Quay lại", Rect2(card.end.x - 100, 4, 100, 44), _open.bind(""))
		return
	_panel(card)
	_button("Quay lại", Rect2(card.end.x - 108, 10, 100, 44), _open.bind(""))
	var inner := Rect2(card.position.x + 12, 58, card.size.x - 24, h - 74)
	if _menu == "guide":
		var title := _text("Cách chơi", Rect2(inner.position.x, card.position.y + 12, 160, 32), &"OnlineSubheading")
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		title.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		_text(_guide(), inner, &"OnlineTitle").name = "Guide"
	elif _menu in ["week", "all"]:
		for i in 2:
			var tab := _button(["Tuần này", "Mọi lúc"][i], Rect2(card.position.x + 8 + i * 104, 10, 100, 44), _open.bind(["week", "all"][i]),
					&"OnlineToggle")
			tab.toggle_mode = true
			tab.button_pressed = _menu == ["week", "all"][i]
		if not _board.has(_menu):
			_text("Chưa có dữ liệu", inner, &"OnlineTitle")
			return
		_board_rows(_board[_menu], inner)
	else:
		if _menu == "friend":
			_clock = _text("", Rect2(card.position.x + 8, 10, 90, 44), &"OnlineSubheading", INK)
			_clock_ink = INK
		var review := _menu == "review"
		var items: Array = _last.history if review else state.get("friends", [])
		var pages := items.size() if review else ceili(items.size() / 4.0)
		if pages == 0 and not review:
			_text("Không có bạn nào đang ngồi trong lớp.\nNPC sẽ gợi ý thay, và có thể sai.",
					Rect2(inner.position, Vector2(inner.size.x, 70)), &"OnlineSubheading")
			_button("Hỏi NPC", Rect2(mid - 90, inner.position.y + 84, 180, 48), _act.bind(A.FRIEND, 0), &"OnlinePrimary")
			return
		if pages == 0:
			return
		_page = clampi(_page, 0, pages - 1)
		if review:
			_text(items[_page], Rect2(inner.position, inner.size - Vector2(0, 52)), &"UiSection")
		else:
			for i in range(_page * 4, mini(_page * 4 + 4, items.size())):
				_button(items[i][1], Rect2(inner.position.x + 20, inner.position.y + 47 * (i % 4), inner.size.x - 40, 45),
						_act.bind(A.FRIEND, int(items[i][0])))
		var prev := _button("Trước", Rect2(inner.position.x, h - 60, 100, 45), _move.bind(-1))
		prev.disabled = _page == 0
		_text("%d / %d" % [_page + 1, pages], Rect2(mid - 50, h - 60, 100, 45), &"OnlineTitle")
		var next := _button("Sau", Rect2(inner.end.x - 100, h - 60, 100, 45), _move.bind(1))
		next.disabled = _page >= pages - 1


func _move(delta: int) -> void:
	_page += delta
	_render()


## The rules on one card, with the keys on a keyboard only.
func _guide() -> String:
	var seconds := ClassParams.new().times_ms
	var touch := TouchSettings.is_enabled(settings)
	var named := func(label: String, key: String) -> String: return label if touch else "%s (%s)" % [label, key]
	return "\n".join([
		"15 câu, điểm tăng dần tới 1.000.000.",
		"Câu 1–5: %d giây · Câu 6–10: %d giây · Câu 11–15: %d giây." % [seconds[0] / 1000, seconds[1] / 1000, seconds[2] / 1000],
		"Chạm một đáp án rồi bấm Chốt." if touch else "Chọn đáp án bằng A–D hoặc 1–4, rồi bấm Chốt (Space).",
		"Hết giờ mà chưa chốt thì tính là sai.",
		"Sai thì về mốc an toàn đã vượt: câu 5 hoặc câu 10.",
		"Từ câu 2 có thể %s để giữ số điểm đang có." % named.call("Dừng", "X"),
		"",
		"Ba trợ giúp, mỗi cái dùng một lần:",
		"%s: loại hai đáp án sai." % named.call("50:50", "F"),
		"%s: cả lớp bình chọn, bạn thấy tỉ lệ." % named.call("Hỏi lớp", "P"),
		"%s: một người bạn trong lớp gợi ý riêng." % named.call("Hỏi bạn", "H"),
		"Vắng người thật thì NPC trả lời thay, và có thể sai.",
	])


## A leaderboard as a table: rank, name, score and lifelines used, the player's own row on gold.
func _board_rows(data: Dictionary, inner: Rect2) -> void:
	var columns := [0.0, 44.0, inner.size.x - 190, inner.size.x - 80, inner.size.x]
	var heads := ["Hạng", "Tên", "Điểm", "Trợ giúp"]
	for c in 4:
		var head := _text(heads[c], Rect2(inner.position.x + columns[c], inner.position.y, columns[c + 1] - columns[c], 16), &"OnlineMeta")
		if c == 1:
			head.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var y := inner.position.y + 18
	var own := int(data.own.rank)
	for row: Dictionary in data.top:
		if y + 18 > inner.end.y - 40:
			break
		if own > 0 and int(row.rank) == own:
			_fill(Rect2(inner.position.x, y, inner.size.x, 17), GOLD).name = "OwnRow"
		var cells := ["#%d" % row.rank, str(row.name), ClassRules.dotted(int(row.score)), str(int(row.helps))]
		for c in 4:
			var cell := _text(cells[c], Rect2(inner.position.x + columns[c], y, columns[c + 1] - columns[c], 17), &"OnlineTitle")
			if c == 1:
				cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		y += 18
	if data.top.is_empty():
		_text("Chưa ai lên bảng. Em mở hàng nhé!", Rect2(inner.position.x, y, inner.size.x, 36), &"OnlineTitle")
	_text("Hạng của bạn: %s" % (str(own) if own else "chưa có"), Rect2(inner.position.x, inner.end.y - 38, inner.size.x, 18), &"OnlineTitle")
	if _menu == "week":
		_text("Dẫn đầu tuần sẽ mang danh hiệu Thủ khoa Ghế nóng ở tuần sau.", Rect2(inner.position.x, inner.end.y - 20, inner.size.x, 18),
				&"OnlineMeta")
