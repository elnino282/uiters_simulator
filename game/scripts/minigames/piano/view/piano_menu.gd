class_name PianoMenu
extends Control
## 20 · Chọn bài piano (G7, Figma 97:118, half scale): the songs with their length and the player's best
## letter (the list scrolls), the difficulty (Dễ / Thường / Khó), Đàn dạo (free play) and Giữ nhịp (the chosen song's tune, timing only;
## only for a song with phrases), Song tấu (a duet, online; Vào song tấu while someone waits), none scored, Hộp thư (melodies from friends, online), then Chơi, Hiệu chỉnh độ trễ and Rời đàn;
## on the right where the chosen song is from and its leaderboard at the chosen difficulty. Up and Down pick a song, Left and Right the difficulty, Enter plays, Esc leaves.
## A view only: PianoWiring listens to its signals.

signal play_requested(song_id: StringName, difficulty: StringName)
## Đàn dạo: free play over a loop.
signal jam_requested
## Giữ nhịp on the chosen song (it has phrases).
signal rhythm_requested(song_id: StringName)
## Song tấu: open a duet of the chosen song, or join the one waiting.
signal duet_requested(song_id: StringName, difficulty: StringName)
## Hộp thư: the melodies friends sent.
signal mail_requested
## Another song or difficulty is shown (the wiring asks the server for its leaderboard).
signal selection_changed(song_id: StringName, difficulty: StringName)
signal offset_changed(offset_ms: int)
signal back_requested

const DUET_OPEN := "Song tấu"
const DUET_JOIN := "Vào song tấu"
const MAIL := "Hộp thư"
const MAIL_FORMAT := "Hộp thư (%d)"
const NO_LETTER := "–"
const LENGTH_FORMAT := "%d:%02d"
const OFFSET_FORMAT := "Độ trễ %+d ms"
const ROW_HEIGHT := 36.0
## How much wider the title is than the composer; a longer text ends in "…".
const TITLE_SHARE := 1.6

var charts: Array[PianoChart] = []
var online: bool = false
var offset_ms: int = 0
var settings: LocalSettings
## Board key → the best letter known (the session's plays and the server's answers).
var _letters: Dictionary[String, String] = {}
var _rows: Array[Button] = []
var _letter_labels: Array[Label] = []
var _song_index: int = 0
## Someone in the level waits for a partner.
var _duet_offer: bool = false
var _touch_enabled: bool = false
var _last_tapped_row: int = -1
var _last_tap_ms: int = 0

@onready var _board: PianoBoard = %Board
@onready var _calibration: PianoCalibration = %Calibration
@onready var _difficulty_buttons: Array[Button] = [%Easy, %Normal, %Hard]


func _ready() -> void:
	var group := ButtonGroup.new()
	for button in _difficulty_buttons:
		button.button_group = group
		button.toggled.connect(func(on: bool) -> void:
			if on:
				_selection_changed())
	(%Scroll as ScrollContainer).scroll_started.connect(func() -> void: _last_tapped_row = -1)  # two swipes are not a double tap
	(%Play as Button).pressed.connect(_play)
	(%Jam as Button).pressed.connect(jam_requested.emit)
	(%Rhythm as Button).pressed.connect(func() -> void: rhythm_requested.emit(song_id()))
	(%Duet as Button).pressed.connect(func() -> void: duet_requested.emit(song_id(), difficulty()))
	(%Mail as Button).pressed.connect(mail_requested.emit)
	(%Back as Button).pressed.connect(back_requested.emit)
	var touch_close := get_node_or_null("%TouchClose") as Button
	if touch_close != null:
		touch_close.pressed.connect(back_requested.emit)
	(%Calibrate as Button).pressed.connect(func() -> void: _calibration.open(offset_ms))
	_calibration.saved.connect(func(value: int) -> void:
		_show_offset(value)
		offset_changed.emit(value)
		_calibration.close()
		focus_default())
	_calibration.cancelled.connect(func() -> void:
		_calibration.close()
		focus_default())
	MobilePlatform.bind_viewport_safe_area(self, _apply_viewport_safe_area)
	_apply_viewport_safe_area()


func apply_safe_area(insets: Dictionary) -> void:
	MobilePlatform.apply_anchored_safe_area(get_node_or_null("%TouchClose") as Control, insets, -1, 1)


func _apply_viewport_safe_area() -> void:
	apply_safe_area(MobilePlatform.viewport_safe_insets(self))


## Hides PC key hints and reveals the top-right 44x44 Close button on touch screens (Figma A23).
func set_touch_enabled(on: bool) -> void:
	_touch_enabled = on
	var hints := get_node_or_null("Card/Rows/Hints") as Control
	if hints != null:
		hints.visible = not on
	var touch_close := get_node_or_null("%TouchClose") as Button
	if touch_close != null:
		touch_close.visible = on
	if _calibration != null and _calibration.has_method(&"set_touch_enabled"):
		_calibration.set_touch_enabled(on)


## Fills the list; `is_online` decides whether the leaderboard waits for the server.
func setup(songs: Array[PianoChart], current_offset: int, is_online: bool) -> void:
	charts = songs
	online = is_online
	_show_offset(current_offset)
	var songs_box := %Songs as VBoxContainer
	for child in songs_box.get_children():
		songs_box.remove_child(child)
		child.queue_free()
	_rows.clear()
	_letter_labels.clear()
	var group := ButtonGroup.new()
	for index in songs.size():
		var row := _song_row(songs[index])
		row.button_group = group
		row.focus_entered.connect(_select_song.bind(index))
		row.gui_input.connect(_on_song_row_gui_input.bind(index))
		songs_box.add_child(row)
		_rows.append(row)
	_select_song(0)


func _on_song_row_gui_input(event: InputEvent, index: int) -> void:
	if not _touch_enabled or event.device == InputEvent.DEVICE_ID_EMULATION:  # a tap also comes as an emulated click
		return
	var tapped := event is InputEventScreenTouch and event.is_pressed()
	var clicked := event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and event.is_pressed()
	if not tapped and not clicked:
		return
	var now := Time.get_ticks_msec()
	if _last_tapped_row == index and now - _last_tap_ms <= 650:
		_last_tapped_row = -1
		_select_song(index)
		_play()
	else:
		_last_tapped_row = index
		_last_tap_ms = now
		_select_song(index)


## Someone in the level waits for a Song tấu partner, or no longer does.
func show_duet_offer(on: bool) -> void:
	_duet_offer = on
	_refresh_duet()


## `unheard` melodies wait in the mailbox.
func show_mail(unheard: int) -> void:
	var button := %Mail as Button
	button.text = MAIL if unheard == 0 else MAIL_FORMAT % unheard
	button.theme_type_variation = &"OnlineButton" if unheard == 0 else &"OnlinePrimary"
	button.disabled = not online


func _refresh_duet() -> void:
	var button := %Duet as Button
	button.text = DUET_JOIN if _duet_offer else DUET_OPEN
	button.theme_type_variation = &"OnlinePrimary" if _duet_offer else &"OnlineButton"
	button.disabled = not online or not (_duet_offer or (not charts.is_empty() and PianoDuet.can_share(charts[_song_index])))


func focus_default() -> void:
	if not _rows.is_empty():
		_rows[_song_index].grab_focus()


func song_id() -> StringName:
	return charts[_song_index].song_id


func difficulty() -> StringName:
	for index in _difficulty_buttons.size():
		if _difficulty_buttons[index].button_pressed:
			return PianoChart.DIFFICULTIES[index]
	return PianoChart.DIFFICULTIES[1]


func difficulty_name() -> String:
	return PianoScreen.DIFFICULTY_NAMES[difficulty()]


## Remembers a best letter and shows it if its song and difficulty are on screen.
func show_letter(board_key: String, letter: String) -> void:
	_letters[board_key] = letter
	_refresh_letters()


## The server's leaderboard for `board_key`; ignored when another song or difficulty is on screen now.
func show_board(board_key: String, board: Dictionary) -> void:
	if board_key == PianoChart.board_key(song_id(), difficulty()):
		_board.show_board(board)


func board() -> PianoBoard:
	return _board


func is_calibrating() -> bool:
	return _calibration.visible


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		TouchSettings.note_touch_event(event)
		if settings != null:
			set_touch_enabled(TouchSettings.is_enabled(settings))
	if not is_visible_in_tree() or event.is_echo() or _calibration.visible:
		return
	if event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		back_requested.emit()
		return
	var focused := get_viewport().gui_get_focus_owner()
	if not focused in _rows:
		return
	if event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		_play()
	elif event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_right"):
		get_viewport().set_input_as_handled()
		var step := -1 if event.is_action_pressed(&"ui_left") else 1
		var index := clampi(PianoChart.DIFFICULTIES.find(difficulty()) + step, 0, _difficulty_buttons.size() - 1)
		_difficulty_buttons[index].button_pressed = true


func _play() -> void:
	play_requested.emit(song_id(), difficulty())


func _select_song(index: int) -> void:
	_song_index = index
	_rows[index].button_pressed = true
	_selection_changed()


func _selection_changed() -> void:
	if charts.is_empty():
		return
	_board.show_song(charts[_song_index].title, difficulty_name(), online)
	_board.show_source(charts[_song_index].credit)
	(%Rhythm as Button).disabled = charts[_song_index].phrases.is_empty()
	_refresh_duet()
	_refresh_letters()
	selection_changed.emit(song_id(), difficulty())


func _refresh_letters() -> void:
	for index in _letter_labels.size():
		_letter_labels[index].text = _letters.get(PianoChart.board_key(charts[index].song_id, difficulty()), NO_LETTER)


func _show_offset(value: int) -> void:
	offset_ms = value
	(%OffsetLabel as Label).text = OFFSET_FORMAT % value


## One song line: the title and the composer, the length, and the best letter in a box.
func _song_row(chart: PianoChart) -> Button:
	var row := Button.new()
	row.toggle_mode = true
	row.theme_type_variation = &"OnlineToggle"
	row.custom_minimum_size = Vector2(0, ROW_HEIGHT)
	row.mouse_filter = MOUSE_FILTER_PASS  # a swipe on the line scrolls the list
	var line := HBoxContainer.new()
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 6)
	row.add_child(line)
	var title := Label.new()
	title.text = chart.title
	title.theme_type_variation = &"OnlineTitle"
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.size_flags_stretch_ratio = TITLE_SHARE
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.add_child(title)
	var composer := Label.new()
	composer.text = chart.composer
	composer.theme_type_variation = &"OnlineMeta"
	composer.size_flags_horizontal = SIZE_EXPAND_FILL
	composer.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.add_child(composer)
	var length := Label.new()
	length.text = LENGTH_FORMAT % [chart.duration_ms / 60000, chart.duration_ms / 1000 % 60]
	line.add_child(length)
	var letter := Label.new()
	letter.text = NO_LETTER
	letter.theme_type_variation = &"OnlineTitle"
	letter.custom_minimum_size = Vector2(44, 0)
	letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.add_child(letter)
	_letter_labels.append(letter)
	return row
