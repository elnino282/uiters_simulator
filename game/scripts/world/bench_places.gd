class_name BenchPlaces
extends Resource
## Static furniture anchors shared with the headless server. Slot numbers are local
## to a piece of furniture, so adding a bench never renumbers the other seats.
@export var anchors: Dictionary[String, Vector2] = {}

const REACH := 32.0
const PAIR: Array[int] = [-6, 6]
const STAND_OFFSET := Vector2(0, 10)


static func key(level: StringName, bench: Node2D) -> String:
	if level == &"":
		return "campus/%s_%s" % [bench.get_parent().name, bench.name]
	return "%s/%s" % [level, bench.name]


static func slots(furniture: String) -> Array[int]:
	var kind := furniture.get_file()
	if kind.begins_with("Armchair") or kind.begins_with("SwivelChair"):
		return [0]
	if kind.begins_with("BenchBlue") or kind.begins_with("BenchWhite"):
		return [-9, 9]
	if kind.begins_with("ChairRow"):
		return [-18, -6, 6, 18]
	if kind.begins_with("LongTableSet"):
		return [-24, -8, 8, 24]
	if kind.begins_with("StudyDesk"):
		return [-7, 7]
	if kind.begins_with("Study") or kind.begins_with("DeskLong") or kind == "EndDesk":
		return [-12, 12]
	return PAIR


static func offset(furniture: String, slot: int) -> Vector2:
	# Sit in front of the single-piece furniture sprite for Y sorting.
	return Vector2(slots(furniture)[slot], 1)


static func stand_offset(id: String) -> Vector2:
	# Corridor benches back onto a wall or a closed courtyard. Exit on the corridor side.
	if id.get_file().begins_with("BenchBlue") or id.get_file().begins_with("BenchWhite"):
		return Vector2(0, -17)
	return STAND_OFFSET


func position_of(level: StringName, id: String) -> Vector2:
	if id.length() > 80:
		return Vector2.INF
	var furniture := id.get_basename()
	if not id.begins_with("campus/" if level == &"" else String(level) + "/") or not anchors.has(furniture):
		return Vector2.INF
	var slot := id.get_extension().to_int()
	if slot < 0 or slot >= slots(furniture).size() or id != "%s.%d" % [furniture, slot]:
		return Vector2.INF
	return anchors[furniture] + offset(furniture, slot)


static func facing(id: String) -> StringName:
	var kind := id.get_file()
	if kind.begins_with("Study") or kind.begins_with("LongTable") or kind.begins_with("DeskLong") or kind.begins_with("EndDesk"):
		return &"up"
	return &"down"
