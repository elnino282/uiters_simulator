class_name Celebration
extends Control
## Graduation (G12b; Figma 29 "Tốt nghiệp" 209:4224, half scale): a banner at the top ("TỐT NGHIỆP", the line, what
## went to the wardrobe) for SECONDS, and confetti over the room when it happened there. Confetti is drawn on the CPU,
## 2x4 px pieces in the palette falling and turning (like ShotFx's burst); no particle nodes. Presentation only.
## GameFeel's big tier shows the same banner with its own title and line through announce(): no cap, no confetti of
## its own, and a tap or a click puts it away early (`skipped`).

## announce()'s banner was put away by a tap or a click before its time.
signal skipped

const SECONDS := 4.0
const PIECES := 60
## Warm colours of upl_core_v1 only (UI_STYLE §1: no blue in the UI).
const COLOURS: Array[Color] = [Color("c46c56"), Color("e5ac69"), Color("a4bb72"), Color("914b4b"), Color("dfbf8a"), Color("eee5cf")]
const TITLE := "TỐT NGHIỆP"
const SUBTITLE := "Áo cử nhân, mũ cử nhân và bằng tốt nghiệp đã vào Tủ đồ"

var _left := 0.0
var _pieces: Array[Dictionary] = []
var _banner: PanelContainer
var _line: Label
var _title: Label
var _cap: TextureRect
## announce()'s banner: a tap or a click puts it away.
var _skippable: bool = false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)
	_banner = PanelContainer.new()
	_banner.name = "Banner"
	_banner.theme_type_variation = &"OnlinePanel"
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.offset_top = 20
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.z_index = -1  # the confetti (this node's own drawing) falls over the banner
	add_child(_banner)
	var rows := VBoxContainer.new()
	rows.alignment = BoxContainer.ALIGNMENT_CENTER
	_banner.add_child(rows)
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override(&"separation", 6)
	rows.add_child(head)
	var cap := TextureRect.new()
	_cap = cap
	cap.texture = OverheadLabels.BADGES[5]
	cap.custom_minimum_size = Vector2(18, 18)
	cap.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cap.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cap.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	head.add_child(cap)
	var title := Label.new()
	_title = title
	title.text = TITLE
	title.theme_type_variation = &"OnlineHeading"
	head.add_child(title)
	_line = Label.new()
	_line.name = "Line"
	_line.theme_type_variation = &"OnlineTitle"
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(_line)
	var sub := Label.new()
	sub.name = "Subtitle"
	sub.text = SUBTITLE
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(sub)


## Shows the banner with `text`; with `confetti`, the pieces fall too (the graduate's own room).
func celebrate(text: String, confetti: bool, mine: bool = false) -> void:
	_title.text = TITLE
	_cap.show()
	_skippable = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line.text = text
	(_banner.find_child("Subtitle", true, false) as Label).visible = mine
	_pieces.clear()
	if confetti:
		for i in PIECES:
			_pieces.append({"at": Vector2(_rng.randf_range(0, maxf(size.x, 640.0)), _rng.randf_range(-120, 0)),
					"speed": _rng.randf_range(40, 90), "drift": _rng.randf_range(-12, 12), "turn": _rng.randf() * TAU,
					"colour": COLOURS[i % COLOURS.size()]})
	_left = SECONDS
	show()
	set_process(true)


## The banner with `title` and `line` for `seconds` (GameFeel's big tier): no cap, no subtitle, no confetti; a tap or
## a click puts it away early.
func announce(title: String, line: String, seconds: float) -> void:
	_title.text = title
	_line.text = line
	_cap.hide()
	(_banner.find_child("Subtitle", true, false) as Label).hide()
	_pieces.clear()
	_left = seconds
	_skippable = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	show()
	set_process(true)


## Puts the banner away now.
func skip() -> void:
	_left = 0.0
	_process(0.0)


func piece_count() -> int:
	return _pieces.size()


func _gui_input(event: InputEvent) -> void:
	if not _skippable:
		return
	if (event is InputEventMouseButton and (event as InputEventMouseButton).pressed) or (event is InputEventScreenTouch
			and (event as InputEventScreenTouch).pressed):
		accept_event()
		skip()
		skipped.emit()


func _process(delta: float) -> void:
	_left -= delta
	for piece in _pieces:
		piece.at += Vector2(piece.drift, piece.speed) * delta
		piece.turn += delta * 4.0
	queue_redraw()
	if _left <= 0.0:
		hide()
		_pieces.clear()
		_skippable = false
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_process(false)


func _draw() -> void:
	for piece in _pieces:
		var size := Vector2(2, 4) if sin(piece.turn) > 0.0 else Vector2(4, 2)
		draw_rect(Rect2((piece.at as Vector2).round(), size), piece.colour)
