class_name MapSide
extends PanelContainer
## The column beside the map in the menu's Bản đồ tab (G10, Figma 60:54, half scale): "Khám phá trường · N%" with
## its bar and the list of places (visited or not), the Đi nhanh rows (QuickTravel), then the friends who are in the
## room. Pointing at a place, tapping it, or moving the keyboard focus to it (Tab, the arrows; Enter as a click) names it
## in `place_focused`, so the map can ring that place; leaving it sends "". Clicking or tapping a Đi nhanh row, or Enter
## on it, asks for that move in `travel_requested`; a row that cannot be used now says why and asks nothing.

signal place_focused(place_name: String)
signal travel_requested(target: StringName)

const TITLE_FORMAT := "Khám phá trường · %d%%"
const FRIENDS_TITLE := "Bạn bè trong phòng"
const NO_FRIENDS := "Chưa có bạn nào trong phòng"
const VISITED := "Rồi"
const NOT_YET := "—"
## A Đi nhanh row that moves the player, one in the building the player is in online (QuickTravel.can_go), and a court
## the player has not walked to yet (QuickTravel.is_known).
const GO := "Đi"
const HERE := "Đang ở đây"
const WALK_FIRST := "Đi bộ tới để mở"
## The fill of the row that has the keyboard focus (UI_STYLE §2: focus, highlight).
const FOCUS := Color("e5ac69")

@onready var _title: Label = %ExploreTitle
@onready var _bar: UiProgressBar = %ExploreBar
@onready var _places: GridContainer = %Places
@onready var _travel: VBoxContainer = %Travel
@onready var _friends: VBoxContainer = %FriendsInRoom


## Shows which of `places` are in `visited`.
func show_explored(places: ExplorationPlaces, visited: Array[StringName]) -> void:
	var percent := places.percent(visited)
	_title.text = TITLE_FORMAT % percent
	_bar.percent = percent
	_fill(_places, places.names.keys().map(func(id: StringName) -> Array:
		return [places.names[id], VISITED if visited.has(id) else NOT_YET, visited.has(id)]))
	for line in _places.get_children():
		var place_name: String = ((line as Control).get_child(0) as Label).text
		var row := line as Control
		row.mouse_entered.connect(func() -> void: place_focused.emit(place_name))
		row.mouse_exited.connect(func() -> void: place_focused.emit(""))
		row.focus_entered.connect(func() -> void: place_focused.emit(place_name))
		row.focus_exited.connect(func() -> void: place_focused.emit(""))
		_make_pressable(row, func() -> void: place_focused.emit(place_name))


## The Đi nhanh rows: `rows` holds [target ID, name, why it cannot be used now ("" when it can)] (MenuPages).
## No rows (Đi nhanh not unlocked yet, QuickTravel.unlocked): the column hides its Đi nhanh title too.
func show_travel(rows: Array) -> void:
	_travel.visible = not rows.is_empty()
	(_travel.get_parent().get_node(^"TravelTitle") as Control).visible = _travel.visible
	_fill(_travel, rows.map(func(row: Array) -> Array: return [row[1], GO if row[2] == "" else row[2], row[2] == ""]))
	var lines := _travel.get_children()
	for i in lines.size():
		var target: StringName = rows[i][0]
		var usable: bool = rows[i][2] == ""
		_make_pressable(lines[i] as Control, func() -> void:
			if usable:
				travel_requested.emit(target))


## The Đi nhanh rows, in order (tests).
func travel_rows() -> Array[Control]:
	var rows: Array[Control] = []
	for line in _travel.get_children():
		if not line.is_queued_for_deletion():
			rows.append(line as Control)
	return rows


## A row the pointer, a tap and the keyboard focus can use: the focused row is filled, and a click, a tap or Enter on
## it calls `pressed`.
static func _make_pressable(row: Control, pressed: Callable) -> void:
	row.mouse_filter = MOUSE_FILTER_STOP
	row.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	row.focus_mode = FOCUS_ALL
	row.focus_entered.connect(row.queue_redraw)
	row.focus_exited.connect(row.queue_redraw)
	row.draw.connect(func() -> void:
		if row.has_focus():
			row.draw_rect(Rect2(Vector2.ZERO, row.size), FOCUS))
	row.gui_input.connect(func(event: InputEvent) -> void:
		if (event is InputEventMouseButton and (event as InputEventMouseButton).pressed) \
				or (event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed) \
				or event.is_action_pressed(&"ui_accept"):
			pressed.call())


## Nothing has the keyboard focus when the map opens: Tab or Down goes to the first place, Shift+Tab or Up to the last.
## From there the focus moves along the rows by itself.
func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or get_viewport().gui_get_focus_owner() != null:
		return
	var forward := event.is_action_pressed(&"ui_focus_next", false, true) or event.is_action_pressed(&"ui_down")
	if not forward and not event.is_action_pressed(&"ui_focus_prev", false, true) and not event.is_action_pressed(&"ui_up"):
		return
	var rows := place_rows()
	if rows.is_empty():
		return
	get_viewport().set_input_as_handled()
	(rows.front() if forward else rows.back() as Control).grab_focus()


## The place rows, in order (tests).
func place_rows() -> Array[Control]:
	var rows: Array[Control] = []
	for line in _places.get_children():
		if not line.is_queued_for_deletion():
			rows.append(line as Control)
	return rows


## Shows the names of the friends who are in the player's room.
func show_friends(names: PackedStringArray) -> void:
	var rows: Array = []
	for friend in names:
		rows.append([friend, "", true])
	if rows.is_empty():
		rows.append([NO_FRIENDS, "", false])
	_fill(_friends, rows)


static func _fill(box: Container, rows: Array) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
	for row: Array in rows:
		var line := HBoxContainer.new()
		var left := Label.new()
		left.text = row[0]
		left.size_flags_horizontal = SIZE_EXPAND_FILL
		left.clip_text = true
		var right := Label.new()
		right.text = row[1]
		right.theme_type_variation = &"OnlineGood" if row[2] else &"OnlineMeta"
		if not row[2]:
			left.theme_type_variation = &"OnlineMeta"
		line.size_flags_horizontal = SIZE_EXPAND_FILL
		line.add_child(left)
		line.add_child(right)
		box.add_child(line)
