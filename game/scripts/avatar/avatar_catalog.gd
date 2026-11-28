class_name AvatarCatalog
extends Resource
## Every paperdoll choice (G4, GDD §5 level 2), in display order, with stable IDs. Read-only at runtime;
## game/data/avatar/avatar_catalog.tres is written by game/art_source/char_paperdoll_v02/make_paperdoll.py with the
## sheets, so colours and textures stay in step with the art. The sheets use SKIN_KEY and HAIR_KEY ramps, which the
## paperdoll shader replaces with the chosen skin tone and hair colour.

@export var body: Texture2D
@export var lanyard: Texture2D
@export var skin_key: PackedColorArray = PackedColorArray()
@export var hair_key: PackedColorArray = PackedColorArray()
@export var skin_tones: Array[AvatarOption] = []
@export var hair_styles: Array[AvatarOption] = []
@export var hair_colours: Array[AvatarOption] = []
@export var tops: Array[AvatarOption] = []
@export var bottoms: Array[AvatarOption] = []
## The wardrobe's Mũ slot (G5b; G12d keeps the kind ID "accessory" so saved looks read unchanged). Locked on the
## creator; the wardrobe offers the ones a player owns.
@export var accessories: Array[AvatarOption] = []
## G12d (PD-076): the Balo slot, the Cầm tay slot (one held item) and the Thẻ slot (the student card or the intern card
## on the lanyard; "" is the student card).
@export var bags: Array[AvatarOption] = []
@export var helds: Array[AvatarOption] = []
@export var cards: Array[AvatarOption] = []

const KINDS: Array[StringName] = [&"skin", &"hair_style", &"hair_colour", &"top", &"bottom", &"accessory", &"bag",
		&"held", &"card"]
## Kinds where an empty ID is valid: nothing worn (for the card: the student card).
const OPTIONAL_KINDS: Array[StringName] = [&"accessory", &"bag", &"held", &"card"]


func options(kind: StringName) -> Array[AvatarOption]:
	match kind:
		&"skin":
			return skin_tones
		&"hair_style":
			return hair_styles
		&"hair_colour":
			return hair_colours
		&"top":
			return tops
		&"bottom":
			return bottoms
		&"accessory":
			return accessories
		&"bag":
			return bags
		&"held":
			return helds
		&"card":
			return cards
	return []


## The options a new character may pick for `kind` (locked ones are left out).
func choosable(kind: StringName) -> Array[AvatarOption]:
	return options(kind).filter(func(o: AvatarOption) -> bool: return not o.locked)


func find(kind: StringName, id: StringName) -> AvatarOption:
	for option in options(kind):
		if option.id == id:
			return option
	return null
