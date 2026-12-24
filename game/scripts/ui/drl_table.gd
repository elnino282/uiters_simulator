class_name DrlTable
extends VBoxContainer
## "Cách nhận điểm rèn luyện" (PX-22), the page behind Thẻ SV's "Hôm nay x/y": one row per source with what it gives and
## what is left of it today. Every number comes from DrlRules; what the player already has comes from the server's ĐRL
## state (ServerDrl.state). A view only.

signal back_pressed

const TITLE := "Cách nhận điểm rèn luyện (ĐRL)"
const HEADS: Array[String] = ["Việc", "Điểm", "Còn hôm nay"]
const POINTS_FORMAT := "+%d"
const UP_TO_FORMAT := "tối đa +%d"
const STAMPS_FORMAT := "%d/%d dấu"
## Nothing left of a source today, or for good.
const DONE := "Xong"
## A source that waits for its day (a return, Thủ khoa).
const WAITS := "—"
const PLACES: ExplorationPlaces = preload("res://data/exploration/places.tres")
const COLUMN_GAP := 16
const ROW_GAP := 2

var back: TouchHitButton
var _cells: GridContainer


func _init() -> void:
	theme_type_variation = &"UiVStackLoose"
	var head := HBoxContainer.new()
	add_child(head)
	var title := _text(TITLE, &"UiSection")
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(title)
	back = TouchHitButton.new()
	back.name = "Back"
	back.text = "Quay lại"
	back.pressed.connect(back_pressed.emit)
	head.add_child(back)
	var card := PanelContainer.new()
	card.theme_type_variation = &"UiCard"
	add_child(card)
	_cells = GridContainer.new()
	_cells.name = "Rows"
	_cells.columns = HEADS.size()
	_cells.add_theme_constant_override(&"h_separation", COLUMN_GAP)
	_cells.add_theme_constant_override(&"v_separation", ROW_GAP)
	card.add_child(_cells)
	add_child(_text("Minigame và lớp học có bạn bè cùng chơi: thêm %d%%." % roundi(100.0 * DrlRules.FRIEND_BONUS), &"UiNote"))
	add_child(_text("Mục tiêu mỗi ngày là %d ĐRL, phần vượt vẫn được cộng. ĐRL và dấu điểm danh đã có thì không mất."
			% DrlRules.DAY_TARGET, &"UiNote"))


## Fills the table for `state` (ServerDrl.state; empty outside a room: nothing used yet).
func show_state(state: Dictionary) -> void:
	for cell in _cells.get_children():
		_cells.remove_child(cell)
		cell.queue_free()
	for head in HEADS:
		_cells.add_child(_text(head, &"UiNote"))
	for row in rows(state):
		_cells.add_child(_text(row[0], &"Label"))
		_cells.add_child(_text(row[1], &"OnlineTitle"))
		_cells.add_child(_text(row[2], &"UiNote" if row[2] in [DONE, WAITS] else &"OnlineTitle"))
	for i in range(0, _cells.get_child_count(), HEADS.size()):
		(_cells.get_child(i) as Label).size_flags_horizontal = SIZE_EXPAND_FILL


## The rows as [what to do, what it gives, what is left today].
static func rows(state: Dictionary) -> Array[PackedStringArray]:
	var points := DrlRules.POINTS
	var had: Dictionary = state.get("awards", {})
	var count := func(source: String) -> int: return int(had.get(source, 0))
	var daily: int = (DailyRules.PER_DAY - count.call(DrlRules.DAILY)) * points[DrlRules.DAILY] \
			+ (1 - count.call(DrlRules.DAILY_ALL)) * points[DrlRules.DAILY_ALL]
	# The server says what today's challenges give (the owner may change it, PD-125); an older one does not.
	var each := "+%d" % points[DrlRules.DAILY]
	var rewards: Array = state.get("daily_rewards", [])
	if not rewards.is_empty():
		daily = int(state.get("daily_left", daily))
		each = "+%d" % int(rewards[0]) if rewards.all(func(one: Variant) -> bool: return int(one) == int(rewards[0])) \
				else "/".join(rewards.map(func(one: Variant) -> String: return "+%d" % int(one)))
	var lessons: int = DrlRules.CLASS_PER_DAY - count.call(DrlRules.CLASS)
	var gives := PackedStringArray()
	var steps := PackedStringArray()
	for rung in DrlRules.CLASS_LADDER:
		gives.append(POINTS_FORMAT % rung.y)
		steps.append(str(rung.x))
	return [
		_row("Điểm danh ở cổng", _plus(points[DrlRules.CHECKIN]),
				_left((1 - count.call(DrlRules.CHECKIN)) * points[DrlRules.CHECKIN])),
		_row("Đủ %d dấu điểm danh, dấu không hết hạn" % DrlRules.CHECKINS_PER_CARD, _plus(points[DrlRules.CHECKIN_CARD]),
				STAMPS_FORMAT % [int(state.get("card_stamps", 0)), DrlRules.CHECKINS_PER_CARD]),
		_row("Thử thách hôm nay", "%s mỗi cái, đủ %d thêm +%d" % [each, DailyRules.PER_DAY,
				points[DrlRules.DAILY_ALL]], _left(daily)),
		_row("Chơi minigame", "+%d mỗi lượt, thắng hoặc kỷ lục +%d" % [DrlRules.minigame_points(false, false),
				DrlRules.minigame_points(true, false)], _left(DrlRules.MINIGAME_DAY_CAP - int(state.get("minigame_today", 0)))),
		_row("Lớp học, %d lượt có thưởng mỗi ngày" % DrlRules.CLASS_PER_DAY, "%s ở bậc %s" % [" / ".join(gives), " / ".join(steps)],
				UP_TO_FORMAT % (lessons * DrlRules.CLASS_LADDER.back().y) if lessons > 0 else DONE),
		_row("Tới nơi mới trong trường", "+%d mỗi nơi" % points[DrlRules.EXPLORE],
				_left((PLACES.names.size() - count.call(DrlRules.EXPLORE)) * points[DrlRules.EXPLORE])),
		_row("Nhiệm vụ đầu tiên", _plus(points[DrlRules.QUEST]),
				_left((1 - count.call(DrlRules.QUEST)) * points[DrlRules.QUEST])),
		_row("Trở lại sau %d ngày vắng" % DrlRules.RETURN_DAYS, _plus(points[DrlRules.RETURN]), WAITS),
		_row("Thủ khoa tuần của lớp học", _plus(points[DrlRules.CHAMPION]), WAITS),
	]


static func _row(what: String, gives: String, left: String) -> PackedStringArray:
	return PackedStringArray([what, gives, left])


static func _plus(points: int) -> String:
	return POINTS_FORMAT % points


static func _left(points: int) -> String:
	return POINTS_FORMAT % points if points > 0 else DONE


func _text(text: String, variation: StringName) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	return label
