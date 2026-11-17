class_name VersusCourt
extends Node2D
## The court of the versus match (G8, PD-045: its own scene, never the campus): the ground of a top-down 3/4 view
## whose origin is the middle of the court. A point (x, y, z) of the match is drawn at (x, y − z) here; the screen
## moves this node sideways to follow the ball (PD-053). It draws the backdrop beyond the far line and the floor
## with its lines, from the court set when it exists, else as greybox shapes (the Figma mock's wood and cream
## lines); the hoops, the athletes and the ball are Y-sorted children of `Sorted`.

const WOOD := Color("c98a52")
const WOOD_DARK := Color("b5733f")
const LINE := Color("eee5cf")
const SKY := Color("7fa0e6")
const INK := Color("222034")
const RIM := Color("e5ac69")
## How far beyond the lines the greybox floor reaches.
const APRON := 48.0
## The backdrop covers the screen rows above the floor (screen row 0 is y = −240 here).
const BACKDROP_TOP := -240.0
## Depth of the greybox floor (the side-view match has no y; G8R keeps this old drawing until SideCourt).
const HALF_WIDTH := 100.0

var params: MatchParams
var art: VersusArt


func _draw() -> void:
	if params == null:
		return
	# The match's x is the screen's x (G8R): the drawing below is about the court's centre.
	draw_set_transform(Vector2(params.court_centre_x, 0.0))
	var half := Vector2(params.half_length, HALF_WIDTH)
	var floor_texture := art.court_texture("versus_court_floor_v01.png") if art != null else null
	var backdrop := art.court_texture("versus_backdrop_v01.png") if art != null else null
	var far_edge := -half.y - 12.0
	if backdrop != null:
		var width := float(backdrop.get_width())
		var x := -half.x - APRON - 320.0
		while x < half.x + APRON + 320.0:
			draw_texture(backdrop, Vector2(x, far_edge - backdrop.get_height()))
			x += width
	else:
		draw_rect(Rect2(-half.x - APRON - 320.0, BACKDROP_TOP, (half.x + APRON + 320.0) * 2.0, far_edge - BACKDROP_TOP), WOOD_DARK)
	if floor_texture != null:
		var origin: Array = art.court.get("floor_origin", [floor_texture.get_width() / 2, 112])
		draw_texture(floor_texture, -Vector2(float(origin[0]), float(origin[1])))
		return
	draw_rect(Rect2(-half.x - APRON, far_edge, (half.x + APRON) * 2.0, half.y * 2.0 + 12.0 + 24.0), WOOD)
	for side: int in [-1, 1]:
		draw_rect(Rect2(Vector2(side * half.x - (0.0 if side < 0 else 90.0), -44.0), Vector2(90, 88)), WOOD_DARK)
	draw_rect(Rect2(-half, half * 2.0), LINE, false, 2.0)
	draw_line(Vector2(0, -half.y), Vector2(0, half.y), LINE, 2.0)
	draw_arc(Vector2.ZERO, 40.0, 0.0, TAU, 48, LINE, 2.0)
	for side: int in [-1, 1]:
		var hoop := Vector2(side * params.rim_offset_x, 0)
		draw_rect(Rect2(Vector2(side * half.x - (0.0 if side < 0 else 90.0), -44.0), Vector2(90, 88)), LINE, false, 2.0)
		# The three-point line: an arc round the rim, cut off where it meets the side lines.
		var reach := acos(clampf(half.y / params.three_point_distance, -1.0, 1.0))
		var facing := PI if side > 0 else 0.0
		draw_arc(hoop, params.three_point_distance, facing - (PI / 2.0 - reach), facing + (PI / 2.0 - reach), 48, LINE, 2.0)
		var corner := sqrt(maxf(params.three_point_distance * params.three_point_distance - half.y * half.y, 0.0))
		for edge: float in [-half.y, half.y]:
			draw_line(Vector2(side * half.x, edge), Vector2(hoop.x - side * corner, edge), LINE, 2.0)
