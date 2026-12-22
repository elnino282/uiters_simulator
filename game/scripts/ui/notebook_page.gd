class_name NotebookPage
extends PanelContainer
## The menu's Sổ tay tab (G10, Figma 101:150, half scale). What to do now leads: the quest and its steps (done, the
## current one, to come), or once the quests are done, today's challenges. Under it Thành tích: one tile per best, with
## in a room the year and the ĐRL (and today's) first (UX audit 2026-12-02), and the stars of each match game (PX-36). Beside them Khám phá: the share of the campus
## visited and the places. A view only: the shell gives it the numbers when the tab opens.

## Tới đó beside a challenge: the way to its game (a QuickTravel target).
signal travel_requested(target: StringName)

const GO := "Tới đó"
const NO_QUEST := "Chưa có nhiệm vụ"
const DONE := "Xong"
const NOW := "Đang làm"
const EXPLORE_FORMAT := "%d%%"
## A best that does not exist yet: a dash where the number will be, so the caption under it still names the best.
const NONE := "—"
const SHOOTOUT := "Kỷ lục ném bóng"
const PIANO := "Piano"
const PIANO_FORMAT := "Hạng %s"
const VERSUS := "Điểm xếp hạng (Elo)"
const ACCESSORIES := "Phụ kiện đã mở"
const SHARE_FORMAT := "%d/%d"
const DRL_FORMAT := "%d ĐRL"
const YEAR_FORMAT := "Năm %d"
const GRADUATED := "Tốt nghiệp"
const TODAY := "ĐRL hôm nay"
const TODAY_FORMAT := "+%d/%d"
const DAILY_TITLE := "Thử thách hôm nay · %d/%d"
const STARS_TITLE := "Thành tích · %d/%d sao đấu với máy"
const STARS_FORMAT := "%s %d/%d"
## Three levels of three stars.
const STARS_EACH := 9
const MARK := Vector2(14, 14)
const TILE_HEIGHT := 40
## Columns of tiles: in a room there are six (with the ĐRL), outside four.
const COLUMNS := 2
const ROOM_COLUMNS := 3

var _touch_enabled: bool = false
@onready var _quest_title: Label = %QuestTitle
@onready var _steps: VBoxContainer = %Steps
@onready var _explore: Label = %ExplorePercent
@onready var _bar: UiProgressBar = %NotebookBar
@onready var _places: VBoxContainer = %NotebookPlaces
@onready var _records: GridContainer = %Records


## On touch the Tới đó buttons are 44 px tall, and the column scrolls under the finger when it outgrows the page.
func set_touch_enabled(on: bool) -> void:
	_touch_enabled = on
	(%NowScroll as ScrollContainer).get_v_scroll_bar().theme_type_variation = &"SongScrollBar"
	(%NowScroll as ScrollContainer).vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if on else ScrollContainer.SCROLL_MODE_DISABLED
	for button in _steps.find_children("*", "Button", true, false):
		_fit_way(button as Button)


func _fit_way(button: Button) -> void:
	TouchUi.apply_min_height(button, _touch_enabled)
	button.mouse_filter = MOUSE_FILTER_PASS if _touch_enabled else MOUSE_FILTER_STOP


## The quest's title and its steps as [text, state] with state -1 done, 0 current, 1 to come; "" for no quest.
func show_quest(title: String, steps: Array) -> void:
	_quest_title.text = title if not title.is_empty() else NO_QUEST
	_clear(_steps)
	for step: Array in steps:
		var state := int(step[1])
		_steps.add_child(_row(step[0], state < 0, DONE if state < 0 else (NOW if state == 0 else ""), state == 0))


func show_explored(places: ExplorationPlaces, visited: Array[StringName]) -> void:
	var percent := places.percent(visited)
	_explore.text = EXPLORE_FORMAT % percent
	_bar.percent = percent
	_clear(_places)
	for id: StringName in places.names:
		var row := _row(places.names[id], visited.has(id))
		row.size_flags_vertical = SIZE_EXPAND_FILL
		_places.add_child(row)


## Today's challenges ({text, progress, target, done}, as DailyWiring keeps them) in place of the finished quest. `targets`:
## for each the QuickTravel target of its game, &"" for no Tới đó (PX-16).
func show_daily(challenges: Array, targets: Array = []) -> void:
	_clear(_steps)
	var done := 0
	for index in challenges.size():
		var challenge: Dictionary = challenges[index]
		var finished := bool(challenge.get("done", false))
		done += int(finished)
		var row := _row(str(challenge.get("text", "")), finished, DONE if finished
				else SHARE_FORMAT % [int(challenge.get("progress", 0)), int(challenge.get("target", 0))])
		_steps.add_child(row)
		var target: StringName = targets[index] if index < targets.size() else &""
		if not finished and target != &"":
			var go := Button.new()
			go.text = GO
			go.pressed.connect(func() -> void: travel_requested.emit(target))
			_fit_way(go)
			row.add_child(go)
	_quest_title.text = DAILY_TITLE % [done, challenges.size()]


## Bests: a negative number or an empty letter shows as NONE. `drl`: the ĐRL state of the room (DrlWiring.state;
## empty outside one, and then no ĐRL tiles).
func show_records(shootout_best: int, piano_letter: String, elo: int, accessories: int, accessories_total: int,
		drl: Dictionary = {}) -> void:
	_clear(_records)
	_records.columns = COLUMNS if drl.is_empty() else ROOM_COLUMNS
	if not drl.is_empty():
		var badge := int(drl.get("badge", 1))
		_tile(GRADUATED if badge > DrlRules.MAX_YEAR else YEAR_FORMAT % badge, DRL_FORMAT % int(drl.get("drl", 0)))
		_tile(TODAY_FORMAT % [int(drl.get("today_drl", 0)), int(drl.get("today_cap", DrlRules.DAY_TARGET))], TODAY)
	_tile(str(shootout_best) if shootout_best >= 0 else "", SHOOTOUT)
	_tile(PIANO_FORMAT % piano_letter if not piano_letter.is_empty() else "", PIANO)
	_tile(str(elo) if elo >= 0 else "", VERSUS)
	_tile(SHARE_FORMAT % [accessories, accessories_total], ACCESSORIES)


## The stars against the computer: [[game, how many of nine]] (StarRules).
func show_stars(games: Array) -> void:
	var total := games.reduce(func(sum: int, row: Array) -> int: return sum + int(row[1]), 0) as int
	(%RecordsTitle as Label).text = STARS_TITLE % [total, games.size() * STARS_EACH]
	_clear(%Stars)
	for row: Array in games:
		var label := Label.new()
		label.text = STARS_FORMAT % [row[0], int(row[1]), STARS_EACH]
		label.size_flags_horizontal = SIZE_EXPAND_FILL
		(%Stars as Container).add_child(label)


func _clear(box: Container) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()


## One line: a tick (or an empty box), the text, and `right` at the end. `current` is in bold.
func _row(text: String, checked: bool, right: String = "", current: bool = false) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.theme_type_variation = &"UiHStackLoose"
	var mark := UiCheckMark.new()
	mark.boxed = true
	mark.checked = checked
	mark.custom_minimum_size = MARK
	mark.size_flags_vertical = SIZE_SHRINK_CENTER
	line.add_child(mark)
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"OnlineTitle" if current else &"Label"
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	label.clip_text = true
	line.add_child(label)
	var state := Label.new()
	state.text = right
	state.theme_type_variation = &"OnlineTitle" if current else &"UiNote"
	line.add_child(state)
	return line


## One best: the value in the section type over its caption ("" for none yet). The caption stays ink: the note
## colour on a tile is under 4.5:1.
func _tile(value: String, caption: String) -> void:
	var tile := PanelContainer.new()
	tile.theme_type_variation = &"UiTile"
	tile.custom_minimum_size.y = TILE_HEIGHT
	tile.size_flags_horizontal = SIZE_EXPAND_FILL
	var rows := VBoxContainer.new()
	rows.theme_type_variation = &"UiTileRows"
	rows.alignment = BoxContainer.ALIGNMENT_CENTER
	tile.add_child(rows)
	for part: Array in [[value if not value.is_empty() else NONE, &"UiSection"], [caption, &"Label"]]:
		var label := Label.new()
		label.text = part[0]
		label.theme_type_variation = part[1]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rows.add_child(label)
	_records.add_child(tile)
