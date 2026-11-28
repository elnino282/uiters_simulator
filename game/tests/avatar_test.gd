extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/avatar_test.gd
## G4 avatars: the catalog generated with the paperdoll art, AvatarLook (JSON, strict and lenient, locked options,
## random), the Paperdoll (layers, colours, frames, lanyard, the freshman cap accessory of G5b), student NPCs drawn
## as paperdolls, the remote player's look, and the majors list.

const CATALOG := "res://data/avatar/avatar_catalog.tres"
const MAJORS := "res://data/avatar/majors.tres"
const PAPERDOLL := "res://scenes/characters/paperdoll.tscn"
const SHEET := Vector2(112, 128)

var catalog: AvatarCatalog


func run_tests() -> void:
	catalog = load(CATALOG) as AvatarCatalog
	_test_catalog()
	_test_look()
	await _test_paperdoll()
	await _test_npc_and_remote()
	_test_majors()


func _test_catalog() -> void:
	check(catalog != null, "The avatar catalog loads")
	# Tops: the creator's three, the UIT polo and the seven G12 milestone tops (PD-076).
	var counts := {&"skin": 3, &"hair_style": 6, &"hair_colour": 6, &"top": 11, &"bottom": 2}
	for kind: StringName in counts:
		var options := catalog.options(kind)
		check_eq(options.size(), counts[kind], "GDD §5 level 2: %s options" % kind)
		var ids := options.map(func(o: AvatarOption) -> StringName: return o.id)
		check_eq(ids.size(), Array(ids).filter(func(i: StringName) -> bool: return ids.count(i) == 1).size(), kind + " IDs are unique")
		for option in options:
			check(not option.display_name.is_empty(), "%s %s has a Vietnamese name" % [kind, option.id])
			if kind in [&"hair_style", &"top", &"bottom"]:
				check(option.texture != null and option.texture.get_size() == SHEET, "%s %s has a 7 x 4 sheet of 16x32" % [kind, option.id])
			else:
				check_eq(option.ramp.size(), 4, "%s %s has a 4-step ramp" % [kind, option.id])
	check(catalog.body.get_size() == SHEET and catalog.lanyard.get_size() == SHEET, "Body and lanyard sheets")
	check(catalog.skin_key.size() == 4 and catalog.hair_key.size() == 4, "Key ramps for the palette swap")
	check_eq(catalog.skin_key, catalog.find(&"skin", &"skin_light").ramp, "The light skin ramp is the key the art is drawn with")
	check_eq(catalog.hair_key, catalog.find(&"hair_colour", &"hair_brown").ramp, "The brown hair ramp is the hair key")
	var polo := catalog.find(&"top", &"uit_polo")
	check(polo != null and polo.locked, "The UIT polo is locked (given at Tòa A, G5)")
	check(not catalog.choosable(&"top").has(polo), "and not offered by the creator")
	check_eq(catalog.choosable(&"top").size(), 3, "The creator offers three tops; the G12 ones are locked")
	check_eq(catalog.accessories.map(func(o: AvatarOption) -> String: return o.display_name).slice(0, 3), ["Tai nghe", "Băng đô", "Mũ tân SV"], "Figma's locked accessories")
	check_eq(catalog.accessories.map(func(o: AvatarOption) -> String: return String(o.id)).slice(3), ["helmet_uit", "grad_cap", "santa_hat"], "then the G12 hats (the Mũ slot, PD-076)")
	check(catalog.bags.size() == 2 and catalog.helds.size() == 3 and catalog.cards.size() == 2, "G12d: two backpacks, three held items, two cards")
	check(catalog.bags.all(func(o: AvatarOption) -> bool: return o.locked and o.texture != null) and catalog.find(&"card", &"intern").locked
			and not catalog.find(&"card", &"student").locked, "all locked but the student card, each with a sheet")
	var gown := catalog.find(&"top", &"grad_gown")
	check(gown != null and gown.full_body and gown.locked, "The bachelor's gown is a locked full-body top")
	check(catalog.accessories.all(func(o: AvatarOption) -> bool: return o.locked and o.unlock_hint.begins_with("Khóa · ")), "each with its unlock hint")
	var cap := catalog.find(&"accessory", &"freshman_cap")
	check(cap != null and cap.texture != null and cap.texture.get_size() == SHEET, "The freshman cap has a 7 x 4 sheet (G5b)")
	check_eq(cap.unlock_hint if cap != null else "", "Khóa · Nhận ở tòa A", "Its hint names Tòa A (Figma 56:85, G5b)")
	var headband := catalog.find(&"accessory", &"headband")
	check(headband != null and headband.texture != null and headband.texture.get_size() == SHEET, "The headband has a 7 x 4 sheet (G6b)")
	check_eq(headband.unlock_hint if headband != null else "", "Khóa · 20 quả bóng rổ", "Its hint names the 20 makes")
	check(AvatarCatalog.KINDS.has(&"accessory") and catalog.options(&"accessory") == catalog.accessories, "Accessory is a look kind")
	check(catalog.choosable(&"accessory").is_empty(), "and no accessory is offered by the creator")
	check_eq(catalog.find(&"hair_colour", &"hair_black").swatch().to_html(false), "2b1d2a", "Figma swatch: black hair")
	check_eq(catalog.find(&"skin", &"skin_tan").swatch().to_html(false), "b9775a", "Figma swatch: tan skin")


func _test_look() -> void:
	var look := AvatarLook.new()
	check_eq(look.get_id(&"hair_colour"), &"hair_black", "Default: black hair")
	look.set_id(&"hair_style", &"bun")
	look.lanyard = true
	var copy := AvatarLook.from_json(look.to_json(), catalog)
	check(copy.equals(look), "JSON round trip")
	var lenient := AvatarLook.from_json('{"hair_style":"mohawk","top":"hoodie"}', catalog)
	check(lenient.get_id(&"hair_style") == &"short" and lenient.get_id(&"top") == &"hoodie", "Lenient: unknown IDs fall back, known ones stay")
	check(AvatarLook.from_json("not json", catalog).equals(AvatarLook.new()), "Lenient: bad JSON gives the default look")
	check(AvatarLook.from_json('{"hair_style":"mohawk"}', catalog, true) == null, "Strict: an unknown ID is refused")
	var full := AvatarLook.new().to_json()
	check(AvatarLook.from_json(full.replace("tee", "uit_polo"), catalog, true) == null, "Strict: the polo needs to be owned")
	var owned: Array[StringName] = [&"uit_polo"]
	check(AvatarLook.from_json(full.replace("tee", "uit_polo"), catalog, true, owned) != null, "and is allowed once owned")
	check(AvatarLook.from_json(full, catalog, true) != null and AvatarLook.new().get_id(&"accessory") == &"", "No accessory is valid, and the default")
	var capped := full.replace('"accessory":""', '"accessory":"freshman_cap"')
	check(AvatarLook.from_json(capped, catalog, true) == null, "Strict: the cap needs to be owned")
	var cap_owned: Array[StringName] = [&"freshman_cap"]
	check_eq(AvatarLook.from_json(capped, catalog, true, cap_owned).get_id(&"accessory"), &"freshman_cap", "and is allowed once owned")
	var old_look := AvatarLook.from_json(full.replace('"accessory":"",', ""), catalog, true)
	check(old_look != null and old_look.get_id(&"accessory") == &"", "A G4 look without the key passes and wears nothing")
	check_eq(AvatarLook.from_json(full.replace("tee", "uit_polo"), catalog).get_id(&"top"), &"uit_polo", "Lenient: a stored polo is drawn (the server gave it)")
	var given := AvatarLook.new()
	var inventory := InventorySystem.new(GameState.new(), [load("res://data/items/item_student_card.tres"), load("res://data/items/item_uit_shirt.tres"), load("res://data/items/item_freshman_cap.tres")] as Array[ItemDefinition])
	check(given.receive_item(GameState.STUDENT_CARD, inventory, catalog) and given.lanyard, "receive_item: the card brings the lanyard")
	check(given.receive_item(&"item_uit_shirt", inventory, catalog) and given.get_id(&"top") == &"uit_polo", "the shirt puts the UIT polo on")
	check(not given.receive_item(&"item_freshman_cap", inventory, catalog), "the cap changes nothing until the wardrobe (G5b)")
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var all_valid := true
	for i in 50:
		var random := AvatarLook.random(catalog, rng)
		all_valid = all_valid and AvatarLook.from_json(random.to_json(), catalog, true) != null
	check(all_valid, "Random looks are always valid and never locked")


func _test_paperdoll() -> void:
	var doll := (load(PAPERDOLL) as PackedScene).instantiate() as Paperdoll
	root.add_child(doll)
	await ticks(1)
	var look := AvatarLook.from_json('{"skin":"skin_tan","hair_style":"long","hair_colour":"hair_red","top":"shirt","bottom":"kaki"}', catalog)
	doll.apply(look)
	check_eq(doll.layer_texture(&"hair"), catalog.find(&"hair_style", &"long").texture, "Hair layer follows the look")
	check_eq(doll.layer_texture(&"top"), catalog.find(&"top", &"shirt").texture, "Top layer")
	check_eq(doll.layer_texture(&"bottom"), catalog.find(&"bottom", &"kaki").texture, "Bottom layer")
	check(doll.layer_texture(&"lanyard") == null, "No lanyard without the student card")
	var shader := doll.material as ShaderMaterial
	check_eq(shader.get_shader_parameter(&"skin_to"), catalog.find(&"skin", &"skin_tan").ramp, "Skin ramp goes to the shader")
	check_eq(shader.get_shader_parameter(&"hair_to"), catalog.find(&"hair_colour", &"hair_red").ramp, "Hair ramp goes to the shader")
	check_eq(shader.get_shader_parameter(&"skin_from"), catalog.skin_key, "Key skin ramp is swapped")
	var other := (load(PAPERDOLL) as PackedScene).instantiate() as Paperdoll
	root.add_child(other)
	await ticks(1)
	check(other.material != doll.material, "Each paperdoll has its own colours")
	look.lanyard = true
	doll.apply(look)
	check_eq(doll.layer_texture(&"lanyard"), catalog.lanyard, "The lanyard shows with the card")
	check(doll.layer_texture(&"accessory") == null, "No accessory layer without one")
	look.set_id(&"accessory", &"freshman_cap")
	doll.apply(look)
	check_eq(doll.layer_texture(&"accessory"), catalog.find(&"accessory", &"freshman_cap").texture, "The cap shows when worn")
	var layers := doll.get_children().filter(func(n: Node) -> bool: return n is Sprite2D)
	check_eq(layers.map(func(n: Node) -> String: return n.name), ["Body", "Bottom", "Top", "Lanyard", "Bag", "Held", "Hair", "Accessory"], "Layers draw body, bottom, top, lanyard, bag, held, hair, accessory")
	var g12 := AvatarLook.new()
	g12.set_id(&"top", &"grad_gown")
	g12.set_id(&"bag", &"uit_red")
	g12.set_id(&"held", &"diploma")
	g12.set_id(&"card", &"intern")
	g12.lanyard = true
	doll.apply(g12)
	check(doll.layer_texture(&"bottom") == null, "A full-body top hides the bottom (G12d)")
	check(doll.layer_texture(&"bag") == catalog.find(&"bag", &"uit_red").texture and doll.layer_texture(&"held") == catalog.find(&"held", &"diploma").texture,
			"The backpack and the held item show")
	check_eq(doll.layer_texture(&"lanyard"), catalog.find(&"card", &"intern").texture, "and the intern card on the lanyard")
	doll.apply(look)
	check(layers.all(func(s: Sprite2D) -> bool: return s.offset == Vector2(-8, -24) and s.hframes == 7 and s.vframes == 4), "Feet on the origin, 7 x 4 frames")
	check_eq(doll.texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST, "Nearest filtering even inside UI viewports")
	doll.update_motion(Vector2.LEFT, Vector2.LEFT * 100)
	check(doll.facing == &"left" and doll.walking, "Walking left")
	check(doll.current_frame() >= 7 and doll.current_frame() < 14 and doll.current_column() in Paperdoll.WALK_COLUMNS, "Left row, a walk column")
	await ticks(20)
	var seen := {}
	for i in 16:
		seen[doll.current_column()] = true
		await ticks(1)
	check(seen.size() >= 3, "The walk cycles through its poses (%s)" % [seen.keys()])
	doll.update_motion(Vector2.ZERO, Vector2.ZERO)
	check(not doll.walking and doll.current_column() in [0, 1], "Stopping idles, facing kept (%s)" % doll.facing)
	doll.update_motion(Vector2(1, 1), Vector2(1, 1))
	check_eq(doll.facing, &"right", "Diagonal ties face sideways")
	doll.set_facing(&"up")
	check_eq(doll.current_frame() / Paperdoll.COLUMNS, 3, "Facing up uses the back row")
	doll.sitting = true
	check_eq(doll.current_column(), Paperdoll.SIT_COLUMN, "Sitting uses the sit column")
	doll.queue_free()
	other.queue_free()
	await ticks(1)


func _test_npc_and_remote() -> void:
	var npc := (load("res://scenes/npc/npc.tscn") as PackedScene).instantiate() as NPC
	npc.definition = load("res://data/npcs/npc_student_binh.tres")
	root.add_child(npc)
	await ticks(1)
	var doll := npc.get_node_or_null("Paperdoll") as Paperdoll
	check(doll != null and not (npc.get_node("AnimatedSprite2D") as CanvasItem).visible, "Bình is drawn as a paperdoll")
	check(doll != null and doll.look.get_id(&"hair_style") == &"side_part", "with his look from the definition")
	check_eq(npc.interactable.marker_height, Paperdoll.HEAD_TOP + 4.0, "His marker floats over the taller head")
	check_eq(doll.facing if doll != null else &"", &"down", "and faces his definition's direction")
	npc.queue_free()
	var remote := (load("res://scenes/net/remote_player.tscn") as PackedScene).instantiate() as RemotePlayer
	remote.avatar_json = '{"hair_style":"ponytail","hair_colour":"hair_dark_brown"}'
	root.add_child(remote)
	await ticks(1)
	check_eq(remote.paperdoll().look.get_id(&"hair_style"), &"ponytail", "A remote player draws the look sent with its spawn")
	check_eq(remote.overhead().position, Vector2(0, -Paperdoll.HEAD_TOP), "Its labels sit on the 32 px head")
	remote.avatar_json = '{"hair_style":"bun"}'
	check_eq(remote.paperdoll().look.get_id(&"hair_style"), &"bun", "and follows a later change")
	remote.queue_free()
	await ticks(1)


func _test_majors() -> void:
	var majors := load(MAJORS) as MajorList
	check_eq(majors.ids.size(), 12, "12 UIT majors (international joint programmes left out)")
	check(majors.names.size() == majors.ids.size() and majors.short_names.size() == majors.ids.size(), "Every major has a name and a short name")
	check(majors.source_url.begins_with("https://tuyensinh.uit.edu.vn") and not majors.checked_on.is_empty(), "The list names its source and date")
	check_eq(majors.short_name_of(&"major_se"), "Kỹ thuật PM", "Figma's short name for Kỹ thuật Phần mềm")
	for i in majors.ids.size():
		# The card's major selector: 148 px inside the panel, minus two 22 px arrows, two 4 px gaps and the slot's margins.
		check(text_width(majors.short_names[i]) <= 88.0, "Short name fits the selector: " + majors.short_names[i])
