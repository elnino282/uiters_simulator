class_name AthleteFace
extends Control
## A seat's athlete head at full size (AthleteHead.image: 36 x 40, the hat to the chin, glasses and hat as on the court)
## for the versus lobby rows and the result chips (character sync, S3/S4). Team 1 (Green) faces left, toward the middle.
## With no look the seat is free: a dotted head-and-shoulders outline. An optional star marks the winning side.
## Presentation only.

const INK := Color("222034")
const STAR := Color("e5ac47")
## The dotted outline of a free seat: head circle and shoulders, in the face box.
const EMPTY_HEAD_CENTRE := Vector2(18.0, 15.0)
const EMPTY_HEAD_RADIUS := 8.0
const EMPTY_SHOULDERS_CENTRE := Vector2(18.0, 40.0)
const EMPTY_SHOULDERS_RADIUS := Vector2(14.0, 14.0)

## Every face shares the side-view art (its frame table is read once).
static var _art: VersusArt

var team: int = 0
var star: bool = false:
	set(value):
		star = value
		queue_redraw()
var _texture: ImageTexture


func _init() -> void:
	custom_minimum_size = Vector2(AthleteHead.CROP)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Shows `look`'s head in team `for_team`'s jersey; null shows a free seat.
func show_look(look: AvatarLook, for_team: int) -> void:
	team = for_team
	_texture = null
	if look != null:
		if _art == null:
			_art = VersusArt.new()
		var image := AthleteHead.image(_art, look, team, team == 1)
		if team == 1:
			image.flip_x()
		_texture = ImageTexture.create_from_image(image)
	queue_redraw()


func is_empty() -> bool:
	return _texture == null


func texture() -> Texture2D:
	return _texture


func _draw() -> void:
	var corner := ((size - Vector2(AthleteHead.CROP)) / 2.0).round()
	if _texture != null:
		draw_texture(_texture, corner)
	else:
		_dotted_arc(corner + EMPTY_HEAD_CENTRE, Vector2.ONE * EMPTY_HEAD_RADIUS, 0.0, TAU, 24)
		_dotted_arc(corner + EMPTY_SHOULDERS_CENTRE, EMPTY_SHOULDERS_RADIUS, PI, TAU, 16)
	if star:
		_draw_star(corner + Vector2(29.0, 1.0))


## Every other pixel along an elliptic arc: the dashed line of the Figma frame at the game's size.
func _dotted_arc(centre: Vector2, radius: Vector2, from: float, to: float, dots: int) -> void:
	for i in dots + 1:
		if i % 2 == 1:
			continue
		var angle := lerpf(from, to, float(i) / dots)
		var at := (centre + Vector2(cos(angle) * radius.x, sin(angle) * radius.y)).floor()
		draw_rect(Rect2(at, Vector2.ONE), INK)


## A 7 x 7 star badge (gold, outlined) at `at`, its top-left corner.
func _draw_star(at: Vector2) -> void:
	var rows: PackedStringArray = ["...#...", "..#o#..", "##ooo##", "#ooooo#", ".#ooo#.", "#o#.#o#", "#.....#"]
	for y in rows.size():
		for x in rows[y].length():
			var c := rows[y][x]
			if c != ".":
				draw_rect(Rect2(at + Vector2(x, y), Vector2.ONE), INK if c == "#" else STAR)
