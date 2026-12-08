class_name AthleteFigure
extends Control
## A look's whole side-view athlete standing at x1 (AthleteHead.figure: idle frame 0, the size it has in a match) on a
## small shadow, in Đội Đỏ's jersey: the Thể thao preview of the character creator and the wardrobe (character sync
## S1/S2). Its feet stand `feet_margin` above the bottom edge, centred. Presentation only.

const SHADOW := Color(0.133, 0.125, 0.204, 0.35)
## The shadow under the feet: one row per entry, its half width.
const SHADOW_ROWS: PackedInt32Array = [7, 10, 7]

## Every figure shares the side-view art (its frame table is read once).
static var _art: VersusArt

## Rows between the feet and the bottom edge.
@export var feet_margin: float = 4.0
## Wears the look's own top and bottom instead of the jersey (the wardrobe's preview, char_athlete_outfit_v01).
@export var outfit: bool = false
var _texture: ImageTexture


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_look(look: AvatarLook, team: int = 0) -> void:
	if _art == null:
		_art = VersusArt.new()
	_texture = ImageTexture.create_from_image(AthleteHead.figure(_art, look, team, outfit))
	queue_redraw()


func texture() -> Texture2D:
	return _texture


## Where the feet stand in this control.
func feet() -> Vector2:
	return Vector2(roundf(size.x / 2.0), size.y - feet_margin)


func _draw() -> void:
	if _texture == null:
		return
	var at := feet()
	for row in SHADOW_ROWS.size():
		var half := SHADOW_ROWS[row]
		draw_rect(Rect2(at.x - half, at.y - 1 + row, half * 2, 1), SHADOW)
	draw_texture(_texture, at - AthleteHead.figure_feet(_art))
