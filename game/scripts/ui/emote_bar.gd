class_name EmoteBar
extends PanelContainer
## The six quick lines of the bottom HUD (GDD §2 #16). Each slot shows an icon (ui_emote_icons_v01, owner 2026-12-02)
## and sends its line through the chat, so the server's chat rules and the bubble over the player apply unchanged; the
## line is the slot's tooltip. On touch the slots grow to a finger's size in a 3×2 grid and the icons to 2×. A view
## only: the shell sends what `line_chosen` carries.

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

## The icon strip: LINES.size() icons of ICON_SIZE side by side.
@export var icons: Texture2D

var _touch_enabled: bool = false
var _slots: Array[Panel] = []
var _marks: Array[TextureRect] = []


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
		line_chosen.emit(LINES[index])


func _on_slot_input(event: InputEvent, index: int) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		choose(index)
		accept_event()
