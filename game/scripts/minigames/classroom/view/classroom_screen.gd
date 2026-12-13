class_name ClassroomScreen
extends Control
## The local selection is provisional. Only a server snapshot can lock or reveal it.
signal leave_requested
signal action(run: int, number: int, command: int, value: int)
signal resumed
signal practice_tick(now: int)

const A := ClassRules.Action
const MC: TeacherLines = preload("res://data/minigames/classroom/teacher_lines.tres")
const LECTURER: NPCDefinition = preload("res://data/npcs/npc_lecturer_bien.tres")
const DOLL := preload("res://scenes/characters/paperdoll.tscn")
const INK := Color("222034")
const PAPER := Color("eee5cf")
const GOLD := Color("e5ac69")
const BLUE := Color("35566b")
const GREEN := Color("365b3d")
const RED := Color("914b4b")
const DIM := Color("3f3f55")
var settings: LocalSettings
var practice: bool = false
var state: Dictionary = {}
var number: int = 0
var picked: int = -1
var feel := GameFeel.new()
var audio := ClassroomAudio.new()
var _body := Control.new()
var _board: Dictionary = {}
var _last: Dictionary = {}
var _menu: String = ""
var _end: int = 0
var _clock: Label
var _tiles: Array[Button] = []
var _buttons: Dictionary = {}
var _last_frame: int = 0
var _pulse: int = 0
var _bar: ColorRect
var _duration: int = 1
var _page: int = 0


static func reduced_motion(stored: LocalSettings) -> bool:
	return stored != null and bool(stored.value(SettingsPage.SECTION, SettingsPage.FOOTBALL_REDUCED, false))


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_body)
	add_child(audio)
	add_child(feel)
	feel.reduced_motion = reduced_motion(settings)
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
	if is_instance_valid(_clock):
		var ms := maxi(0, _end - now)
		var seconds := ceili(ms / 1000.0)
		var time_text := "%02d s" % seconds
		if _clock.text != time_text:
			_clock.text = time_text
			_clock.add_theme_color_override("font_color", GOLD if ms <= 3000 else PAPER)
		if is_instance_valid(_bar):
			_bar.size.x = floorf(_bar.get_parent_control().size.x * clampf(float(ms) / _duration, 0, 1))
			_bar.color = Color("c46c56") if ms <= 3000 else GOLD
		audio.follow_countdown(ms)
		if state.phase == "question" and ms > 3000 and now > _pulse:
			_pulse = now + 1600 - number * 60
			audio.play(&"pulse", 0.84 + number * 0.025)


func show_board(data: Dictionary) -> void:
	_board = data
	if _menu in ["week", "all", "grades"]:
		_render()


func show_state(data: Dictionary) -> void:
	var changed: bool = data.phase != state.get("phase") or data.run != state.get("run") or data.number != number
	state = data
	number = int(data.number)
	_end = Time.get_ticks_msec() + int(data.ms)
	if data.phase == "question":
		_duration = maxi(1, int(data.get("total_ms", data.ms)))
	elif changed:
		_duration = maxi(1, int(data.ms))
	if changed:
		picked = -1
		if not (state.phase == "lobby" and _menu in ["week","all","grades","review"]):
			_menu = ""
		audio.stop_countdown()
		match data.phase:
			"intro":
				feel.stop()
				feel.miss()
				audio.play(&"projector")
			"question":
				_pulse = Time.get_ticks_msec() + 1000
				audio.start_countdown(int(data.ms))
			"locked":
				audio.play(&"lock")
			"reveal":
				if data.answer == data.choice:
					var hit := feel.play(GameFeel.Tier.MEDIUM, Vector2(300, 140), ClassRules.LADDER[number],
							{"shake": false, "hit_stop": false, "sound": false})
					audio.play(&"ting", float(hit.pitch))
					if number in [5, 10]:
						audio.play(&"safe")
				else:
					feel.miss()
					audio.play(&"bup")
			"result":
				_last = data.result
				if int(_last.step) == 15:
					audio.play(&"applause")
					feel.play(GameFeel.Tier.BIG, Vector2(320, 155), 0, {"title": "1.000.000 ĐIỂM", "line": data.who})
	if state.hidden.has(picked):
		picked = -1
	_render()


func _act(command: int, value: int = -1) -> void:
	_menu = ""
	action.emit(int(state.run), number, command, value)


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


func _box(rect: Rect2, color: Color) -> void:
	var block := ColorRect.new()
	block.color = color
	block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_put(block, rect)


func _text(line: String, rect: Rect2, size_px: int = 11, color: Color = PAPER) -> Label:
	var label := Label.new()
	label.text = line
	label.add_theme_font_size_override("font_size", size_px)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_put(label, rect)
	return label


func _button(title: String, rect: Rect2, callback: Callable, color: Color = BLUE, key: String = "") -> Button:
	var button := Button.new()
	button.text = title
	button.focus_mode = Control.FOCUS_NONE
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.add_theme_font_size_override("font_size", 11)
	for mode: String in ["normal", "hover", "pressed", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = color.lightened(0.09) if mode == "hover" else color
		style.border_color = GOLD if mode in ["hover", "pressed"] else INK
		style.set_border_width_all(2)
		if mode == "disabled" and color == DIM:
			style.bg_color = INK
			style.border_color = DIM
		style.border_width_bottom = 4 if mode != "pressed" else 1
		button.add_theme_stylebox_override(mode, style)
		button.add_theme_color_override("font_" + ("" if mode == "normal" else mode + "_") + "color", INK if color in [PAPER, GOLD] else PAPER)
	if key.begins_with("cl_answer_"):
		button.set_meta(&"custom_press_sound", true)
	if color == DIM:
		button.add_theme_color_override("font_disabled_color", Color("c7c7b3"))
	button.pressed.connect(callback)
	if key != "":
		_buttons[key] = button
	_put(button, rect)
	return button


func _render() -> void:
	_clock = null
	_bar = null
	_tiles.clear()
	_buttons.clear()
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	var w := _body.size.x
	var h := _body.size.y
	if state.is_empty():
		_text("Đang nhận ghế…", Rect2(0, 0, w, h))
		return
	var playing: bool = state.phase in ["question", "locked", "reveal", "help"]
	var width := w - 116 if w >= 590 else w
	_box(Rect2(0, 0, width, 46), INK)
	if width < w or not playing:
		_text("GHẾ NÓNG   /   UITERS" if not practice else "LUYỆN TẬP   /   Không lưu", Rect2(4, 0, 177, 46), 13, GOLD)
	_text("%s   •   %02d / 15" % [state.who, number] if number else "Lớp CLC · Tòa C", Rect2(181, 0, width - 334, 46))
	_button("Rời lớp", Rect2(width - 80, 1, 78, 44), _open.bind("leave") if state.mine and state.phase != "result" else leave_requested.emit, DIM)
	if playing or (state.phase == "lobby" and not state.queue.is_empty()):
		_clock = _text("", Rect2(width - 152, 0, 72, 46), 16)
	if width < w:
		_ladder(width, h)
	var face := &"thinking" if state.phase == "locked" else &"default"
	if state.phase == "result" or (state.phase == "reveal" and state.answer == state.choice):
		face = &"happy"
	_box(Rect2(0, 46, width, 42), PAPER)
	var portrait := TextureRect.new()
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture = LECTURER.portraits[face]
	_put(portrait, Rect2(4, 47, 40, 40))
	var speech: String = MC.confirm if picked >= 0 else str(state.line)
	if speech == "":
		speech = "15 câu • Mốc an toàn 5 và 10 • Mỗi trợ giúp dùng một lần."
	_text("%s: %s" % [MC.speaker, speech], Rect2(46, 46, width - 48, 42), 11, INK)
	if width == w and playing:
		_button("Tháp · Câu %d / 15" % number, Rect2(2,1,176,44), _open.bind("ladder"), DIM)
	if playing:
		_question(width, h)
	else:
		_stage(width, h)
	if _menu != "":
		_overlay(w, h)


func _ladder(x: float, h: float) -> void:
	var row := floorf(h / 15.0)
	_box(Rect2(x, 0, 116, h), INK)
	for i in range(1, 16):
		var r := Rect2(x + 3, (15 - i) * row, 110, row)
		var safe := i in [5, 10, 15]
		var active: bool = i == number if state.phase != "result" else i == state.result.step or state.result.step == 15
		_box(r.grow(-1), GOLD if active else (GREEN if safe else DIM))
		var ink := INK if active else PAPER
		_text("%02d" % i, Rect2(r.position, Vector2(28, row)), 10, ink)
		_text(ClassRules.points(i), Rect2(r.position + Vector2(28, 0), Vector2(77, row)), 12 if safe else 11, ink)
		if safe or active:
			_box(Rect2(r.position + Vector2(26, row / 2 - 2), Vector2(4,4)), ink)


func _stage(w: float, h: float) -> void:
	var mid := w / 2
	if state.phase == "lobby":
		_box(Rect2(0, h - 148, w, 148), INK)
		_text("Hàng chờ   •   " + (", ".join(state.queue) if not state.queue.is_empty() else "Ghế nóng đang trống"), Rect2(6, h - 146, w - 12, 44))
		_queue_button(Rect2(4, h - 100, w - 8, 46))
		if not practice:
			_button("BXH tuần", Rect2(4, h - 51, mid - 6, 46), _open.bind("week"))
		if not _last.is_empty():
			_button("Xem lại", Rect2(mid, h - 51, mid - 4, 46), _open.bind("review"))
		return
	_box(Rect2(0, h - 112, w, 112), INK)
	var doll := DOLL.instantiate() as Paperdoll
	doll.name = "Contestant"
	doll.look = AvatarLook.from_json(state.look, doll.catalog)
	doll.raising_hand = state.phase == "result" and state.result.step == 15
	doll.scale = Vector2.ONE * 3
	doll.position = Vector2(mid, h - 139)
	_body.add_child(doll)
	var title: String = state.who
	if state.phase == "result":
		title += "  •  %s  •  %s điểm" % [_last.reason, ClassRules.points(int(_last.step))]
		if state.mine and not practice:
			title += "\n" + ("+%d ĐRL  ·  Kỷ lục %d  ·  Hạng tuần %d" % [_last.drl, _last.best, _last.week_rank] if _last.get("saved", false) else "Không lưu điểm")
		_button("Xem lại", Rect2(4, h - 50, mid - 6, 46), _open.bind("review"))
		if not practice:
			_button("Xếp hạng", Rect2(mid, h - 50, mid - 4, 46), _open.bind("week"))
	_text(title, Rect2(4, h - 112, w - 8, 60), 14, GOLD)


func _queue_button(rect: Rect2) -> void:
	if state.phase == "lobby" and (state.queue.is_empty() or state.position == 0):
		_button("Bắt đầu luyện tập" if practice else "Vào ghế nóng", rect, _act.bind(A.JOIN), GOLD, "cl_lock")
	elif state.position >= 0:
		_button("Rời hàng chờ  ·  #%d" % (state.position + 1), rect, _act.bind(A.UNQUEUE))
	else:
		_button("Đăng ký ghế nóng", rect, _act.bind(A.JOIN), GREEN)


func _question(w: float, h: float) -> void:
	var reveal: bool = state.phase == "reveal"
	var choosing: bool = state.mine and state.phase == "question"
	var clip: Dictionary = state.screen if state.screen.has("clip") else {}
	var y := h - 146
	_box(Rect2(0, 88, w, h - 88), INK)
	_box(Rect2(4, 92, w - 8, y - 95), Color("987051"))
	_box(Rect2(6, 94, w - 12, y - 99), DIM)
	_box(Rect2(8, 95, w - 16, 2), Color("674c3b"))
	for x: float in [9.0, w - 12.0]:
		for top: float in [98.0, y - 11.0]:
			_box(Rect2(x, top, 3, 3), GOLD)
	if state.phase in ["question","help"]:
		var track := ColorRect.new()
		track.color = DIM
		_put(track, Rect2(4, 87, w - 8, 3))
		_bar = ColorRect.new()
		_bar.size = track.size
		track.add_child(_bar)
	var cw := w - 36 if clip.is_empty() else w * 0.51
	_text(state.text, Rect2(18, 98, cw, y - 123), 12 if str(state.text).length() > 65 else 14)
	if not clip.is_empty():
		var view := ProjectorView.new()
		view.reduced = feel.reduced_motion
		_put(view, Rect2(cw + 20, 98, w - cw - 36, y - 125))
		view.play(clip.clip, int(clip.beat))
	var info: String = state.get("advice", "")
	if reveal:
		info = state.why
	elif state.get("hint", false):
		info = "Bạn được hỏi · Chọn một gợi ý riêng"
	elif state.get("poll", false):
		info = "Bình chọn · Chạm một đáp án"
	elif info == "":
		info = "Đang chờ trợ giúp…" if state.phase == "help" else "Đang chơi · %s điểm" % ClassRules.points(number)
	_text(info, Rect2(6, y - 28, w - 12, 25), 10, GOLD)
	for i in 4:
		var color := BLUE
		var mark := ""
		var hidden: bool = state.hidden.has(i)
		if reveal and state.answer == i:
			color = GREEN
			mark = "Đúng · "
		elif reveal and state.choice == i:
			color = RED
			mark = "Sai · "
		elif picked == i or state.get("choice", -1) == i:
			color = GOLD
			mark = "Chọn · "
		var tile := _button(mark + "ABCD"[i] + "   " + (str(state.choices[i]) if not hidden else "—"),
				Rect2(2 + (i % 2) * w / 2, y + (i / 2) * 48, w / 2 - 4, 46), _pick.bind(i),
				DIM if hidden else color, "cl_answer_%d" % (i + 1))
		tile.disabled = hidden or not (choosing or state.get("poll", false) or state.get("hint", false))
		_tiles.append(tile)
		if state.get("distribution", []).size() == 4:
			var percent := int(state.distribution[i])
			_box(Rect2(tile.position + Vector2(3, 39), Vector2(floorf((tile.size.x - 6) * percent / 100.0), 3)), GOLD)
		if color == GOLD and state.phase == "locked" and not feel.reduced_motion:
			tile.modulate = Color(1, 0.72, 0.42)
			tile.create_tween().tween_property(tile, "modulate", Color.WHITE, 0.8)
	if choosing:
		var commands := [A.HALF, A.POLL, A.FRIEND, A.STOP, A.LOCK]
		var labels := ["50:50 · F", "Hỏi lớp · P", "Hỏi bạn · H", "Dừng · X", "Chốt · Space"]
		var keys := ["cl_half", "cl_poll", "cl_friend", "cl_stop", "cl_lock"]
		for i in 5:
			var disabled: bool = state.used.has(commands[i]) or (i == 3 and number <= 1) or (i == 4 and picked < 0)
			var button := _button(labels[i].get_slice(" · ", 0) + " · Hết" if state.used.has(commands[i]) else labels[i],
					Rect2(2 + i * w / 5, h - 49, w / 5 - 4, 46), _command.bind(commands[i]), DIM if disabled else (GOLD if i == 4 else BLUE), keys[i])
			button.disabled = disabled
	elif state.get("hint", false):
		_button("Từ chối", Rect2(4, h - 49, w - 8, 46), _act.bind(A.HINT, -1))
	elif not state.mine:
		_queue_button(Rect2(4, h - 49, w - 8, 46))
	else:
		var status := "Đang chờ cả lớp…"
		if reveal:
			status = "Đúng · Mốc an toàn!" if state.answer == state.choice and number in [5,10] else ("Đúng!" if state.answer == state.choice else "Hết giờ" if state.choice < 0 else "Sai")
		elif state.phase == "locked":
			status = "Đã khóa"
		_text(status, Rect2(0, h - 49, w, 46), 12, GOLD)


func _pick(index: int) -> void:
	if state.get("poll", false) or state.get("hint", false):
		_act(A.VOTE if state.get("poll", false) else A.HINT, index)
		return
	picked = index
	feel.play(GameFeel.Tier.SMALL, Vector2(300, 220))
	_render()


func _command(command: int) -> void:
	match command:
		A.FRIEND:
			if state.friends.is_empty():
				_act(command, 0)
			else:
				_open("friend")
		A.STOP:
			_open("stop")
		A.LOCK:
			_act(command, picked)
		_:
			_act(command)


func _overlay(w: float, h: float) -> void:
	_buttons.clear()
	var shield := ColorRect.new()
	shield.color = INK
	_put(shield, Rect2(0, 0, w, h))
	var mid := w / 2
	_button("Quay lại", Rect2(w - 104, 3, 100, 44), _open.bind(""))
	if _menu == "ladder":
		_ladder(mid - 58, h)
		_clock = _text("", Rect2(6, 5, 86, 40), 14)
	elif _menu in ["leave", "stop"]:
		var stop := _menu == "stop"
		_clock = _text("", Rect2(4, 4, 90, 40), 14)
		_text("Dừng và nhận %s điểm?" % ClassRules.points(number - 1) if stop else "Bỏ lượt và rời lớp?", Rect2(8, 70, w - 16, 70), 18)
		_button("Xác nhận", Rect2(mid - 90, 150, 180, 48), _act.bind(A.STOP) if stop else leave_requested.emit, RED)
	elif _menu in ["week", "all", "grades"]:
		for i in 3:
			_button(["Tuần này", "Mọi lúc", "Sổ cũ"][i], Rect2(i * 115 + 4, 3, 112, 44), _open.bind(["week", "all", "grades"][i]))
		var lines: Array[String] = []
		if _menu == "grades":
			lines.assign(_board.get("grades", []))
		elif _board.has(_menu):
			var data: Dictionary = _board[_menu]
			for row: Dictionary in data.top:
				lines.append("#%d   %s    %d điểm   ·   %d trợ giúp" % [row.rank, row.name, row.score, row.helps])
			lines.append("Hạng của bạn   %s" % (str(data.own.rank) if data.own.rank else "—"))
		_text("\n".join(lines) if lines else "Chưa có dữ liệu", Rect2(10, 50, w - 20, h - 56), 14)
	else:
		if _menu == "friend":
			_clock = _text("", Rect2(4, 4, 90, 40), 14)
		var review := _menu == "review"
		var items: Array = _last.history if review else state.friends
		var pages := items.size() if review else ceili(items.size() / 4.0)
		if pages == 0:
			return
		_page = clampi(_page, 0, pages - 1)
		if review:
			_text(items[_page], Rect2(16, 55, w - 32, h - 120), 14)
		else:
			for i in range(_page * 4, mini(_page * 4 + 4, items.size())):
				_button(items[i][1], Rect2(30, 51 + 47 * (i % 4), w - 60, 45), _act.bind(A.FRIEND, int(items[i][0])))
		_button("Trước", Rect2(10, h - 50, 100, 45), _move.bind(-1))
		_text("%d / %d" % [_page + 1, pages], Rect2(mid - 50, h - 50, 100, 45))
		_button("Sau", Rect2(w - 110, h - 50, 100, 45), _move.bind(1))


func _move(delta: int) -> void:
	_page += delta
	_render()
