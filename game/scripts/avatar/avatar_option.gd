class_name AvatarOption
extends Resource
## One choice of the character creator or wardrobe (G4, G12d, PD-078): a hair style, hair colour, skin tone, glasses,
## top, bottom, hat, backpack, held prop or lanyard card. Read-only at runtime.
## Visual sheets are 12 x 4 frames of 24x32 (char_paperdoll_v03); colour options carry a 4-step ramp.

@export var id: StringName
@export var display_name: String
## A sheet of 12 x 4 frames of 24x32 (paperdoll layer), or null for a colour option.
@export var texture: Texture2D
## Dedicated 24x24 icon for the wardrobe grid and reward popups.
@export var icon: Texture2D
@export var ramp: PackedColorArray = PackedColorArray()
## Not offered when creating a character: given by a quest (the UIT polo, G5) or a progression milestone.
@export var locked: bool = false
## Why a locked option is locked, as shown on the creator ("Khóa · Piano hạng A").
@export var unlock_hint: String = ""
## A top that covers the bottom too (the bachelor's gown, G12d).
@export var full_body: bool = false
## Worn exclusively by campus role NPCs (guard uniform, lecturer blazer); hidden from player creator and wardrobe.
@export var npc_only: bool = false


## The swatch colour of a colour option (its base step).
func swatch() -> Color:
	return ramp[1] if ramp.size() > 1 else Color.WHITE
