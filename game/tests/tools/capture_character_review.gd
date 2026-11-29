extends SceneTree
## Review sheets for the side-view athlete's headgear (art v02), composed from the game's sheets exactly as the game
## layers them (AthleteHead.compose; no renderer needed):
##   godot --headless --path game --script res://tests/tools/capture_character_review.gd -- --out art_source/char_paperdoll_v03/review/headgear_v02
## One sheet per game (basketball, head football, badminton): a row per item (none, each pair of glasses, each hat)
## worn with each hair style in turn and a hair colour, a column per frame of every animation, at x2. And one sheet of
## the scoreboard heads (AthleteHead.small) for every item and hair style, at x4.

const ITEMS: Array[Array] = [
	[&"", &""], [&"glasses_square", &""], [&"glasses_round", &""], [&"", &"freshman_cap"], [&"", &"helmet_uit"],
	[&"", &"santa_hat"], [&"", &"grad_cap"], [&"", &"headband"], [&"", &"headphones"],
	[&"glasses_round", &"santa_hat"], [&"glasses_square", &"freshman_cap"],
]
const HAIRS: Array[StringName] = [&"short", &"side_part", &"curly", &"ponytail", &"long", &"bun"]
const COLOURS: Array[StringName] = [&"hair_black", &"hair_brown", &"hair_red", &"hair_blonde", &"hair_dark_brown", &"hair_grey"]
const SKINS: Array[StringName] = [&"skin_light", &"skin_medium", &"skin_tan"]
## The box drawn per frame, relative to the `head` anchor: the whole head and shoulders, any hat.
const BOX_FROM := Vector2i(-26, -27)
const BOX := Vector2i(52, 54)
const GAP := 2
const BACK := Color("71936b")


func _initialize() -> void:
	call_deferred(&"_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var k := args.find("--out")
	var out := ProjectSettings.globalize_path("res://" + (args[k + 1] if k >= 0 and k + 1 < args.size() else "art_source/char_paperdoll_v03/review/headgear_v02")).simplify_path()
	DirAccess.make_dir_recursive_absolute(out)
	for pair: Array in [[VersusArt.new(), "basketball"], [FootballArt.new(), "football"], [BadmintonArt.new(), "badminton"]]:
		var sheet := _game_sheet(pair[0])
		_save(sheet, 2, out.path_join("headgear_v02_%s.png" % pair[1]))
	_save(_heads_sheet(), 4, out.path_join("headgear_v02_scoreboard_heads.png"))
	quit(0)


func _look(item: Array, row: int) -> AvatarLook:
	var look := AvatarLook.new()
	look.set_id(&"glasses", item[0])
	look.set_id(&"accessory", item[1])
	look.set_id(&"hair_style", HAIRS[row % HAIRS.size()])
	look.set_id(&"hair_colour", COLOURS[row % COLOURS.size()])
	look.set_id(&"skin", SKINS[row % SKINS.size()])
	return look


func _game_sheet(art: VersusArt) -> Image:
	var frames: Array[Array] = []
	for anim_name: String in (art.frames.get("anims", {}) as Dictionary):
		for i in int(art.anim(StringName(anim_name)).get("count", 1)):
			frames.append([StringName(anim_name), i])
	var rows := ITEMS.size() * 2
	var sheet := Image.create_empty(frames.size() * (BOX.x + GAP), rows * (BOX.y + GAP), false, Image.FORMAT_RGBA8)
	sheet.fill(Color("3f3f55"))
	for r in rows:
		var look := _look(ITEMS[r % ITEMS.size()], r)
		for c in frames.size():
			var cell := Image.create_empty(BOX.x, BOX.y, false, Image.FORMAT_RGBA8)
			cell.fill(BACK)
			var frame := AthleteHead.compose(art, look, 0, frames[c][0], frames[c][1], BOX_FROM, BOX)
			cell.blend_rect(frame, Rect2i(Vector2i.ZERO, BOX), Vector2i.ZERO)
			sheet.blit_rect(cell, Rect2i(Vector2i.ZERO, BOX), Vector2i(c * (BOX.x + GAP), r * (BOX.y + GAP)))
	return sheet


func _heads_sheet() -> Image:
	var art := VersusArt.new()
	var cell := AthleteHead.CROP / 2
	var sheet := Image.create_empty(HAIRS.size() * 2 * (cell.x + GAP), ITEMS.size() * (cell.y + GAP), false, Image.FORMAT_RGBA8)
	sheet.fill(Color("3f3f55"))
	for r in ITEMS.size():
		for h in HAIRS.size():
			for team in 2:
				var look := _look(ITEMS[r], h)
				var head := AthleteHead.small(art, look, team).get_image()
				var back := Image.create_empty(cell.x, cell.y, false, Image.FORMAT_RGBA8)
				back.fill(Color("c46c56") if team == 0 else Color("527a49"))
				back.blend_rect(head, Rect2i(Vector2i.ZERO, cell), Vector2i.ZERO)
				sheet.blit_rect(back, Rect2i(Vector2i.ZERO, cell), Vector2i((h * 2 + team) * (cell.x + GAP), r * (cell.y + GAP)))
	return sheet


func _save(img: Image, zoom: int, path: String) -> void:
	img.resize(img.get_width() * zoom, img.get_height() * zoom, Image.INTERPOLATE_NEAREST)
	print("%s %s" % [path, error_string(img.save_png(path))])
