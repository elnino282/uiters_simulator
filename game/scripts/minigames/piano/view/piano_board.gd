class_name PianoBoard
extends PanelContainer
## The leaderboard of one song and difficulty (G7; the right panel of Figma 97:118 and 59:49, half scale): Tuần này /
## Mọi lúc, the top five with the player's own row lit (and its rank below when outside the five), and a status line
## while the server loads, or offline. Shown only inside the piano minigame. `compact` is the song list's board, inside
## its song panel: no frame, the tabs beside the heading, the song's name left out and where it is from at the bottom.

const LOADING := "Đang tải…"
const SAVING := "Đang lưu…"
const OFFLINE := "Ngoại tuyến · điểm không lưu"
const EMPTY := "Chưa có ai trên bảng"
const EMPTY_COMPACT := "Chưa có ai. Chơi để đứng đầu bảng!"
const YOU := "Bạn"
## All the lines a compact board has room for: the player's own outside the five takes the last one's place.
const COMPACT_LINES := 5
const RANK_FORMAT := "#%d"
const SUBTITLE_FORMAT := "%s · %s"
const SOURCE_FORMAT := "Nguồn: %s"

@export var compact: bool = false

var _board: Dictionary = {}
## Why the play was not saved (show_refused); the leaderboard that follows keeps it on the status line.
var _refused: String = ""


func _ready() -> void:
	var tabs := ButtonGroup.new()
	for tab_button: Button in [%ThisWeek, %AllTime]:
		tab_button.button_group = tabs
		tab_button.toggled.connect(func(_on: bool) -> void: _show_rows())
	if compact:
		_make_compact()


## Names the song and difficulty and empties the rows until the server answers.
func show_song(title: String, difficulty_name: String, online: bool) -> void:
	(%Subtitle as Label).text = SUBTITLE_FORMAT % [title, difficulty_name]
	_board = {}
	_show_rows()
	show_status(LOADING if online else OFFLINE)
	(%Tabs as Control).visible = online


## Where the song is from, under its name; hidden while there is nothing to say.
func show_source(credit: String) -> void:
	(%Source as Label).text = SOURCE_FORMAT % credit
	(%Source as Label).visible = not credit.is_empty()


func show_status(text: String) -> void:
	(%Status as Label).text = text
	(%Status as Label).visible = not text.is_empty()


## Says why the play was not saved, and keeps saying it over the leaderboard.
func show_refused(text: String) -> void:
	_refused = text
	show_status(text)


## The server's leaderboard (ServerScores.board).
func show_board(board: Dictionary) -> void:
	_board = board
	_show_rows()


## The leaderboard tab shown now: "week" or "all".
func tab() -> String:
	return "all" if (%AllTime as Button).button_pressed else "week"


func row_count() -> int:
	return (%BoardRows as Control).get_child_count()


func _show_rows() -> void:
	var rows := %BoardRows as VBoxContainer
	for child in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	if _board.is_empty():
		return
	var period: Dictionary = _board.get(tab(), {})
	var top: Array = period.get("top", [])
	var own: Dictionary = period.get("own", {})
	var outside := int(own.get("rank", 0)) > top.size() and int(own.get("score", -1)) >= 0
	var status := (EMPTY_COMPACT if compact else EMPTY) if top.is_empty() else BoardRival.text(_board)
	show_status(status if _refused.is_empty() else _refused)
	for entry: Dictionary in top.slice(0, COMPACT_LINES - 1 if compact and outside else top.size()):
		rows.add_child(_row(int(entry.rank), str(entry.name), int(entry.score), bool(entry.get("mine", false))))
	if outside:
		rows.add_child(_row(int(own.rank), YOU, int(own.score), true))


func _make_compact() -> void:
	add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	(%Subtitle as Control).hide()
	(%Footer as Control).hide()
	var rows := %Title.get_parent() as Control
	var head := HBoxContainer.new()
	head.mouse_filter = MOUSE_FILTER_IGNORE
	rows.add_child(head)
	rows.move_child(head, 0)
	var title := %Title as Label
	var tabs := %Tabs as Control
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.reparent(head)
	tabs.reparent(head)
	for part: Control in [%Status, %BoardRows, %Source]:  # the status on top: an empty board starts with it
		rows.move_child(part, -1)
	var source := %Source as Label
	source.autowrap_mode = TextServer.AUTOWRAP_OFF
	source.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	source.mouse_filter = MOUSE_FILTER_IGNORE


## One leaderboard line (rank, name, score); the player's own line sits on a lit chip.
func _row(rank: int, display_name: String, score: int, mine: bool) -> Control:
	var line := HBoxContainer.new()
	line.mouse_filter = MOUSE_FILTER_IGNORE
	for part: Array in [[RANK_FORMAT % rank, 26.0, false], [display_name, 0.0, true], [PianoScreen._spaced(score), 0.0, false]]:
		var label := Label.new()
		label.text = part[0]
		label.custom_minimum_size.x = part[1]
		label.size_flags_horizontal = SIZE_EXPAND_FILL if part[2] else SIZE_SHRINK_END
		label.clip_text = part[2]
		label.theme_type_variation = &"OnlineTitle" if mine else &""
		line.add_child(label)
	if not mine:
		return line
	var chip := PanelContainer.new()
	chip.theme_type_variation = &"ScoreChip"
	chip.mouse_filter = MOUSE_FILTER_IGNORE
	chip.add_child(line)
	return chip
