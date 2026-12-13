class_name PianoMenu
extends Control
## 20 · Chọn bài piano (G7). Left, the songs (PianoLibrary): the title and composer, the length and the player's best
## letter at the chosen difficulty; a field finds songs by title or composer without their marks, Yêu thích keeps the
## favourites only and Xếp orders them. Right, the chosen song: Yêu thích (the heart), Nghe thử (PianoPreview), the
## difficulty, Chơi (for the score), Chơi cùng bạn (Song tấu, online; Vào chơi cùng while someone waits), its leaderboard
## and where it is from. Above, Rời đàn and Đàn tự do (PianoJam, with the melodies friends sent; their count shows here).
## Up, Down, Page and Home/End pick a song, Left and Right the difficulty, Enter plays, a letter starts a search, Tab
## goes to the chosen song's buttons; Esc empties the search, then leaves.
## A view only: PianoWiring listens to its signals.

signal play_requested(song_id: StringName, difficulty: StringName)
## Đàn tự do: free play over a loop.
signal jam_requested
## Song tấu: open a duet of the chosen song, or join the one waiting.
signal duet_requested(song_id: StringName, difficulty: StringName)
## Another song or difficulty is shown (the wiring asks the server for its leaderboard).
signal selection_changed(song_id: StringName, difficulty: StringName)
signal back_requested

const DUET_OPEN := "Chơi cùng bạn"
const DUET_JOIN := "Vào chơi cùng"
const JAM := "Đàn tự do"
## With the melodies not heard yet.
const JAM_FORMAT := "Đàn tự do (%d)"
const LISTEN := "Nghe thử"
const LISTENING := "Dừng"
const ORDER_NAMES: Dictionary[PianoLibrary.Order, String] = {
	PianoLibrary.Order.DEFAULT: "Xếp: Mặc định",
	PianoLibrary.Order.NEWEST: "Xếp: Mới thêm",
	PianoLibrary.Order.TITLE: "Xếp: Tên A–Z",
}
const NO_MATCH := "Không có bài nào khớp."
const NO_FAVOURITE := "Chưa có bài yêu thích. Bấm hình tim ở bên phải để lưu."
const NO_LETTER := "–"
const LENGTH_FORMAT := "%d:%02d"
## The length and the notes to hit, then the best letter when there is one.
const META_FORMAT := "%s · %d nốt"
const META_LETTER_FORMAT := " · Hạng %s"
const ROW_HEIGHT := 32.0
const TOUCH_ROW_HEIGHT := 44.0
const PAGE := 6

var charts: Array[PianoChart] = []
var online: bool = false
var settings: LocalSettings
var library := PianoLibrary.new()
## One line for each of `charts`, in its order (the list shows them in the order of `_shown`).
var _rows: Array[SongRow] = []
## The indexes of the songs listed now, in the list's order.
var _shown: PackedInt32Array = []
## The chosen song, or -1 before setup().
var _song_index: int = -1
## Someone in the level waits for a partner.
var _duet_offer: bool = false
var _touch_enabled: bool = false
var _last_tapped_row: int = -1
var _last_tap_ms: int = 0
var _compose_bar: TouchComposeBar

@onready var _board: PianoBoard = %Board
@onready var _difficulty_buttons: Array[Button] = [%Easy, %Normal, %Hard]
@onready var _scroll: ScrollContainer = %Scroll
@onready var _songs: VBoxContainer = %Songs
@onready var _search: LineEdit = %Search
@onready var _heart: Button = %Heart
@onready var _preview: PianoPreview = %Preview


## One song line: the title over the composer, the heart of a favourite, the length and the best letter.
class SongRow:
	extends Button
	var composer := Label.new()
	var heart := Control.new()
	var letter := Label.new()

	func _init(chart: PianoChart) -> void:
		toggle_mode = true
		theme_type_variation = &"SongRow"
		mouse_filter = MOUSE_FILTER_PASS  # a swipe on the line scrolls the list
		var line := HBoxContainer.new()
		line.theme_type_variation = &"UiHStackLoose"
		line.mouse_filter = MOUSE_FILTER_IGNORE
		line.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		line.offset_left = 6
		line.offset_right = -4
		add_child(line)
		var names := VBoxContainer.new()
		names.alignment = BoxContainer.ALIGNMENT_CENTER
		names.mouse_filter = MOUSE_FILTER_IGNORE
		names.size_flags_horizontal = SIZE_EXPAND_FILL
		names.add_theme_constant_override(&"separation", -3)
		line.add_child(names)
		var title := Label.new()
		title.text = chart.title
		title.theme_type_variation = &"UiInkLabel"
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		names.add_child(title)
		composer.text = PianoLibrary.composer_of(chart)
		composer.visible = not composer.text.is_empty()
		composer.theme_type_variation = &"OnlineMeta"
		composer.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		names.add_child(composer)
		heart.custom_minimum_size = UiMarks.HEART_SIZE
		heart.size_flags_vertical = SIZE_SHRINK_CENTER
		heart.mouse_filter = MOUSE_FILTER_IGNORE
		heart.draw.connect(func() -> void: UiMarks.draw_heart(heart, Vector2.ZERO, true))
		line.add_child(heart)
		var length := Label.new()
		length.text = PianoMenu.length_text(chart)
		length.custom_minimum_size = Vector2(26, 0)
		length.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(length)
		letter.theme_type_variation = &"UiInkLabel"
		letter.custom_minimum_size = Vector2(16, 0)
		letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.add_child(letter)
		for part: Label in [title, composer, length, letter]:
			part.mouse_filter = MOUSE_FILTER_IGNORE
		# The brown of small text only reads on paper (UI_STYLE §2).
		toggled.connect(func(on: bool) -> void: composer.theme_type_variation = &"SongInk" if on else &"OnlineMeta")


func _ready() -> void:
	var group := ButtonGroup.new()
	for button in _difficulty_buttons:
		button.button_group = group
		button.toggled.connect(func(on: bool) -> void:
			if on:
				_selection_changed())
	_scroll.get_v_scroll_bar().theme_type_variation = &"SongScrollBar"
	_scroll.scroll_started.connect(func() -> void: _last_tapped_row = -1)  # two swipes are not a double tap
	_search.text_changed.connect(func(_text: String) -> void: _refresh_list())
	_search.text_submitted.connect(func(_text: String) -> void: focus_default())
	_compose_bar = TouchUi.ensure_compose_bar(self)
	_compose_bar.bind_field(_search, {"action_text": "Tìm"})
	(%Clear as Button).pressed.connect(_clear_search)
	(%FavouritesOnly as Button).toggled.connect(func(_on: bool) -> void: _refresh_list())
	(%Order as Button).pressed.connect(_next_order)
	_heart.toggled.connect(_on_heart_toggled)
	_heart.draw.connect(func() -> void:
		UiMarks.draw_heart(_heart, ((_heart.size - UiMarks.HEART_SIZE) / 2.0).floor(), _heart.button_pressed))
	(%Listen as Button).pressed.connect(_toggle_preview)
	_preview.changed.connect(func() -> void: (%Listen as Button).text = LISTENING if _preview.is_playing() else LISTEN)
	(%Play as Button).pressed.connect(_play)
	(%Jam as Button).pressed.connect(jam_requested.emit)
	(%Duet as Button).pressed.connect(func() -> void: duet_requested.emit(song_id(), difficulty()))
	(%Back as Button).pressed.connect(back_requested.emit)
	(%TouchClose as Button).pressed.connect(back_requested.emit)
	MobilePlatform.bind_viewport_safe_area(self, _apply_viewport_safe_area)
	_apply_viewport_safe_area()


func apply_safe_area(insets: Dictionary) -> void:
	var left := float(insets.get("left", 0.0))
	var top := float(insets.get("top", 0.0))
	var right := float(insets.get("right", 0.0))
	var bottom := float(insets.get("bottom", 0.0))
	_inset_rect(get_node_or_null("Heading") as Control, left, top, right, -top)
	_inset_rect(get_node_or_null("Top") as Control, left, top, right, -top)
	_inset_rect(get_node_or_null("Card") as Control, left, top, 0.0, bottom)
	_inset_rect(get_node_or_null("Detail") as Control, 0.0, top, right, bottom)


func _apply_viewport_safe_area() -> void:
	apply_safe_area(MobilePlatform.viewport_safe_insets(self))


static func _inset_rect(control: Control, left: float, top: float, right: float, bottom: float) -> void:
	if control == null:
		return
	var base := MobilePlatform._base_offsets(control)
	control.offset_left = float(base[0]) + left
	control.offset_top = float(base[1]) + top
	control.offset_right = float(base[2]) - right
	control.offset_bottom = float(base[3]) - bottom


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT,
			NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_EXIT_TREE] and is_node_ready():
		_preview.stop()


## Hides PC key hints, reveals the top-right 44x44 Close button (Figma A23) and grows what fingers tap.
func set_touch_enabled(on: bool) -> void:
	_touch_enabled = on
	(get_node("Card/Rows/Hints") as Control).visible = not on
	(%TouchHint as Control).visible = on
	(%EscKey as Control).visible = not on
	(%Back as Control).visible = not on
	(%TouchClose as Control).visible = on
	_compose_bar.enabled = on
	var detail_rows := get_node("Detail/Rows") as VBoxContainer
	if on:
		detail_rows.add_theme_constant_override(&"separation", 1)
	else:
		detail_rows.remove_theme_constant_override(&"separation")
	for target: Control in [%Search, %Easy, %Normal, %Hard, %Jam, %Play, %Duet]:
		TouchUi.apply_min_height(target, on)
	for row in _rows:
		row.custom_minimum_size.y = _row_height()


## Fills the list; `is_online` decides whether the leaderboard waits for the server. `known` is what the list keeps from
## one visit to the next.
func setup(songs: Array[PianoChart], is_online: bool, known: PianoLibrary = null) -> void:
	if known != null:
		library = known
	charts = []  # the difficulty shown is not a choice of the player's
	_difficulty_buttons[maxi(PianoChart.DIFFICULTIES.find(library.difficulty), 0)].button_pressed = true
	charts = songs
	online = is_online
	for child in _songs.get_children():
		_songs.remove_child(child)
		child.queue_free()
	_rows.clear()
	_song_index = -1
	var group := ButtonGroup.new()
	for index in songs.size():
		var row := SongRow.new(songs[index])
		row.custom_minimum_size.y = _row_height()
		row.button_group = group
		row.focus_entered.connect(_select_song.bind(index))
		row.gui_input.connect(_on_song_row_gui_input.bind(index))
		_songs.add_child(row)
		_rows.append(row)
	refresh_letters()
	_refresh_hearts()
	(%Order as Button).text = ORDER_NAMES[library.order]
	var last := songs.find_custom(func(chart: PianoChart) -> bool: return chart.song_id == library.song_id)
	_select_song(maxi(last, 0))
	_refresh_list()


## Shows the list built before again, as a new visit finds it: no search, every song, the letters and favourites known
## now, and the chosen song's leaderboard asked for again.
func show_again(is_online: bool) -> void:
	online = is_online
	_search.clear()
	(%FavouritesOnly as Button).set_pressed_no_signal(false)
	(%Order as Button).text = ORDER_NAMES[library.order]
	_refresh_hearts()
	_refresh_list()
	_selection_changed()


func _row_height() -> float:
	return TOUCH_ROW_HEIGHT if _touch_enabled else ROW_HEIGHT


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
	var button := %Jam as Button
	button.text = JAM if unheard == 0 else JAM_FORMAT % unheard
	button.theme_type_variation = &"OnlineButton" if unheard == 0 else &"OnlinePrimary"


func _refresh_duet() -> void:
	var button := %Duet as Button
	button.text = DUET_JOIN if _duet_offer else DUET_OPEN
	button.theme_type_variation = &"OnlinePrimary" if _duet_offer else &"OnlineButton"
	button.disabled = not online or not (_duet_offer or (not charts.is_empty() and PianoDuet.can_share(charts[_song_index])))


## Gives the keyboard to the chosen song, or to the search when no song is listed.
func focus_default() -> void:
	if _shown.is_empty():
		_search.grab_focus()
		return
	_rows[_song_index].grab_focus()
	await get_tree().process_frame  # the list has its size now
	if is_inside_tree():
		_scroll.ensure_control_visible(_rows[_song_index])


func song_id() -> StringName:
	return charts[_song_index].song_id


func difficulty() -> StringName:
	for index in _difficulty_buttons.size():
		if _difficulty_buttons[index].button_pressed:
			return PianoChart.DIFFICULTIES[index]
	return PianoChart.DIFFICULTIES[0]


func difficulty_name() -> String:
	return PianoScreen.DIFFICULTY_NAMES[difficulty()]


## The songs listed now, from the top.
func shown_songs() -> Array[StringName]:
	var ids: Array[StringName] = []
	for index in _shown:
		ids.append(charts[index].song_id)
	return ids


## Remembers a best letter and shows it if its song and difficulty are on screen.
func show_letter(board_key: String, letter: String) -> void:
	library.letters[board_key] = letter
	refresh_letters()


## The server's leaderboard for `board_key`; ignored when another song or difficulty is on screen now.
func show_board(board_key: String, board: Dictionary) -> void:
	if board_key == PianoChart.board_key(song_id(), difficulty()):
		_board.show_board(board)


func board() -> PianoBoard:
	return _board


static func length_text(chart: PianoChart) -> String:
	return LENGTH_FORMAT % [chart.duration_ms / 60000, chart.duration_ms / 1000 % 60]


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		TouchSettings.note_touch_event(event)
		if settings != null:
			set_touch_enabled(TouchSettings.is_enabled(settings))
	if not is_visible_in_tree() or event.is_echo():
		return
	if event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		if _compose_bar.visible:
			_compose_bar.dismiss()
		elif not _search.text.is_empty():
			_clear_search()
		else:
			back_requested.emit()
		return
	var focused := get_viewport().gui_get_focus_owner()
	if focused == _search and event.is_action_pressed(&"ui_down"):
		get_viewport().set_input_as_handled()
		focus_default()
	if not focused is SongRow:
		return
	if event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		_play()
	elif event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_right"):
		get_viewport().set_input_as_handled()
		var step := -1 if event.is_action_pressed(&"ui_left") else 1
		var index := clampi(PianoChart.DIFFICULTIES.find(difficulty()) + step, 0, _difficulty_buttons.size() - 1)
		_difficulty_buttons[index].button_pressed = true
	elif event.is_action_pressed(&"ui_home"):
		_move(-_shown.size())
	elif event.is_action_pressed(&"ui_end"):
		_move(_shown.size())
	elif event.is_action_pressed(&"ui_page_up"):
		_move(-PAGE)
	elif event.is_action_pressed(&"ui_page_down"):
		_move(PAGE)
	elif event is InputEventKey and event.is_pressed():
		_type(event as InputEventKey)


## A letter or digit typed over the list starts a search with it.
func _type(event: InputEventKey) -> void:
	if event.unicode <= 32 or event.unicode == 127 or event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
		return
	get_viewport().set_input_as_handled()
	_search.grab_focus()
	_search.edit()
	_search.text += char(event.unicode)
	_search.caret_column = _search.text.length()
	_refresh_list()


## Picks the song `by` lines further down the list, or its end.
func _move(by: int) -> void:
	get_viewport().set_input_as_handled()
	var place := clampi(_shown.find(_song_index) + by, 0, _shown.size() - 1)
	_rows[_shown[place]].grab_focus()


func _play() -> void:
	if not charts.is_empty():
		play_requested.emit(song_id(), difficulty())


func _toggle_preview() -> void:
	if _preview.is_playing():
		_preview.stop()
	elif not charts.is_empty():
		_preview.play(charts[_song_index])


func _clear_search() -> void:
	_search.clear()
	_refresh_list()
	if not _touch_enabled:
		focus_default()


func _next_order() -> void:
	library.order = (library.order + 1) % ORDER_NAMES.size() as PianoLibrary.Order
	(%Order as Button).text = ORDER_NAMES[library.order]
	_refresh_list()
	_scroll.scroll_vertical = 0


func _on_heart_toggled(on: bool) -> void:
	if charts.is_empty():
		return
	library.set_favourite(song_id(), on)
	_refresh_hearts()
	if (%FavouritesOnly as Button).button_pressed:
		_refresh_list()


func _refresh_hearts() -> void:
	for index in _rows.size():
		_rows[index].heart.visible = library.is_favourite(charts[index].song_id)


## Lists the songs the search and the filter leave, in the chosen order. When the chosen song is not one of them, the
## first that is gets chosen.
func _refresh_list() -> void:
	(%Clear as Button).visible = not _search.text.is_empty()
	var favourites_only := (%FavouritesOnly as Button).button_pressed
	_shown = library.find(charts, _search.text, favourites_only)
	for index in _rows.size():
		_rows[index].visible = _shown.has(index)
	for place in _shown.size():
		var row := _rows[_shown[place]]
		_songs.move_child(row, place)
		row.focus_neighbor_top = row.get_path_to(_rows[_shown[place - 1]] if place > 0 else _search as Control)
		row.focus_neighbor_bottom = row.get_path_to(_rows[_shown[mini(place + 1, _shown.size() - 1)]])
		row.focus_next = row.get_path_to(%Play)
		row.focus_previous = row.get_path_to(_search)
	_scroll.visible = not _shown.is_empty()
	var empty := %Empty as Label
	empty.visible = _shown.is_empty()
	empty.text = NO_FAVOURITE if favourites_only and _search.text.is_empty() else NO_MATCH
	if not _shown.is_empty() and not _shown.has(_song_index):
		_select_song(_shown[0])


func _select_song(index: int) -> void:
	if index == _song_index or index >= charts.size():
		return
	_song_index = index
	_rows[index].button_pressed = true
	for button: Control in [%Heart, %Listen, %Play]:  # back to the chosen song, not to the line next to the button
		button.focus_neighbor_left = button.get_path_to(_rows[index])
	_selection_changed()


func _selection_changed() -> void:
	if charts.is_empty() or _song_index < 0:
		return
	_preview.stop()
	var chart := charts[_song_index]
	library.song_id = chart.song_id
	library.difficulty = difficulty()
	(%SongTitle as Label).text = chart.title
	_heart.set_pressed_no_signal(library.is_favourite(chart.song_id))
	_heart.queue_redraw()
	_board.show_song(chart.title, difficulty_name(), online)
	_board.show_source(chart.credit)
	_refresh_duet()
	refresh_letters()
	selection_changed.emit(song_id(), difficulty())


## Shows the letters of `library`, after they changed.
func refresh_letters() -> void:
	for index in _rows.size():
		_rows[index].letter.text = library.letters.get(PianoChart.board_key(charts[index].song_id, difficulty()), NO_LETTER)
	if _song_index < 0:
		return
	var chart := charts[_song_index]
	var letter: String = library.letters.get(PianoChart.board_key(chart.song_id, difficulty()), "")
	(%Meta as Label).text = META_FORMAT % [length_text(chart), chart.note_count(difficulty())] \
			+ ("" if letter.is_empty() else META_LETTER_FORMAT % letter)
