class_name AthleteHead
extends RefCounted
## The head of a look's side-view athlete as an image, for the places that show a face rather than the athlete: the
## scoreboard chips of the versus HUDs. It is composed on the CPU from the same sheets, palette swap and headgear as
## AthleteView's idle frame 0 (body and jersey, the glasses, the hair, the hat), so it always matches the field.
## The scoreboard shows it at half size (`small()`): a plain half-size draw keeps every other pixel and lost the
## glasses. `compose()` also gives any frame, for the review sheets (tests/tools/capture_character_review.gd).

## The box around the head: x -18..+17 and y -25..+14 of the `head` anchor, from the top of the tallest hat's outline
## to the chin (art v02).
const CROP := Vector2i(36, 40)
const CROP_FROM := Vector2i(-18, -25)
const INK := Color("222034")
## Rows above the frame in `figure()`.
const FIGURE_HEADROOM := 8

## Half-size glasses (in the half-size box), placed on the v02 lenses (near x -6..+3, far +5..+11, rim at y -1):
## the rim, the lens sides at eye height (near lens first, then far), the glint; frame and shade colours per pair.
const SMALL_RIM := Vector2i(6, 14)
const SMALL_RIM_Y := 12
const SMALL_SIDES: Array[Vector2i] = [Vector2i(6, 13), Vector2i(10, 13), Vector2i(6, 14), Vector2i(11, 13), Vector2i(14, 13), Vector2i(14, 14)]
const SMALL_GLINT := Vector2i(7, 13)
const SMALL_GLASSES := {&"glasses_square": [Color("3f3f55"), Color("3f3f55")], &"glasses_round": [Color("e5ac47"), Color("a8742c")]}

## The wardrobe's clothes on the athlete's standing frame (char_athlete_outfit_v01): one 64x96 cell per top and bottom.
const OUTFIT_PATH := "res://assets/minigames/shared/outfit_v01/mg_outfit_%s_%s_v01.png"

## Decoded sheets by path: a sheet is read from its texture once.
static var _images: Dictionary[String, Image] = {}


## The head of `look`'s athlete in team `team`'s jersey, facing right, CROP big. `left_jersey`: the jersey's pre-flipped
## left sheet, for an image that will be mirrored (its number then reads right).
static func image(art: VersusArt, look: AvatarLook, team: int, left_jersey: bool = false) -> Image:
	return compose(art, look, team, &"idle", 0, CROP_FROM, CROP, left_jersey)


## The whole athlete standing (idle frame 0) facing right, FIGURE_HEADROOM taller than the frame so a hat's top shows:
## the character creator's and the wardrobe's Thể thao preview (character sync S1/S2). Its feet are at
## `figure_feet(art)`. `outfit`: in the look's own top and bottom instead of the team's jersey (the wardrobe only; a
## match keeps the jersey), where the look's items have a layer.
static func figure(art: VersusArt, look: AvatarLook, team: int, outfit: bool = false) -> Image:
	var anchor := Vector2i(art.origin() + art.anchor(&"idle", "head", 0))
	var size := Vector2i(art.frame_size()) + Vector2i(0, FIGURE_HEADROOM)
	return compose(art, look, team, &"idle", 0, -anchor - Vector2i(0, FIGURE_HEADROOM), size, false, outfit)


## The look's top or bottom (`slot`) as a layer over the standing frame, or null when the item has none.
static func outfit_layer(slot: StringName, look: AvatarLook) -> Texture2D:
	var path := OUTFIT_PATH % [slot, look.get_id(slot)]
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## Where the ground point between the feet is in `figure()`.
static func figure_feet(art: VersusArt) -> Vector2:
	return art.origin() + Vector2(0.0, FIGURE_HEADROOM)


## Frame `index` of `anim_name` as the game draws it (body and jersey, the glasses, the hair, the hat; palette swapped),
## facing right: the `size` box whose top-left is `from` relative to the `head` anchor.
static func compose(art: VersusArt, look: AvatarLook, team: int, anim_name: StringName, index: int, from: Vector2i,
		size: Vector2i, left_jersey: bool = false, outfit: bool = false) -> Image:
	var region := art.frame_region(anim_name, index)
	var anchor := art.anchor(anim_name, "head", index)
	var tilt := art.tilt(anim_name, index)
	var corner := Vector2i(art.origin() + anchor) + from
	# Only this frame's cell of the sheets (a box reaching past it, as figure()'s headroom does, stays clear there).
	var source := Rect2i(Vector2i(region.position) + corner, size).intersection(Rect2i(region))
	var at := source.position - (Vector2i(region.position) + corner)
	var out := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	var gear := VersusArt.headgear_entries(look)
	var sheets := art.athlete_layers(team, look.get_id(&"hair_style"), left_jersey)
	# The look's own clothes are single cells of the standing frame: the top replaces the jersey, the bottom goes
	# under it (a full-body top hides the bottom, as on the paperdoll).
	var top := outfit_layer(&"top", look) if outfit and index == 0 and anim_name == &"idle" and sheets.size() == 3 else null
	var cells: Array[Texture2D] = []
	if top != null:
		var option := VersusArt.CATALOG.find(&"top", look.get_id(&"top"))
		var bottom := outfit_layer(&"bottom", look) if option == null or not option.full_body else null
		cells.append(top)
		sheets[1] = top
		if bottom != null:
			cells.append(bottom)
			sheets.insert(1, bottom)
	for i in sheets.size():
		if i == sheets.size() - 1:
			_add_gear(out, gear, false, anchor, tilt, corner, art)
		var cell := Rect2i(source.position - Vector2i(region.position), source.size) if sheets[i] in cells else source
		out.blend_rect(_image_of(sheets[i]), cell, at)
	_add_gear(out, gear, true, anchor, tilt, corner, art)
	_swap(out, look)
	return out


## `image()` at half size for the scoreboard, mirrored for the right-hand chip (team 1 faces left). Each 2x2 block
## becomes the outline colour when two of its pixels are outline (eyes and silhouette stay crisp), else its most
## common colour. Glasses do not survive a half-size reduction (their 1 px frames either vanish or close up into
## goggles), so the head is reduced without them and SMALL_GLASSES draws a pair made for this size: the rim over the
## eyes and the lens sides, the eyes left clear.
static func small(art: VersusArt, look: AvatarLook, team: int) -> ImageTexture:
	var bare := look.duplicate_look()
	bare.set_id(&"glasses", &"")
	var head := image(art, bare, team, team == 1)
	var out := Image.create_empty(CROP.x / 2, CROP.y / 2, false, Image.FORMAT_RGBA8)
	var ink := INK.to_rgba32()
	for y in out.get_height():
		for x in out.get_width():
			var block: Array[Color] = []
			var inks := 0
			for j in 2:
				for i in 2:
					var c := head.get_pixel(x * 2 + i, y * 2 + j)
					if c.a > 0.5:
						block.append(c)
						inks += int(c.to_rgba32() == ink)
			if block.size() < 2:
				continue
			out.set_pixel(x, y, INK if inks >= 2 else _most_common(block))
	var colours: Array = SMALL_GLASSES.get(look.get_id(&"glasses"), [])
	if not colours.is_empty():
		for x in range(SMALL_RIM.x, SMALL_RIM.y + 1):
			out.set_pixel(x, SMALL_RIM_Y, colours[0])
		for i in SMALL_SIDES.size():
			out.set_pixel(SMALL_SIDES[i].x, SMALL_SIDES[i].y, colours[0] if i < SMALL_SIDES.size() / 2 else colours[1])
		out.set_pixel(SMALL_GLINT.x, SMALL_GLINT.y, Color("fbfcff"))
	if team == 1:
		out.flip_x()
	return ImageTexture.create_from_image(out)


## Blends the under-hair (`over_hair` false) or over-hair entries of `gear` into `target` (CROP square at `corner`).
static func _add_gear(target: Image, gear: Array[Array], over_hair: bool, anchor: Vector2, tilt: int, corner: Vector2i,
		art: VersusArt) -> void:
	for entry: Array in gear:
		if bool(entry[1]) != over_hair:
			continue
		var tex := entry[0] as Texture2D
		var at := Vector2i(VersusArt.headgear_position(entry, anchor, tilt) + art.origin()) - corner
		var img := _image_of(tex)
		target.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), at)


## The palette swap of paperdoll_swap.gdshader (skin and hair key ramps to the look's), done on the CPU.
static func _swap(head: Image, look: AvatarLook) -> void:
	var swap := VersusArt.swap_material(look)
	var pairs: Array = []
	for kind: String in ["skin", "hair"]:
		var from: PackedColorArray = swap.get_shader_parameter(StringName(kind + "_from"))
		var to: PackedColorArray = swap.get_shader_parameter(StringName(kind + "_to"))
		for i in mini(from.size(), to.size()):
			pairs.append([from[i].to_rgba32() | 0xff, to[i]])
	for y in head.get_height():
		for x in head.get_width():
			var c := head.get_pixel(x, y)
			if c.a < 0.5:
				continue
			var key := c.to_rgba32() | 0xff
			for pair: Array in pairs:
				if int(pair[0]) == key:
					var to_colour: Color = pair[1]
					head.set_pixel(x, y, Color(to_colour.r, to_colour.g, to_colour.b, 1.0))
					break


static func _image_of(tex: Texture2D) -> Image:
	var key := tex.resource_path
	if not key.is_empty() and _images.has(key):
		return _images[key]
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	if not key.is_empty():
		_images[key] = img
	return img


## The colour that fills most of `colours` (ties go to the darker one, which reads as the line).
static func _most_common(colours: Array[Color]) -> Color:
	var counts: Dictionary[int, int] = {}
	for c in colours:
		var key := c.to_rgba32()
		counts[key] = counts.get(key, 0) + 1
	var best := -1
	var best_count := 0
	for key: int in counts:
		var lum := Color.hex(key).get_luminance()
		if counts[key] > best_count or (counts[key] == best_count and lum < Color.hex(best).get_luminance()):
			best = key
			best_count = counts[key]
	return Color.hex(best)
