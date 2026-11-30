class_name ItemDefinition
extends Resource
## One key item the player can own (PD-034). Read-only at runtime; ownership lives in GameState.items.

@export var item_id: StringName
@export var display_name: String
@export_multiline var description: String
## Null until approved item art exists; the bag then shows the name only.
@export var icon: Texture2D
## Clothes the player can put on from the bag (CHAPTER_1 step 6). GameState.outfit holds what is worn.
@export var wearable: bool = false
## The avatar option (AvatarCatalog ID) owning this item unlocks, e.g. the UIT polo or the freshman cap (G5); empty
## for items that are not clothes.
@export var avatar_option: StringName
## Where the item is received (the wardrobe's "Đã nhận" list, G5b), e.g. "Tòa A".
@export var received_at: String
## A title the player can choose to show over its name (G12b, PD-076), e.g. "Qua môn"; empty for other items.
@export var title_text: String
## A limited item of a seasonal event (G12e): the wardrobe marks it "Giới hạn".
@export var limited: bool = false
