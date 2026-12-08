class_name PoolTable
extends Resource
## The pool table's geometry (PD-102): data/minigames/pool/table.tres. Table units are the game's pixels, with the
## origin at the top left corner of the playing surface (the line of the cushion noses); x runs along the long side.
## The head (where the cue ball breaks from) is on the left, the rack on the right.
## Cushions are one-sided segments with a normal into the table; a rail ends in a knuckle, and a short jaw runs from
## it into the pocket. A ball is potted when its centre comes inside a pocket's circle.

@export var width: float = 464.0
@export var height: float = 232.0
@export var ball_radius: float = 6.0

@export_group("Pockets")
## How far from the corner a rail ends.
@export var corner_gap: float = 18.0
## Half the mouth of a side pocket.
@export var side_gap: float = 13.0
## Angle of a corner jaw, from its rail (45: the two jaws of a corner run side by side).
@export var corner_jaw_degrees: float = 45.0
## Angle of a side jaw, from straight out of the table (it leans towards the pocket).
@export var side_jaw_degrees: float = 15.0
@export var jaw_length: float = 12.0
## How far outside the corner, on each axis, a corner pocket's centre lies; and how far outside the rail a side one.
@export var corner_depth: float = 3.0
@export var side_depth: float = 6.0
@export var corner_radius: float = 11.0
@export var side_radius: float = 10.0

@export_group("Marks")
## The head string, as a share of the width: on the break the cue ball is placed to its left.
@export_range(0.0, 1.0) var head_string: float = 0.25
## The foot spot (the rack's first ball, and where an 8 potted on the break comes back), as a share of the width.
@export_range(0.0, 1.0) var foot_spot_at: float = 0.75
## Space left between two balls of the rack.
@export var rack_gap: float = 0.0625

## The cushions: start, unit direction, length and the normal into the table.
var seg_a := PackedVector2Array()
var seg_d := PackedVector2Array()
var seg_len := PackedFloat32Array()
var seg_n := PackedVector2Array()
## How many of them are rails (the first ones); the others are jaws.
var rail_count: int = 0
## The corner where a rail meets its jaw.
var knuckles := PackedVector2Array()
## Pocket centres (top left, top middle, top right, then the bottom three) and their radii.
var pockets := PackedVector2Array()
var pocket_radii := PackedFloat32Array()
## The middle of each pocket's mouth: where a ball is sent to pot it.
var pocket_mouths := PackedVector2Array()
## The way into each pocket, out of the table: a ball travelling along it goes straight in.
var pocket_axes := PackedVector2Array()
var _built := false


## Fills the derived arrays; safe to call again.
func build() -> PoolTable:
	if _built:
		return self
	_built = true
	var mid := width * 0.5
	_add(Vector2(corner_gap, 0.0), Vector2(mid - side_gap, 0.0), Vector2.DOWN)
	_add(Vector2(mid + side_gap, 0.0), Vector2(width - corner_gap, 0.0), Vector2.DOWN)
	_add(Vector2(corner_gap, height), Vector2(mid - side_gap, height), Vector2.UP)
	_add(Vector2(mid + side_gap, height), Vector2(width - corner_gap, height), Vector2.UP)
	_add(Vector2(0.0, corner_gap), Vector2(0.0, height - corner_gap), Vector2.RIGHT)
	_add(Vector2(width, corner_gap), Vector2(width, height - corner_gap), Vector2.LEFT)
	rail_count = seg_a.size()
	var corner_angle := deg_to_rad(corner_jaw_degrees)
	var side_angle := deg_to_rad(side_jaw_degrees)
	for row in 2:
		var y := height * row
		var sy := 1.0 - 2.0 * row
		for column in 3:
			if column == 1:
				pockets.append(Vector2(mid, y - sy * side_depth))
				pocket_radii.append(side_radius)
				pocket_mouths.append(Vector2(mid, y))
				pocket_axes.append(Vector2(0.0, -sy))
				for lean: float in [1.0, -1.0]:
					_add_jaw(Vector2(mid - lean * side_gap, y), Vector2(lean * sin(side_angle), -sy * cos(side_angle)),
							Vector2(mid, y))
				continue
			var x := width * column * 0.5
			var sx := 1.0 - column
			pockets.append(Vector2(x - sx * corner_depth, y - sy * corner_depth))
			pocket_radii.append(corner_radius)
			var mouth := Vector2(x + sx * corner_gap * 0.5, y + sy * corner_gap * 0.5)
			pocket_mouths.append(mouth)
			pocket_axes.append(Vector2(-sx, -sy).normalized())
			_add_jaw(Vector2(x + sx * corner_gap, y), Vector2(-sx * cos(corner_angle), -sy * sin(corner_angle)), mouth)
			_add_jaw(Vector2(x, y + sy * corner_gap), Vector2(-sx * sin(corner_angle), -sy * cos(corner_angle)), mouth)
	return self


func _add(from: Vector2, to: Vector2, normal: Vector2) -> void:
	seg_a.append(from)
	seg_d.append((to - from).normalized())
	seg_len.append(from.distance_to(to))
	seg_n.append(normal)


## A jaw from the knuckle `from` along `direction`, facing `inside` (a point of the pocket's mouth).
func _add_jaw(from: Vector2, direction: Vector2, inside: Vector2) -> void:
	var normal := Vector2(-direction.y, direction.x)
	if normal.dot(inside - from) < 0.0:
		normal = -normal
	knuckles.append(from)
	_add(from, from + direction * jaw_length, normal)


func head_x() -> float:
	return width * head_string


func foot_spot() -> Vector2:
	return Vector2(width * foot_spot_at, height * 0.5)


func centre() -> Vector2:
	return Vector2(width, height) * 0.5


## A ball's centre may be at `point`: on the surface, a radius from every rail.
func holds(point: Vector2) -> bool:
	return (point.x >= ball_radius and point.x <= width - ball_radius
			and point.y >= ball_radius and point.y <= height - ball_radius)


## `point` moved onto the surface a ball's centre may be on.
func clamped(point: Vector2) -> Vector2:
	return Vector2(clampf(point.x, ball_radius, width - ball_radius), clampf(point.y, ball_radius, height - ball_radius))


## The fifteen places of the rack, the apex first, then row by row from the top; [4] is the middle of the third row
## (the 8), [10] and [14] the two back corners.
func rack_places() -> PackedVector2Array:
	var places := PackedVector2Array()
	var spacing := ball_radius * 2.0 + rack_gap
	var apex := foot_spot()
	for row in 5:
		for index in row + 1:
			places.append(apex + Vector2(row * spacing * sqrt(3.0) * 0.5, (index - row * 0.5) * spacing))
	return places
