class_name VersusHoop
extends Node2D
## One hoop of the versus court on screen (G8): this node stands on the pole's foot (for the Y-sort); the rim is
## drawn at its height above the court. `side` is +1 for the hoop at +x. From the court set's sprite (drawn for the
## left end and mirrored for the right) when there is one, else a greybox pole, board and rim.

const INK := Color("222034")
const PANEL := Color("eee5cf")
const RIM := Color("c46c56")
## The pole stands this far behind the rim.
const POLE_BACK := 30.0

var art: VersusArt
var params: MatchParams
var side: int = 1


func setup(match_params: MatchParams, versus_art: VersusArt, hoop_side: int) -> void:
	params = match_params
	art = versus_art
	side = hoop_side
	position = Vector2(params.rim_x(side) + side * POLE_BACK, 0)
	queue_redraw()


func _draw() -> void:
	if params == null:
		return
	var texture := art.court_texture("versus_hoop_v01.png") if art != null else null
	var hoop: Dictionary = art.court.get("hoop", {}) if art != null else {}
	if texture != null and hoop.has("base"):
		var base := Vector2(float(hoop.base[0]), float(hoop.base[1]))
		# Drawn for the left end; the right end is its mirror image about the pole's foot.
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(-side, 1.0))
		draw_texture(texture, -base)
		draw_set_transform(Vector2.ZERO)
		return
	var rim_z := params.ball.rim_z
	draw_rect(Rect2(-2, -rim_z - 26.0, 4, rim_z + 26.0), INK)
	draw_rect(Rect2(-side * 6.0 - 3.0, -rim_z - 30.0, 6, 40), PANEL)
	draw_rect(Rect2(-side * 6.0 - 3.0, -rim_z - 30.0, 6, 40), INK, false, 1.0)
	draw_set_transform(Vector2(-side * POLE_BACK, -rim_z), 0.0, Vector2(1.0, 0.4))
	draw_arc(Vector2.ZERO, params.ball.rim_radius, 0.0, TAU, 24, RIM, 3.0)
	draw_set_transform(Vector2.ZERO)
