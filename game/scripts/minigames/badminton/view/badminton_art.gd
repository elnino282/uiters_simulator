class_name BadmintonArt
extends VersusArt
## The art of UIT Badminton (PD-074), read from data like the other side-view games: the court set
## (side_court_v01.json: the backdrop shared with the basketball court, the badminton court, the net's two layers, the
## racket and the shuttle in 16 directions, shadows and FX; art_source/bd_side_v01/court) and the badminton moves of
## the v02 athlete (athlete_bd_frames.json; art_source/bd_side_v01/athlete). Same layout, layers and look swap as
## VersusArt's athlete; each frame also names the racket frame to lay on its hand.

const BADMINTON_COURT := "res://data/minigames/badminton/side_court_v01.json"
const BADMINTON_FRAMES := "res://data/minigames/badminton/athlete_bd_frames.json"
## The racket and the shuttle are drawn pointing one of this many ways (no sprite is turned freely).
const DIRECTIONS := 16


func _init() -> void:
	super()
	court = _read(BADMINTON_COURT)
	frames = _read(BADMINTON_FRAMES)


## The frame of the racket or shuttle sheet that points along `heading` (screen axes, facing right).
static func direction(heading: Vector2) -> int:
	return posmod(roundi(heading.angle() / (TAU / DIRECTIONS)), DIRECTIONS)


## The racket frame of frame `index` of `anim_name`.
func racket(anim_name: StringName, index: int) -> int:
	var frames_of: Array = anim(anim_name).get("racket", [])
	return int(frames_of[clampi(index, 0, frames_of.size() - 1)]) if not frames_of.is_empty() else 0


## Draws frame `index` of court part `id` on `canvas` with the part's pivot, anchor or centre on `at`.
func draw_part(canvas: CanvasItem, id: String, index: int, at: Vector2, tint: Color = Color.WHITE) -> void:
	var entry := part(id)
	var sheet := part_texture(id)
	if sheet == null:
		return
	var region := part_region(id, index)
	var hold := vector(entry.get("pivot", entry.get("anchor", entry.get("centre", [0, 0]))))
	canvas.draw_texture_rect_region(sheet, Rect2((at - hold).round(), region.size), region, tint)
