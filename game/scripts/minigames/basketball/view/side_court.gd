class_name SideCourt
extends Node2D
## The court of the side-view versus match (G8R, PD-059; art v02): the court behind Toa C seen from the side, one
## fixed screen with both hoops at its edges. Two nodes of the screen use this script, split around the players so
## the ball drops through the net: BACK draws the background layers (sky, campus, the swaying tree crowns, the court,
## the pavement) and both hoops' back halves (post, board, the rim's far half, the net's back cords); FRONT draws
## the rims' near halves and the nets' front, which swish after a basket. Everything comes from VersusArt (the court
## set's positions are screen pixels); the screen advances the animation once per view tick (not during a hitstop).
## A `standalone` court is a backdrop of its own (the versus menus behind their dimming overlay): it loads the art
## itself and lets the trees sway with the frames.

enum Layer { BACK, FRONT }

## Which half of the court this node draws.
@export var layer: Layer = Layer.BACK
## A backdrop that sets itself up and animates itself (no match screen drives it).
@export var standalone: bool = false

var art: VersusArt
var feel: VersusFeel
## View ticks drawn so far (the tree sway).
var _ticks: int = 0
## Per hoop (0 left, 1 right): view ticks since its net began to swish, or -1 at rest.
var _swish: PackedInt32Array = PackedInt32Array([-1, -1])


func _ready() -> void:
	set_process(standalone)
	if standalone:
		setup(VersusArt.new(), VersusScreen.FEEL)


func _process(_delta: float) -> void:
	advance()


func setup(versus_art: VersusArt, versus_feel: VersusFeel) -> void:
	art = versus_art
	feel = versus_feel
	queue_redraw()


## The net of the hoop on `side` (+1 right, −1 left) swishes: a basket went in.
func swish(side: int) -> void:
	_swish[0 if side < 0 else 1] = 0
	queue_redraw()


## The hoop_front frame shown now for the hoop on `side`.
func net_frame(side: int) -> int:
	var entry := art.part("hoop_front")
	var age := _swish[0 if side < 0 else 1]
	var frames: Array = entry.get("swish_frames", [])
	if age < 0 or frames.is_empty():
		return int(entry.get("rest_frame", 0))
	return int(frames[mini(age / maxi(feel.swish_frame_ticks, 1), frames.size() - 1)])


## One view tick.
func advance() -> void:
	var before := _picture()
	_ticks += 1
	var entry := art.part("hoop_front") if art != null else {}
	var length := (entry.get("swish_frames", []) as Array).size() * (feel.swish_frame_ticks if feel != null else 1)
	for i in _swish.size():
		if _swish[i] >= 0:
			_swish[i] = _swish[i] + 1 if _swish[i] + 1 < length else -1
	if _picture() != before:
		queue_redraw()


## What _draw shows that changes with the ticks: the tree sway (BACK) or the two nets (FRONT).
func _picture() -> Array:
	if art == null or feel == null:
		return []
	if layer == Layer.BACK:
		return [_ticks / _sway_ticks()]
	return [net_frame(-1), net_frame(1)]


## View ticks a tree crown keeps one frame.
func _sway_ticks() -> int:
	return maxi(roundi(feel.tree_sway_seconds * 60.0), 1)


func _draw() -> void:
	if art == null:
		return
	if layer == Layer.BACK:
		for entry: Dictionary in art.court.get("layers", []):
			_draw_layer(entry)
		for side: int in [-1, 1]:
			_draw_hoop_part("hoop_back", side, 0)
	else:
		for side: int in [-1, 1]:
			_draw_hoop_part("hoop_front", side, net_frame(side))


func _draw_layer(entry: Dictionary) -> void:
	var sheet := art.texture(str(entry.get("path", "")))
	if sheet == null:
		return
	var at := VersusArt.vector(entry.get("position", [0, 0]))
	var count := int(entry.get("frames", 1))
	if count <= 1:
		draw_texture(sheet, at)
		return
	var size := VersusArt.vector(entry.frame)
	draw_texture_rect_region(sheet, Rect2(at, size), Rect2((_ticks / _sway_ticks()) % count * size.x, 0.0, size.x, size.y))


## A hoop sprite drawn for the left end; the right end is the same sprite flipped about its own width.
func _draw_hoop_part(id: String, side: int, frame: int) -> void:
	var sheet := art.part_texture(id)
	if sheet == null:
		return
	var entry := art.part(id)
	var region := art.part_region(id, frame)
	var at := VersusArt.vector(entry.get("left_position" if side < 0 else "right_position", [0, 0]))
	if side > 0 and bool(entry.get("right_flip_h", false)):
		draw_set_transform(at + Vector2(region.size.x, 0.0), 0.0, Vector2(-1.0, 1.0))
		draw_texture_rect_region(sheet, Rect2(Vector2.ZERO, region.size), region)
		draw_set_transform(Vector2.ZERO)
	else:
		draw_texture_rect_region(sheet, Rect2(at, region.size), region)
