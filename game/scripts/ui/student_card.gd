class_name StudentCard
extends Control
## The UIT student card (G12c; PROGRESSION.md §2.8; Figma 25 "Thẻ sinh viên (theo thẻ thật UIT)", half scale): one scene
## for the login screen, the Thẻ SV tab and the mini card over another player. The layout follows the real new card:
## white, CR80 proportions, the UIT mark top left, a blue band fading to the left with the two lines of the school, "THẺ
## SINH VIÊN" in green, the name in capitals, the intake year (Khoá) and the major, a photo with a thin blue frame and
## the MSSV under it, a blue foot band with the website, faint circles. Colours are the UIT brand ramp (STYLE_GUIDE).
## Game data (year, title, ĐRL) never goes on the card itself. The intern card (Năm 4) has the same layout with a
## made-up company in the band and "THẺ THỰC TẬP SINH". Presentation only.

const SIZE := Vector2(240, 152)
const UIT_DEEP := Color("0f2c96")
const UIT_BLUE := Color("0954d3")
const UIT_LIGHT := Color("7fa0e6")
const VNU_RED := Color("c0303c")
const CARD_GREEN := Color("2e8b3a")
const INTERN_ORANGE := Color("c4641e")
const INK := Color("222034")
const SCHOOL_TOP := "ĐẠI HỌC QUỐC GIA THÀNH PHỐ HỒ CHÍ MINH"
const SCHOOL := "TRƯỜNG ĐẠI HỌC CÔNG NGHỆ THÔNG TIN"
const TITLE := "THẺ SINH VIÊN"
const INTERN_TITLE := "THẺ THỰC TẬP SINH"
const INTERN_COMPANY := "CÔNG TY TNHH UITERS TECH"
const INTERN_PLACE := "Thực tập · Khu phần mềm Quang Trung"
const WEBSITE := "http://www.uit.edu.vn"
## No MSSV (another player's card, a card before signing in): the line stays empty, no stray dash under the photo.
const NO_MSSV := ""
## Where the band's lines and the website end.
const RIGHT_EDGE := 232.0
## The MSSV is centred under the photo.
const PHOTO_CENTRE := 36.0
const COHORT_FORMAT := "Khoá %d"
const PORTRAIT_SCALE := 3.0
## A portrait's top edge: the top of the paperdoll's cell (where the tallest hat or a bun reaches) sits this far below the
## photo's top, so every look shows the whole head, then the shoulders under the chin.
const PORTRAIT_TOP := 2.0
const BOLD := preload("res://assets/ui/font/be_vietnam_pro_bold.ttf")
const LOGO := preload("res://assets/ui/boot/ui_logo_uit_mark_v02.png")
const FRAME := preload("res://assets/ui/progression/ui_portrait_frame.png")
const PAPERDOLL := preload("res://scenes/characters/paperdoll.tscn")

var _labels: Dictionary[StringName, Label] = {}
var _photo: Control
var _photo_texture: TextureRect
var _doll: Paperdoll
var _band_top: Label
var _band_school: Label
var _intern := false


func _ready() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	clip_contents = true
	_build()


## Shows a card: {name, major (display name), mssv, cohort, intern}. A missing MSSV leaves its line empty.
func show_card(data: Dictionary) -> void:
	_intern = bool(data.get("intern", false))
	_labels[&"name"].text = str(data.get("name", "")).to_upper()
	_labels[&"major"].text = str(data.get("major", ""))
	var mssv := str(data.get("mssv", ""))
	_labels[&"mssv"].text = mssv if not mssv.is_empty() else NO_MSSV
	var cohort := int(data.get("cohort", 0))
	_labels[&"cohort"].text = COHORT_FORMAT % cohort if cohort > 0 else ""
	_labels[&"title"].text = INTERN_TITLE if _intern else TITLE
	_labels[&"title"].add_theme_color_override(&"font_color", INTERN_ORANGE if _intern else CARD_GREEN)
	_band_top.text = INTERN_PLACE if _intern else SCHOOL_TOP
	_band_school.text = INTERN_COMPANY if _intern else SCHOOL
	for part: StringName in [&"band_top", &"band_school", &"website"]:
		_align_right(_labels[part])
	_align_right(_labels[&"mssv"], PHOTO_CENTRE, 0.5)
	queue_redraw()


## Frames a paperdoll portrait in a `box`-sized photo at `zoom` (the card's photo and the character creator's
## portrait): centred, the top of its cell PORTRAIT_TOP below the box's top.
static func place_portrait(doll: Node2D, box: Vector2, zoom: float) -> void:
	doll.position = Vector2(roundf(box.x / 2.0), PORTRAIT_TOP - Paperdoll.CELL_OFFSET.y * zoom)


## The photo: a player's look (head and shoulders, cut from the paperdoll), or a picture (Đậu Đậu on the login card).
func show_look(look: AvatarLook) -> void:
	_photo_texture.visible = false
	_doll.visible = true
	_doll.apply(look)


func show_picture(texture: Texture2D) -> void:
	_doll.visible = false
	_photo_texture.visible = true
	_photo_texture.texture = texture


func text_of(part: StringName) -> String:
	return _labels[part].text if _labels.has(part) else ""


func label(part: StringName) -> Label:
	return _labels.get(part)


func photo() -> Control:
	return _photo


func is_intern() -> bool:
	return _intern


func _draw() -> void:
	# The card: white with rounded corners and a thin blue edge; faint circles on the right (the real card's watermark).
	var box := StyleBoxFlat.new()
	box.bg_color = Color.WHITE
	box.set_corner_radius_all(6)
	box.set_border_width_all(1)
	box.border_color = UIT_LIGHT
	draw_style_box(box, Rect2(Vector2.ZERO, SIZE))
	var faint := Color(UIT_LIGHT, 0.22)
	for circle: Array in [[Vector2(186, 104), 56.0], [Vector2(150, 128), 42.0], [Vector2(214, 70), 34.0]]:
		draw_arc(circle[0], circle[1], 0.0, TAU, 48, faint, 2.0)
	_band(Rect2(44, 8, SIZE.x - 50, 30), _intern)
	_band(Rect2(118, SIZE.y - 22, SIZE.x - 124, 16), _intern)


## A band that fades from white on the left to the deep blue (orange for the intern card) on the right.
func _band(rect: Rect2, intern: bool) -> void:
	var deep := INTERN_ORANGE if intern else UIT_BLUE
	var steps := 24
	for i in steps:
		var w := rect.size.x / steps
		draw_rect(Rect2(rect.position.x + i * w, rect.position.y, ceilf(w), rect.size.y), Color.WHITE.lerp(deep, float(i + 1) / steps))


func _build() -> void:
	var logo := TextureRect.new()
	logo.texture = LOGO
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_SCALE
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	logo.position = Vector2(4, 2)
	logo.size = Vector2(44, 44)
	add_child(logo)
	_band_top = _text(&"band_top", SCHOOL_TOP, Vector2(52, 9), 5, VNU_RED, true, SIZE.x - 58, HORIZONTAL_ALIGNMENT_RIGHT)
	_band_school = _text(&"band_school", SCHOOL, Vector2(52, 20), 7, Color.WHITE, true, SIZE.x - 58, HORIZONTAL_ALIGNMENT_RIGHT)
	_text(&"title", TITLE, Vector2(70, 44), 12, CARD_GREEN, true, 160)
	_text(&"name", "", Vector2(70, 62), 11, INK, true, 160)
	_text(&"cohort", "", Vector2(70, 78), 9, INK, false, 160)
	_text(&"major", "", Vector2(70, 91), 9, INK, false, 160)
	_text(&"mssv", NO_MSSV, Vector2(4, 122), 10, INK, true, 64, HORIZONTAL_ALIGNMENT_CENTER)
	_text(&"website", WEBSITE, Vector2(118, SIZE.y - 21), 8, Color.WHITE, true, SIZE.x - 128, HORIZONTAL_ALIGNMENT_RIGHT)
	_photo = Control.new()
	_photo.name = "Photo"
	_photo.position = Vector2(14, 50)
	_photo.size = Vector2(44, 56)
	_photo.clip_contents = true
	add_child(_photo)
	var mat := ColorRect.new()
	mat.color = Color("e8eef9")
	mat.size = _photo.size
	_photo.add_child(mat)
	_photo_texture = TextureRect.new()
	_photo_texture.name = "Picture"
	_photo_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_photo_texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_photo_texture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_photo_texture.size = _photo.size
	_photo_texture.visible = false
	_photo.add_child(_photo_texture)
	_doll = PAPERDOLL.instantiate() as Paperdoll
	_doll.scale = Vector2.ONE * PORTRAIT_SCALE
	place_portrait(_doll, _photo.size, PORTRAIT_SCALE)
	_photo.add_child(_doll)
	_doll.set_process(false)
	var frame := TextureRect.new()
	frame.name = "Frame"
	frame.texture = FRAME
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_SCALE
	frame.size = _photo.size
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_photo.add_child(frame)
	for part: StringName in [&"band_top", &"band_school", &"website"]:
		_align_right(_labels[part])
	for node in get_children():
		if node is Control:
			(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	_photo.mouse_filter = Control.MOUSE_FILTER_IGNORE


## Places a label by measuring its text (a Label grows to the right when its text is wider): the `share` of its width
## (1 its right end, 0.5 its middle) sits on `edge`.
func _align_right(item: Label, edge: float = RIGHT_EDGE, share: float = 1.0) -> void:
	var font_size := item.get_theme_font_size(&"font_size")
	var width := ceilf(item.get_theme_font(&"font").get_string_size(item.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	item.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	item.size.x = width
	item.position.x = roundf(edge - width * share)


func _text(part: StringName, text: String, at: Vector2, font_size: int, colour: Color, bold: bool, width: float,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var item := Label.new()
	item.name = String(part).to_pascal_case()
	item.text = text
	item.position = at
	item.size = Vector2(width, font_size + 4)
	item.horizontal_alignment = align
	item.clip_text = false
	# The printed card's own sizes (5 to 12 px, placed on the card picture), not the UI type scale: they stay overrides.
	item.add_theme_font_size_override(&"font_size", font_size)
	item.add_theme_color_override(&"font_color", colour)
	item.add_theme_constant_override(&"outline_size", 0)
	if bold:
		item.add_theme_font_override(&"font", BOLD)
	add_child(item)
	_labels[part] = item
	return item
