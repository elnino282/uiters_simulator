class_name EmoteBar
extends PanelContainer
## The six quick lines of the bottom HUD (GDD §2 #16). Each slot shows a short word and sends its line through the
## chat, so the server's chat rules and the bubble over the player apply unchanged. The words stand in until the owner's
## emote icons exist (owner, 2026-12-01). On touch the slots grow to a finger's size in a 3×2 grid. A view only: the
## shell sends what `line_chosen` carries.

signal line_chosen(text: String)

## Word shown in the slot, line sent. The owner chose the lines and the words (2026-12-01).
const LINES: Array[Array] = [["Chào", "Xin chào!"], ["Đấu?", "Đấu không?"], ["Haha", "Haha"], ["Hay!", "Hay quá!"],
		["Chờ", "Chờ chút"], ["Bye", "Tạm biệt"]]
const SLOT_HEIGHT := 22.0
## Space on each side of a slot's word.
const SLOT_PADDING := 3.0
## A slot on touch (UI_STYLE.md: touch targets of 44 px at least), and the grid's columns there.
const TOUCH_SLOT := 44.0
const TOUCH_COLUMNS := 3

var _touch_enabled: bool = false
var _slots: Array[Panel] = []


func _ready() -> void:
	var slots := find_children("Slot*", "Panel", true, false)
	for index in mini(slots.size(), LINES.size()):
		var slot := slots[index] as Panel
		_slots.append(slot)
		var mark := Label.new()
		mark.text = LINES[index][0]
		mark.clip_text = true
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(mark)
		mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		slot.tooltip_text = LINES[index][1]
		slot.mouse_filter = Control.MOUSE_FILTER_STOP
		slot.gui_input.connect(_on_slot_input.bind(index))
	_size_slots()


## Finger-sized slots in a 3×2 grid on touch, word-sized slots in one row with a keyboard and mouse.
func set_touch_enabled(on: bool) -> void:
	_touch_enabled = on
	if is_node_ready():
		_size_slots()


func _size_slots() -> void:
	(%Row as GridContainer).columns = TOUCH_COLUMNS if _touch_enabled else _slots.size()
	var font := get_theme_default_font()
	var font_size := get_theme_default_font_size()
	for index in _slots.size():
		var word := font.get_string_size(LINES[index][0], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var width := maxf(SLOT_HEIGHT, ceilf((word + 2.0 * SLOT_PADDING) / 2.0) * 2.0)
		_slots[index].custom_minimum_size = Vector2(maxf(width, TOUCH_SLOT), TOUCH_SLOT) if _touch_enabled \
				else Vector2(width, SLOT_HEIGHT)


## Sends the line of slot `index` (0–5).
func choose(index: int) -> void:
	if index >= 0 and index < LINES.size():
		line_chosen.emit(LINES[index][1])


func _on_slot_input(event: InputEvent, index: int) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		choose(index)
		accept_event()
