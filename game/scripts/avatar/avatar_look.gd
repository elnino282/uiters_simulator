class_name AvatarLook
extends RefCounted
## What a player looks like (G4): one option ID per kind (the accessory may be empty: none worn, G5b), plus the
## lanyard that comes with the student card (G5).
## On the server only ServerProgress sets the lanyard and the clothes given in the first quest.
## Stored on the server as `players.avatar_json` (PD-048) and sent with each player's spawn (PD-047). Pure data:
## AvatarCatalog says which IDs exist; Paperdoll draws it.

const DEFAULTS := {
	&"skin": &"skin_light", &"hair_style": &"short", &"hair_colour": &"hair_black", &"top": &"tee", &"bottom": &"jeans",
	&"accessory": &"", &"bag": &"", &"held": &"", &"card": &"",
}

var ids: Dictionary = DEFAULTS.duplicate()
## Worn once the player has the student card; only the server sets it.
var lanyard: bool = false
## The title chosen in the wardrobe (G12b, PD-076): TitleRules.AUTO, a temporary title or a title item ID. Written to
## JSON only when it is not AUTO, so older looks read and write the same.
var title: StringName = TitleRules.AUTO


func get_id(kind: StringName) -> StringName:
	return ids.get(kind, DEFAULTS.get(kind, &""))


func set_id(kind: StringName, id: StringName) -> void:
	ids[kind] = id


func duplicate_look() -> AvatarLook:
	var copy := AvatarLook.new()
	copy.ids = ids.duplicate()
	copy.lanyard = lanyard
	copy.title = title
	return copy


func equals(other: AvatarLook) -> bool:
	return other != null and other.ids == ids and other.lanyard == lanyard and other.title == title


func to_json() -> String:
	var data := {}
	for kind: StringName in AvatarCatalog.KINDS:
		data[String(kind)] = String(get_id(kind))
	data["lanyard"] = lanyard
	if title != TitleRules.AUTO:
		data["title"] = String(title)
	return JSON.stringify(data)


## Receiving item `item_id` (G5, GDD §2a): the student card brings the lanyard, and the clothes an item unlocks (its
## avatar option, e.g. the UIT polo) are put on at once; an accessory (the freshman cap) is only unlocked: the player
## puts it on in the wardrobe. True if it changed.
func receive_item(item_id: StringName, inventory: InventorySystem, catalog: AvatarCatalog) -> bool:
	var before := to_json()
	if item_id == GameState.STUDENT_CARD:
		lanyard = true
	var item := inventory.definition(item_id)
	if item != null and not item.avatar_option.is_empty():
		for kind: StringName in AvatarCatalog.KINDS:
			if not AvatarCatalog.OPTIONAL_KINDS.has(kind) and catalog.find(kind, item.avatar_option) != null:
				set_id(kind, item.avatar_option)
	return to_json() != before


## A look from JSON. Lenient (default, for drawing a look the server stored): unknown or missing IDs fall back to the
## defaults, so an old save never breaks a spawn, and locked options are kept (the server gave them). Strict (the
## server checking a new profile): any unknown ID, or a locked option the player does not own, makes it null.
static func from_json(text: String, catalog: AvatarCatalog, strict: bool = false,
		owned: Array[StringName] = []) -> AvatarLook:
	var look := AvatarLook.new()
	var json := JSON.new()
	var data: Variant = json.data if not text.is_empty() and json.parse(text) == OK else null
	if not data is Dictionary:
		return null if strict else look
	for kind: StringName in AvatarCatalog.KINDS:
		var id := StringName(str(data.get(String(kind), "")))
		if id.is_empty() and AvatarCatalog.OPTIONAL_KINDS.has(kind):
			look.set_id(kind, id)
			continue
		var option := catalog.find(kind, id)
		if option == null or (strict and option.locked and not owned.has(id)):
			if strict:
				return null
			continue
		look.set_id(kind, id)
	look.lanyard = data.get("lanyard", false) == true
	var chosen := StringName(str(data.get("title", TitleRules.AUTO)))
	if strict and not TitleRules.is_valid_choice(chosen, owned):
		return null
	look.title = chosen if not chosen.is_empty() else TitleRules.AUTO
	return look


## A random look from the options a new character may pick (the creator's "Ngẫu nhiên").
static func random(catalog: AvatarCatalog, rng: RandomNumberGenerator) -> AvatarLook:
	var look := AvatarLook.new()
	for kind: StringName in AvatarCatalog.KINDS:
		var choices := catalog.choosable(kind)
		if not choices.is_empty() and not AvatarCatalog.OPTIONAL_KINDS.has(kind):
			look.set_id(kind, choices[rng.randi_range(0, choices.size() - 1)].id)
	return look
