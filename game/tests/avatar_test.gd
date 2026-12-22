extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/avatar_test.gd
## G4 / G12d / PD-078..080 avatars & items: 24x32 (12x4 = 288x128) paperdoll v04 sheets, separate `glasses` slot,
## direction-aware layer Z-order, 6-frame walk, blink, sit, raise_hand, item_overhead celebration, role NPCs with
## 48x48 portraits, ItemCatalog parity, Minigame headgear bridge, and the UIT majors list.

const CATALOG := "res://data/avatar/avatar_catalog.tres"
const ITEM_CATALOG := "res://data/items/item_catalog.tres"
const MAJORS := "res://data/avatar/majors.tres"
const PAPERDOLL := "res://scenes/characters/paperdoll.tscn"
const SHEET := Vector2(288, 128)

var catalog: AvatarCatalog


func run_tests() -> void:
	catalog = load(CATALOG) as AvatarCatalog
	_test_catalog()
	_test_item_catalog_and_portraits()
	_test_look()
	await _test_paperdoll()
	_test_paperdoll_fit()
	_test_feet_in_collision_box()
	await _test_npc_and_remote()
	_test_majors()


func _test_catalog() -> void:
	check(catalog != null, "The avatar catalog loads")
	var counts := {&"skin": 3, &"hair_style": 6, &"hair_colour": 6, &"glasses": 2, &"top": 11, &"bottom": 2}
	for kind: StringName in counts:
		var options := catalog.player_options(kind)
		check_eq(options.size(), counts[kind], "Player %s options count" % kind)
		var ids := options.map(func(o: AvatarOption) -> StringName: return o.id)
		check_eq(ids.size(), Array(ids).filter(func(i: StringName) -> bool: return ids.count(i) == 1).size(), kind + " IDs are unique")
		for option in options:
			check(not option.display_name.is_empty(), "%s %s has a Vietnamese name" % [kind, option.id])
			if kind in [&"hair_style", &"glasses", &"top", &"bottom"]:
				check(option.texture != null and option.texture.get_size() == SHEET, "%s %s has a 12 x 4 sheet of 24x32" % [kind, option.id])
				check(option.icon != null and option.icon.get_size() == Vector2(24, 24), "%s %s has a dedicated 24x24 icon" % [kind, option.id])
			else:
				check_eq(option.ramp.size(), 4, "%s %s has a 4-step ramp" % [kind, option.id])
	check(catalog.body.get_size() == SHEET and catalog.lanyard.get_size() == SHEET, "Body and lanyard sheets are 288x128")
	check(catalog.skin_key.size() == 4 and catalog.hair_key.size() == 4, "Key ramps for the palette swap")
	check_eq(catalog.skin_key, catalog.find(&"skin", &"skin_light").ramp, "The light skin ramp is the key the art is drawn with")
	check_eq(catalog.hair_key, catalog.find(&"hair_colour", &"hair_brown").ramp, "The brown hair ramp is the hair key")
	var polo := catalog.find(&"top", &"uit_polo")
	check(polo != null and polo.locked, "The UIT polo is locked (given at Tòa A, G5)")
	check(not catalog.choosable(&"top").has(polo), "and not offered by the creator")
	check_eq(catalog.choosable(&"top").size(), 3, "The creator offers three tops; the G12 ones are locked")
	check_eq(catalog.choosable(&"glasses").size(), 2, "Both glasses styles are unlocked for students")
	var player_accs := catalog.player_options(&"accessory")
	check_eq(player_accs.map(func(o: AvatarOption) -> String: return o.display_name).slice(0, 3), ["Tai nghe", "Băng đô", "Mũ tân SV"], "Figma's locked accessories")
	check_eq(player_accs.map(func(o: AvatarOption) -> String: return String(o.id)).slice(3), ["helmet_uit", "grad_cap", "santa_hat"], "then the G12 hats (the Mũ slot, PD-076)")
	check(catalog.player_options(&"bag").size() == 2 and catalog.player_options(&"held").size() == 3 and catalog.player_options(&"card").size() == 2,
			"G12d: two backpacks, three held items, two cards for players")
	check(catalog.player_options(&"bag").all(func(o: AvatarOption) -> bool: return o.locked and o.texture != null) and catalog.find(&"card", &"intern").locked
			and not catalog.find(&"card", &"student").locked, "all locked but the student card, each with a sheet")
	var gown := catalog.find(&"top", &"grad_gown")
	check(gown != null and gown.full_body and gown.locked, "The bachelor's gown is a locked full-body top")
	check(player_accs.all(func(o: AvatarOption) -> bool: return o.locked and o.unlock_hint.begins_with("Khóa · ")), "each player hat has its unlock hint")
	var cap := catalog.find(&"accessory", &"freshman_cap")
	check(cap != null and cap.texture != null and cap.texture.get_size() == SHEET, "The freshman cap has a 12 x 4 sheet (G5b)")
	check_eq(cap.unlock_hint if cap != null else "", "Khóa · Nhận ở tòa A", "Its hint names Tòa A (Figma 56:85, G5b)")
	var headband := catalog.find(&"accessory", &"headband")
	check(headband != null and headband.texture != null and headband.texture.get_size() == SHEET, "The headband has a 12 x 4 sheet (G6b)")
	check_eq(headband.unlock_hint if headband != null else "", "Khóa · 20 quả bóng rổ", "Its hint names the 20 makes")
	check(AvatarCatalog.KINDS.has(&"accessory") and AvatarCatalog.KINDS.has(&"glasses"), "Accessory and glasses are look kinds")
	check(catalog.choosable(&"accessory").is_empty(), "and no hat accessory is offered by the creator")
	check_eq(catalog.find(&"hair_colour", &"hair_black").swatch().to_html(false), "2b1d2a", "Figma swatch: black hair")
	check_eq(catalog.find(&"skin", &"skin_tan").swatch().to_html(false), "b9775a", "Figma swatch: tan skin")


func _test_item_catalog_and_portraits() -> void:
	var item_cat := load(ITEM_CATALOG) as ItemCatalog
	check(item_cat != null and item_cat.items.size() == 26, "ItemCatalog holds all 26 canonical items")
	var seen_ids := {}
	for item in item_cat.items:
		check(item != null and not seen_ids.has(item.item_id), "Unique ItemDefinition in ItemCatalog: %s" % [item.item_id if item != null else "null"])
		if item != null:
			seen_ids[item.item_id] = true
			check(item.icon != null and item.icon.get_size() == Vector2(24, 24), "%s has a 24x24 icon" % item.item_id)
	for npc_path: String in ["res://data/npcs/npc_gate_guard.tres", "res://data/npcs/npc_guide_an.tres", "res://data/npcs/npc_lecturer_bien.tres"]:
		var def := load(npc_path) as NPCDefinition
		check(def != null and not def.avatar_json.is_empty(), "%s uses the paperdoll" % npc_path)
		for expr: StringName in [&"default", &"happy", &"thinking"]:
			var ptex := def.portrait_for(expr) if def != null else null
			check(ptex != null and ptex.get_size() == Vector2(48, 48), "%s has 48x48 %s portrait" % [npc_path, expr])
	var mg_look := AvatarLook.new()
	mg_look.set_id(&"glasses", &"glasses_square")
	mg_look.set_id(&"accessory", &"helmet_uit")
	var entries := VersusArt.headgear_entries(mg_look)
	check_eq(entries.size(), 2, "VersusArt bridges both glasses and hat overlays into 64x96 sports minigames")


func _test_look() -> void:
	var look := AvatarLook.new()
	check_eq(look.get_id(&"hair_colour"), &"hair_black", "Default: black hair")
	check_eq(look.get_id(&"glasses"), &"", "Default: no glasses")
	look.set_id(&"hair_style", &"bun")
	look.set_id(&"glasses", &"glasses_round")
	look.lanyard = true
	var copy := AvatarLook.from_json(look.to_json(), catalog)
	check(copy.equals(look), "JSON round trip preserves glasses and hair")
	var lenient := AvatarLook.from_json('{"hair_style":"mohawk","top":"hoodie"}', catalog)
	check(lenient.get_id(&"hair_style") == &"short" and lenient.get_id(&"top") == &"hoodie" and lenient.get_id(&"glasses") == &"",
			"Lenient: unknown IDs fall back, missing glasses default to empty")
	check(AvatarLook.from_json("not json", catalog).equals(AvatarLook.new()), "Lenient: bad JSON gives the default look")
	check(AvatarLook.from_json('{"hair_style":"mohawk"}', catalog, true) == null, "Strict: an unknown ID is refused")
	var full := AvatarLook.new().to_json()
	check(AvatarLook.from_json(full.replace('"tee"', '"guard_uniform"'), catalog, true) == null, "Strict: NPC-only uniform is refused for players")
	check_eq(AvatarLook.from_json(full.replace('"tee"', '"guard_uniform"'), catalog, false).get_id(&"top"), &"guard_uniform", "Lenient: NPC draws guard uniform")
	check(AvatarLook.from_json(full.replace("tee", "uit_polo"), catalog, true) == null, "Strict: the polo needs to be owned")
	var owned: Array[StringName] = [&"uit_polo"]
	check(AvatarLook.from_json(full.replace("tee", "uit_polo"), catalog, true, owned) != null, "and is allowed once owned")
	check(AvatarLook.from_json(full.replace('"glasses":""', '"glasses":"glasses_square"'), catalog, true) != null, "Strict: unlocked glasses are allowed")
	var capped := full.replace('"accessory":""', '"accessory":"freshman_cap"')
	check(AvatarLook.from_json(capped, catalog, true) == null, "Strict: the cap needs to be owned")
	var cap_owned: Array[StringName] = [&"freshman_cap"]
	check_eq(AvatarLook.from_json(capped, catalog, true, cap_owned).get_id(&"accessory"), &"freshman_cap", "and is allowed once owned")
	var old_look := AvatarLook.from_json(full.replace('"accessory":"",', "").replace('"glasses":"",', ""), catalog, true)
	check(old_look != null and old_look.get_id(&"accessory") == &"" and old_look.get_id(&"glasses") == &"", "Old G4/G12 JSON without glasses passes cleanly")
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
	var look := AvatarLook.from_json('{"skin":"skin_tan","hair_style":"long","hair_colour":"hair_red","glasses":"glasses_square","top":"shirt","bottom":"kaki"}', catalog)
	doll.apply(look)
	check_eq(doll.layer_texture(&"hair"), catalog.find(&"hair_style", &"long").texture, "Hair layer follows the look")
	check_eq(doll.layer_texture(&"glasses"), catalog.find(&"glasses", &"glasses_square").texture, "Glasses layer follows the look")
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
	check_eq(doll.layer_texture(&"hair"), catalog.find(&"hair_style", &"long").capped, "and the hair under it is the capped sheet")
	look.set_id(&"accessory", &"headband")
	doll.apply(look)
	check_eq(doll.layer_texture(&"hair"), catalog.find(&"hair_style", &"long").texture, "A headband keeps the whole hair")
	look.set_id(&"accessory", &"freshman_cap")
	doll.apply(look)
	var layers := doll.get_children().filter(func(n: Node) -> bool: return n is Sprite2D)
	check_eq(layers.map(func(n: Node) -> String: return n.name), ["Body", "Bottom", "Top", "Lanyard", "Bag", "Held", "Hair", "Glasses", "Accessory"],
			"Layers draw body, bottom, top, lanyard, bag, held, hair, glasses, accessory")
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
	check(layers.all(func(s: Sprite2D) -> bool: return s.offset == Paperdoll.CELL_OFFSET and s.hframes == Paperdoll.COLUMNS and s.vframes == Paperdoll.ROWS),
			"Feet on the origin, 12 x 4 frames of 24x32")
	check_eq(doll.texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST, "Nearest filtering even inside UI viewports")
	doll.set_facing(&"up")
	check(doll.get_node("Bag").get_index() > doll.get_node("Hair").get_index(), "Facing up draws backpack above hair")
	doll.set_facing(&"left")
	check(doll.get_node("Held").get_index() > doll.get_node("Body").get_index(),
			"Facing left keeps the held prop in front (the left row mirrors the right one: the prop is in the near hand)")
	doll.set_facing(&"up")
	check(doll.get_node("Held").get_index() < doll.get_node("Body").get_index(), "Facing up tucks it behind the body")
	check(layers.all(func(s: Sprite2D) -> bool: return s.z_index == 0), "All avatar layers share the same world depth for Y-sort")
	doll.set_facing(&"left")
	doll.update_motion(Vector2.LEFT, Vector2.LEFT * 100)
	check(doll.facing == &"left" and doll.walking, "Walking left")
	check(doll.current_frame() >= Paperdoll.COLUMNS and doll.current_frame() < Paperdoll.COLUMNS * 2 and doll.current_column() in Paperdoll.WALK_COLUMNS, "Left row, a walk column")
	await ticks(20)
	var seen := {}
	for i in 24:
		seen[doll.current_column()] = true
		await ticks(1)
	check(seen.size() >= 4, "The 6-frame walk cycles smoothly through its poses (%s)" % [seen.keys()])
	# GF-07: the walk plays at WALK_FPS at full speed and slower with a half-pushed joystick (never below 35 %).
	check_eq(await _walk_frame_changes(doll, Vector2(120, 0)), 9, "At full speed the walk changes frame 9 times a second")
	var slow := await _walk_frame_changes(doll, Vector2(30, 0))
	check(slow >= 1 and slow <= 4, "At 30 px/s it changes frame at most 4 times a second (%d)" % slow)
	doll.update_motion(Vector2.ZERO, Vector2.ZERO)
	check(not doll.walking and doll.current_column() in [0, 1], "Stopping idles, facing kept (%s)" % doll.facing)
	doll.raising_hand = true
	check_eq(doll.current_column(), Paperdoll.RAISE_HAND_COLUMN, "raising_hand uses RAISE_HAND_COLUMN")
	doll.raising_hand = false
	var card_item := load("res://data/items/item_student_card.tres") as ItemDefinition
	doll.celebrate_item(card_item.icon, 0.5)
	check(doll.is_celebrating() and doll.current_column() == Paperdoll.ITEM_OVERHEAD_COLUMN, "celebrate_item shows ITEM_OVERHEAD_COLUMN")
	var icon := doll.get_node("OverheadItem") as Sprite2D
	check(not icon.z_as_relative and icon.z_index > 100, "The celebrated item draws above the name tag (OverheadLabels, z 100)")
	doll.update_motion(Vector2.RIGHT, Vector2.RIGHT * 100)
	check(not doll.is_celebrating(), "Moving cancels item celebration immediately without locking controls")
	doll.update_motion(Vector2.ZERO, Vector2.ZERO)
	doll.update_motion(Vector2(1, 1), Vector2(1, 1))
	check_eq(doll.facing, &"right", "Diagonal ties face sideways")
	doll.set_facing(&"up")
	check_eq(doll.current_frame() / Paperdoll.COLUMNS, 3, "Facing up uses the back row")
	doll.sitting = true
	check_eq(doll.current_column(), Paperdoll.SIT_COLUMN, "Sitting uses the sit column")
	await ticks(1)
	var body := doll.get_node("Body") as Sprite2D
	check_eq(body.frame, doll.current_frame(), "The layers show the sit frame")
	# Marks the layer with another frame: a doll that set its layers every frame would put the sit frame back.
	body.frame = 0
	await ticks(10)
	check_eq(body.frame, 0, "A character sitting still does not set its layers again every frame (PERF-06)")
	doll.set_facing(&"down")
	check_eq(body.frame, doll.current_frame(), "A new facing sets them")
	check(doll.get_node("Bag").get_index() < doll.get_node("Hair").get_index(), "and the layer order of that row")
	doll.queue_free()
	other.queue_free()
	await ticks(1)


## Starts a walk at `velocity` and counts the walk-frame changes over one second (60 ticks at --fixed-fps 60).
func _walk_frame_changes(doll: Paperdoll, velocity: Vector2) -> int:
	doll.update_motion(Vector2.ZERO, Vector2.ZERO)
	doll.update_motion(velocity.normalized(), velocity)
	var changes := 0
	var column := doll.current_column()
	for i in 60:
		await ticks(1)
		if doll.current_column() != column:
			changes += 1
			column = doll.current_column()
	return changes


## The art's rules, checked on the sheets' pixels: no hair, glasses or hat covers a raised arm; facing down, the pixels beside
## the eyes are never the hair's outline; every hat that covers the hair has a capped sheet under it with nothing above
## the hat, and no capped sheet keeps hair above the hat line.
func _test_paperdoll_fit() -> void:
	var body := catalog.body.get_image()
	var ink := Color("222034")
	var gear: Array[Image] = []
	var hairs: Dictionary[StringName, AvatarOption] = {}
	for option in catalog.player_options(&"hair_style"):
		hairs[option.id] = option
		gear.append(option.texture.get_image())
		gear.append(option.capped.get_image())
	for option in catalog.player_options(&"glasses") + catalog.player_options(&"accessory"):
		gear.append(option.texture.get_image())
	# Raised arms: above the shoulders (y < 14) and clear of the head and its outline (x <= 5 or x >= 18), the body's
	# pixels are the arm.
	var covered := 0
	for column: int in [Paperdoll.RAISE_HAND_COLUMN, Paperdoll.ITEM_OVERHEAD_COLUMN]:
		for row in Paperdoll.ROWS:
			for y in 14:
				for x in Paperdoll.CELL_SIZE.x:
					# Seen from the side only the front side holds the arm (the back one is the ear, under the hair).
					if (x > 5 and x < 18) or (row == 1 and x >= 18) or (row == 2 and x <= 5):
						continue
					var at := Vector2i(column * 24 + x, row * 32 + y)
					if body.get_pixelv(at).a < 0.5:
						continue
					for img in gear:
						covered += int(img.get_pixelv(at).a > 0.5)
	check_eq(covered, 0, "No hair, glasses or hat covers a raised arm")
	# Facing down, idle: the eyes are at x 9 and 14 (rows 9 and 10); x 8 and 15 stay skin down to the chin (row 12).
	var crowding: Array[StringName] = []
	for id: StringName in hairs:
		var hair := hairs[id].texture.get_image()
		for x in [8, 15]:
			for y in range(7, 13):
				var c := hair.get_pixel(x, y)
				if c.a > 0.5 and c.is_equal_approx(ink):
					crowding.append(id)
	check(crowding.is_empty(), "No hair outline beside the eyes facing down (%s)" % [crowding])
	# Hats that cover the hair.
	var covering := catalog.player_options(&"accessory").filter(func(o: AvatarOption) -> bool: return o.covers_hair)
	check(covering.size() >= 4, "The cap, helmet, santa hat and graduation cap cover the hair")
	var poking: Array[String] = []
	for hat_option: AvatarOption in covering:
		var hat := hat_option.texture.get_image()
		for id: StringName in hairs:
			var capped := hairs[id].capped.get_image()
			for cell in Paperdoll.COLUMNS * Paperdoll.ROWS:
				var corner := Vector2i(cell % Paperdoll.COLUMNS * 24, cell / Paperdoll.COLUMNS * 32)
				for x in 24:
					var top := -1
					for y in 32:
						if hat.get_pixelv(corner + Vector2i(x, y)).a > 0.5:
							top = y
							break
					if top < 0:
						continue
					for y in top:
						if capped.get_pixelv(corner + Vector2i(x, y)).a > 0.5 or body.get_pixelv(corner + Vector2i(x, y)).a > 0.5:
							poking.append("%s/%s cell %d x%d" % [hat_option.id, id, cell, x])
							break
	check(poking.is_empty(), "Nothing pokes above a hat that covers the hair (%d, e.g. %s)" % [poking.size(), poking.slice(0, 4)])


## GF-08: the player's collision box is a strip at the feet, so the lowest opaque row of every standing body frame
## (sheet row + `CELL_OFFSET`) lies inside it.
func _test_feet_in_collision_box() -> void:
	var player := (load("res://scenes/player/player.tscn") as PackedScene).instantiate()
	var foot := player.get_node("CollisionShape2D") as CollisionShape2D
	var half := (foot.shape as RectangleShape2D).size.y / 2.0
	var top := foot.position.y - half
	var bottom := foot.position.y + half
	player.free()
	var body := catalog.body.get_image()
	var outside: Array[String] = []
	for row in Paperdoll.ROWS:
		for column in [0, 1]:
			var lowest := -1
			for y in Paperdoll.CELL_SIZE.y:
				for x in Paperdoll.CELL_SIZE.x:
					if body.get_pixel(column * Paperdoll.CELL_SIZE.x + x, row * Paperdoll.CELL_SIZE.y + y).a > 0.5:
						lowest = y
						break
			var feet := lowest + Paperdoll.CELL_OFFSET.y
			if lowest < 0 or feet < top or feet > bottom:
				outside.append("row %d col %d: %.0f" % [row, column, feet])
	check(outside.is_empty(), "The standing body's feet lie in the collision box (%.0f..%.0f) %s" % [top, bottom, outside])


func _test_npc_and_remote() -> void:
	for npc_path: String in ["res://data/npcs/npc_student_binh.tres", "res://data/npcs/npc_gate_guard.tres", "res://data/npcs/npc_guide_an.tres", "res://data/npcs/npc_lecturer_bien.tres"]:
		var npc := (load("res://scenes/npc/npc.tscn") as PackedScene).instantiate() as NPC
		npc.definition = load(npc_path)
		root.add_child(npc)
		await ticks(1)
		var doll := npc.get_node_or_null("Paperdoll") as Paperdoll
		check(doll != null and not (npc.get_node("AnimatedSprite2D") as CanvasItem).visible, "%s is drawn as a 24x32 paperdoll" % npc.definition.display_name)
		check_eq(npc.interactable.marker_height, Paperdoll.HEAD_TOP + 4.0, "%s marker floats over the head" % npc.definition.display_name)
		npc.queue_free()
	var remote := (load("res://scenes/net/remote_player.tscn") as PackedScene).instantiate() as RemotePlayer
	remote.avatar_json = '{"hair_style":"ponytail","hair_colour":"hair_dark_brown","glasses":"glasses_round"}'
	root.add_child(remote)
	await ticks(1)
	check(remote.paperdoll().look.get_id(&"hair_style") == &"ponytail" and remote.paperdoll().look.get_id(&"glasses") == &"glasses_round",
			"A remote player draws hair and glasses sent with its spawn")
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
		check(text_width(majors.short_names[i]) <= 88.0, "Short name fits the selector: " + majors.short_names[i])
