extends SceneTree
## Measures and renders the UI font at candidate sizes (needs a real renderer, not --headless):
##   godot --path game --script res://tests/tools/capture_ui_font_sizes.gd -- --out ../docs/art/ui_font_test
## Writes vt323_sizes_1x.png (the 640x360 viewport) and vt323_sizes_3x.png (nearest-neighbor zoom of its
## text area), and prints per size: font metrics, stroke widths (one value per axis = on the pixel grid)
## and how far stacked Vietnamese marks reach above and below the baseline.

const FONT: FontFile = preload("res://assets/ui/font/VT323-Regular.ttf")
const SIZES: Array[int] = [13, 16, 20, 24, 25, 32]
const MEASURE_ONLY_SIZES: Array[int] = [50]
const STEM_CHARS := "HILTEFiltnu"
const MARK_CHARS := "ẨỖỢỮẶỆợữệ"
const SAMPLE := "Ẩ Ỗ ợ ữ Ặ ệ Nhiệm vụ đầu"
const PAPER := Color("eee5cf")
const INK := Color("3f3f55")

var _viewport: SubViewport


func _initialize() -> void:
	call_deferred(&"_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var k := args.find("--out")
	var out_dir := args[k + 1] if k >= 0 and k + 1 < args.size() else "../docs/art/ui_font_test"
	out_dir = ProjectSettings.globalize_path("res://" + out_dir).simplify_path()
	DirAccess.make_dir_recursive_absolute(out_dir)
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(640, 360)
	_viewport.disable_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	root.add_child(_viewport)
	var background := ColorRect.new()
	background.color = PAPER
	background.size = Vector2(640, 360)
	_viewport.add_child(background)
	for size in SIZES + MEASURE_ONLY_SIZES:
		await _measure(size)
	var sheet := await _sheet()
	sheet.save_png(out_dir.path_join("vt323_sizes_1x.png"))
	var zoom := sheet.get_region(Rect2i(0, 0, 400, 280))
	zoom.resize(1200, 840, Image.INTERPOLATE_NEAREST)
	zoom.save_png(out_dir.path_join("vt323_sizes_3x.png"))
	print("Wrote ", out_dir)
	quit(0)


func _measure(size: int) -> void:
	var vertical := {}
	var horizontal := {}
	var greys := 0
	for c in STEM_CHARS:
		var img := await _render(c, size)
		greys += _grey_pixels(img)
		_runs(img, true, vertical)
		_runs(img, false, horizontal)
	var ascent := FONT.get_ascent(size)
	var top := 0
	var bottom := 0
	for c in MARK_CHARS:
		var box := (await _render(c, size)).get_used_rect()
		top = maxi(top, int(ascent) - (box.position.y - 40))
		bottom = maxi(bottom, box.end.y - 40 - int(ascent))
	print("size %d: ascent %.1f descent %.1f height %.1f advance %.2f | vertical stems %s | horizontal bars %s | non-binary px %d | marks reach %d px above and %d px below baseline" % [
		size, ascent, FONT.get_descent(size), FONT.get_height(size), FONT.get_char_size(72, size).x,
		_sorted(vertical), _sorted(horizontal), greys, top, bottom])


func _render(text: String, size: int) -> Image:
	var label := _label(text, size)
	label.position = Vector2(40, 40)
	_viewport.add_child(label)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := _viewport.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	label.free()
	# Paper becomes transparent so get_used_rect() returns the ink box.
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).is_equal_approx(PAPER):
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	return img


func _label(text: String, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override(&"font", FONT)
	label.add_theme_font_size_override(&"font_size", size)
	label.add_theme_color_override(&"font_color", INK)
	return label


func _sheet() -> Image:
	var y := 8
	var nodes: Array[Label] = []
	for size in SIZES:
		var caption := _label("%d px" % size, 16)
		caption.position = Vector2(8, y)
		var sample := _label(SAMPLE, size)
		sample.position = Vector2(56, y + 5)
		_viewport.add_child(caption)
		_viewport.add_child(sample)
		nodes.append_array([caption, sample])
		y += int(FONT.get_height(size)) + 22
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := _viewport.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	for node in nodes:
		node.free()
	return img


func _grey_pixels(img: Image) -> int:
	var count := 0
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.0 and not c.is_equal_approx(INK):
				count += 1
	return count


## Tallies ink run lengths per row (rows = true) or per column.
func _runs(img: Image, rows: bool, tally: Dictionary) -> void:
	var box := img.get_used_rect()
	var outer := box.size.y if rows else box.size.x
	var inner := box.size.x if rows else box.size.y
	for a in outer:
		var run := 0
		for b in inner + 1:
			var ink := false
			if b < inner:
				var p := box.position + (Vector2i(b, a) if rows else Vector2i(a, b))
				ink = img.get_pixelv(p).a > 0.0
			if ink:
				run += 1
			elif run > 0:
				tally[run] = int(tally.get(run, 0)) + 1
				run = 0


func _sorted(tally: Dictionary) -> String:
	var keys := tally.keys()
	keys.sort()
	var parts := PackedStringArray()
	for key in keys:
		parts.append("%d:%d" % [key, tally[key]])
	return " ".join(parts)
