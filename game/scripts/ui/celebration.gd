class_name Celebration
extends Control
## Graduation (G12b; Figma 29 "Tốt nghiệp" 209:4224, half scale): a banner at the top ("TỐT NGHIỆP", the line, what
## went to the wardrobe) for SECONDS, and confetti over the room when it happened there. Confetti is drawn on the CPU,
## 2x4 px pieces in the palette falling and turning (like ShotFx's burst); no particle nodes. Presentation only.
## GameFeel's big tier shows the same banner with its own title and line through announce(): no cap, no confetti of
## its own, and a tap or a click puts it away early (`skipped`).
## The end of the first quest (PX-01) shows it through welcome(): the new student's card turns over under the banner, with
## the confetti; a tap, E, Enter or Esc puts it away early. The player keeps the controls meanwhile.

## announce()'s banner was put away by a tap or a click before its time.
signal skipped

const SECONDS := 4.0
const PIECES := 60
## Warm colours of upl_core_v1 only (UI_STYLE §1: no blue in the UI).
const COLOURS: Array[Color] = [Color("c46c56"), Color("e5ac69"), Color("a4bb72"), Color("914b4b"), Color("dfbf8a"), Color("eee5cf")]
const TITLE := "TỐT NGHIỆP"
const SUBTITLE := "Áo cử nhân, mũ cử nhân và bằng tốt nghiệp đã vào Tủ đồ"
const WELCOME_TITLE := "TRỞ THÀNH UITER"
## Where the banner's top is, and in welcome(), under the quest card's completion line.
const BANNER_TOP := 20.0
const WELCOME_TOP := 78.0
## The student card in welcome(): how long it takes to turn over, in steps so it stays on whole pixels, and the space
## between the banner and it.
const TURN_SECONDS := 0.32
const TURN_STEPS := 8
const CARD_GAP := 4.0

var _left := 0.0
var _pieces: Array[Dictionary] = []
var _banner: PanelContainer
var _line: Label
var _title: Label
var _cap: TextureRect
## announce()'s banner: a tap or a click puts it away.
var _skippable: bool = false
var _rng := RandomNumberGenerator.new()
## welcome()'s student card, made when it is first needed.
var _card: StudentCard
var _turned := 0.0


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
	_banner.offset_top = BANNER_TOP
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
	_put_card_away()
	_title.text = TITLE
	_cap.show()
	_skippable = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line.text = text
	(_banner.find_child("Subtitle", true, false) as Label).visible = mine
	_drop_confetti(confetti)
	_left = SECONDS
	show()
	set_process(true)


## The moment a new player becomes a Uiter (PX-01): the banner with `line`, and under it the student card (`data` as for
## StudentCard.show_card, the photo from `look`) turning over, for SECONDS. `still` (Giảm chuyển động): no confetti and
## the card is just there.
func welcome(data: Dictionary, look: AvatarLook, line: String, still: bool) -> void:
	announce(WELCOME_TITLE, line, SECONDS)
	if _card == null:
		_card = StudentCard.new()
		_card.name = "Card"
		_card.z_index = -1
		_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_card)
	_card.show_card(data)
	if look != null:
		_card.show_look(look)
	z_index = 2  # the banner and the card (one less) over the interaction prompt of whoever stands there
	_banner.position.y = WELCOME_TOP
	_card.position = Vector2(roundf((size.x - StudentCard.SIZE.x) / 2.0),
			WELCOME_TOP + _banner.get_combined_minimum_size().y + CARD_GAP)
	_card.pivot_offset = StudentCard.SIZE / 2.0
	_turned = TURN_SECONDS if still else 0.0
	_turn_card(0.0)
	_card.show()
	_drop_confetti(not still)


## Whether welcome()'s card is on show.
func is_welcoming() -> bool:
	return visible and _card != null and _card.visible


func student_card() -> StudentCard:
	return _card


func _drop_confetti(on: bool) -> void:
	_pieces.clear()
	if not on:
		return
	for i in PIECES:
		_pieces.append({"at": Vector2(_rng.randf_range(0, maxf(size.x, 640.0)), _rng.randf_range(-120, 0)),
				"speed": _rng.randf_range(40, 90), "drift": _rng.randf_range(-12, 12), "turn": _rng.randf() * TAU,
				"colour": COLOURS[i % COLOURS.size()]})


func _turn_card(delta: float) -> void:
	_turned = minf(_turned + delta, TURN_SECONDS)
	_card.scale.x = maxf(floorf(_turned / TURN_SECONDS * TURN_STEPS) / TURN_STEPS, 1.0 / TURN_STEPS)


func _put_card_away() -> void:
	z_index = 0
	_banner.position.y = BANNER_TOP
	if _card != null:
		_card.hide()


## The banner with `title` and `line` for `seconds` (GameFeel's big tier): no cap, no subtitle, no confetti; a tap or
## a click puts it away early.
func announce(title: String, line: String, seconds: float) -> void:
	_put_card_away()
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


## The keys that put welcome() away, taken before the world sees them (E would talk to whoever stands there).
func _input(event: InputEvent) -> void:
	if not is_welcoming() or get_viewport().gui_get_focus_owner() != null:
		return
	for action: StringName in [&"interact", &"ui_accept", &"pause"]:
		if event.is_action_pressed(action):
			get_viewport().set_input_as_handled()
			skip()
			skipped.emit()
			return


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
	if is_welcoming():
		_turn_card(delta)
	queue_redraw()
	if _left <= 0.0:
		hide()
		_put_card_away()
		_pieces.clear()
		_skippable = false
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_process(false)


func _draw() -> void:
	for piece in _pieces:
		var size := Vector2(2, 4) if sin(piece.turn) > 0.0 else Vector2(4, 2)
		draw_rect(Rect2((piece.at as Vector2).round(), size), piece.colour)
