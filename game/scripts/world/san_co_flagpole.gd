class_name SanCoFlagpole
extends StaticBody2D
## One Sân cờ flagpole (display only): a steel pole sprite and, unless the pole is bare, a waving flag hung from the
## hoist under the finial. The line-up (bare, white, national, UIT, bare; centre pole tallest) is set per instance in
## main.tscn. `wave_phase` starts each flag at a different point of its loop so the flags do not flap in step.

const POLE_TEXTURE: Texture2D = preload("res://assets/campus/landscape/uit_flagpole_v02.png")
const TALL_POLE_TEXTURE: Texture2D = preload("res://assets/campus/landscape/uit_flagpole_tall_v02.png")
## Pole art: the shaft is at columns 3-4 of the 7 px sprite, the flag hoist starts at row 5 (draw_flagpole_v02.py).
const POLE_OFFSET_X: int = -4
const HOIST_COLUMN: int = 5
const HOIST_ROW: int = 5
## Flag sheets leave 3 rows above the cloth for wave crests.
const FLAG_MARGIN_Y: int = 3

## Flag animation in uit_flags_v02_frames.tres: &"vn", &"uit" or &"emblem"; empty for a bare pole.
@export var flag: StringName = &""
@export var tall: bool = false
@export_range(0.0, 1.0) var wave_phase: float = 0.0

@onready var _pole: Sprite2D = $Pole
@onready var _flag: AnimatedSprite2D = $Flag


func _ready() -> void:
	var texture := TALL_POLE_TEXTURE if tall else POLE_TEXTURE
	_pole.texture = texture
	_pole.offset = Vector2(POLE_OFFSET_X, -texture.get_height())
	_flag.visible = flag != &""
	if not _flag.visible:
		return
	_flag.position = Vector2(POLE_OFFSET_X + HOIST_COLUMN, -texture.get_height() + HOIST_ROW - FLAG_MARGIN_Y)
	_flag.play(flag)
	var count := _flag.sprite_frames.get_frame_count(flag)
	var start := wave_phase * count
	_flag.set_frame_and_progress(int(start) % count, fposmod(start, 1.0))


func pole_height() -> int:
	return _pole.texture.get_height()
