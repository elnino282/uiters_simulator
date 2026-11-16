class_name MapSide
extends PanelContainer
## The column beside the map in the menu's Bản đồ tab (G10, Figma 60:54, half scale): "Khám phá trường · N%" with
## its bar and the list of places (visited or not), then the friends who are in the room. A view only.

const TITLE_FORMAT := "Khám phá trường · %d%%"
const FRIENDS_TITLE := "Bạn bè trong phòng"
const NO_FRIENDS := "Chưa có bạn nào trong phòng"
const VISITED := "Đã đến"
const NOT_YET := "—"

@onready var _title: Label = %ExploreTitle
@onready var _bar: UiProgressBar = %ExploreBar
@onready var _places: VBoxContainer = %Places
@onready var _friends: VBoxContainer = %FriendsInRoom


## Shows which of `places` are in `visited`.
func show_explored(places: ExplorationPlaces, visited: Array[StringName]) -> void:
	var percent := places.percent(visited)
	_title.text = TITLE_FORMAT % percent
	_bar.percent = percent
	_fill(_places, places.names.keys().map(func(id: StringName) -> Array:
		return [places.names[id], VISITED if visited.has(id) else NOT_YET, visited.has(id)]))


## Shows the names of the friends who are in the player's room.
func show_friends(names: PackedStringArray) -> void:
	var rows: Array = []
	for friend in names:
		rows.append([friend, "", true])
	if rows.is_empty():
		rows.append([NO_FRIENDS, "", false])
	_fill(_friends, rows)


static func _fill(box: VBoxContainer, rows: Array) -> void:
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
		line.add_child(left)
		line.add_child(right)
		box.add_child(line)
