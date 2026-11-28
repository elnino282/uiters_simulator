class_name AvatarOption
extends Resource
## One choice of the character creator (G4): a hair style, hair colour, skin tone, top, bottom or accessory.
## Read-only at runtime. Styles carry a 112x128 paperdoll sheet; colours carry the 4-step ramp that replaces the
## sheet's key ramp (hi, base, shade, deep).

@export var id: StringName
@export var display_name: String
## A sheet of 7 x 4 frames of 16x32 (paperdoll layer), or null for a colour.
@export var texture: Texture2D
@export var ramp: PackedColorArray = PackedColorArray()
## Not offered when creating a character: given by a quest (the UIT polo, G5) or an achievement (accessories).
@export var locked: bool = false
## Why a locked option is locked, as shown on the creator ("Khóa · Piano hạng A").
@export var unlock_hint: String = ""
## A top that covers the bottom too (the bachelor's gown, G12d).
@export var full_body: bool = false


## The swatch colour of a colour option (its base step).
func swatch() -> Color:
	return ramp[1] if ramp.size() > 1 else Color.WHITE
