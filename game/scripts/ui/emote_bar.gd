class_name EmoteBar
extends PanelContainer
## The six quick lines of the bottom HUD (GDD §2 #16). Each slot shows an icon (ui_emote_icons_v01, owner 2026-12-02)
## and sends its line through the chat, so the server's chat rules and the bubble over the player apply unchanged; the
## line is the slot's tooltip. On touch the slots grow to a finger's size in a 3×2 grid and the icons to 2×. A view
## only: the shell sends what `line_chosen` carries. A slot under the pointer gets a #e5ac69 border and a pointing
## hand; a chosen slot flashes #e5ac69 for FLASH_SECONDS (palette swaps, no alpha: UI_STYLE §1).

signal line_chosen(text: String)

## The line each slot sends, in the order of the icon strip (owner, 2026-12-01).
const LINES: Array[String] = ["Xin chào!", "Đấu không?", "Haha", "Hay quá!", "Chờ chút", "Tạm biệt"]
## A slot with a keyboard and mouse, and on touch (UI_STYLE.md: touch targets of 44 px at least); the grid's columns
## on touch.
const SLOT := 22.0
const TOUCH_SLOT := 44.0
const TOUCH_COLUMNS := 3
## One icon of the strip; drawn at 1× in a slot, 2× on touch.
const ICON_SIZE := 16.0
## The hover border and the press flash (PIN, UI_STYLE §2).
const ACCENT := Color("#e5ac69")
const FLASH_SECONDS := 0.12

## The icon strip: LINES.size() icons of ICON_SIZE side by side.
@export var icons: Texture2D

var _touch_enabled: bool = false
var _slots: Array[Panel] = []
var _marks: Array[TextureRect] = []
var _hover_style: StyleBoxFlat
var _flash_style: StyleBoxFlat
## The slot under the pointer and the one flashing (-1: none).
var _hovered: int = -1
var _flashing: int = -1


func _ready() -> void:
	var slots := find_children("Slot*", "Panel", true, false)
	for index in mini(slots.size(), LINES.size()):
		var slot := slots[index] as Panel
		_slots.append(slot)
		var icon := AtlasTexture.new()
		icon.atlas = icons
		icon.region = Rect2(index * ICON_SIZE, 0.0, ICON_SIZE, ICON_SIZE)
		var mark := TextureRect.new()
		mark.texture = icon
		mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mark.stretch_mode = TextureRect.STRETCH_SCALE
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(mark)
		_marks.append(mark)
		slot.tooltip_text = LINES[index]
		slot.mouse_filter = Control.MOUSE_FILTER_STOP
		slot.gui_input.connect(_on_slot_input.bind(index))
		slot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		slot.mouse_entered.connect(func() -> void:
			_hovered = index
			_restyle(index))
		slot.mouse_exited.connect(func() -> void:
			if _hovered == index:
				_hovered = -1
			_restyle(index))
	if not _slots.is_empty():
		var base := _slots[0].get_theme_stylebox(&"panel") as StyleBoxFlat
		if base != null:
			_hover_style = base.duplicate() as StyleBoxFlat
			_hover_style.border_color = ACCENT
			_flash_style = _hover_style.duplicate() as StyleBoxFlat
			_flash_style.bg_color = ACCENT
	_size_slots()


## Finger-sized slots with 2× icons in a 3×2 grid on touch, 22 px slots in one row with a keyboard and mouse.
func set_touch_enabled(on: bool) -> void:
	_touch_enabled = on
	if is_node_ready():
		_size_slots()


func _size_slots() -> void:
	(%Row as GridContainer).columns = TOUCH_COLUMNS if _touch_enabled else _slots.size()
	var side := TOUCH_SLOT if _touch_enabled else SLOT
	var icon_side := ICON_SIZE * (2.0 if _touch_enabled else 1.0)
	for index in _slots.size():
		_slots[index].custom_minimum_size = Vector2(side, side)
		# Centred on whole pixels: (22 − 16) / 2 and (44 − 32) / 2.
		_marks[index].position = Vector2.ONE * (side - icon_side) / 2.0
		_marks[index].size = Vector2.ONE * icon_side


## Sends the line of slot `index` (0–5).
func choose(index: int) -> void:
	if index >= 0 and index < LINES.size():
		_flash(index)
		line_chosen.emit(LINES[index])


## The look of slot `index`: flashing, under the pointer, or the theme's.
func slot_style(index: int) -> StyleBox:
	return _slots[index].get_theme_stylebox(&"panel")


func _flash(index: int) -> void:
	if index >= _slots.size() or not is_inside_tree():
		return
	var previous := _flashing
	_flashing = index
	if previous >= 0 and previous != index:
		_restyle(previous)
	_restyle(index)
	get_tree().create_timer(FLASH_SECONDS).timeout.connect(func() -> void:
		if _flashing == index:
			_flashing = -1
			_restyle(index))


func _restyle(index: int) -> void:
	var slot := _slots[index]
	if _hover_style == null:
		return
	if index == _flashing:
		slot.add_theme_stylebox_override(&"panel", _flash_style)
	elif index == _hovered:
		slot.add_theme_stylebox_override(&"panel", _hover_style)
	else:
		slot.remove_theme_stylebox_override(&"panel")


func _on_slot_input(event: InputEvent, index: int) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		choose(index)
		accept_event()
