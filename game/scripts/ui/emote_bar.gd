class_name EmoteBar
extends PanelContainer
## Nói nhanh: the four quick lines of the bottom HUD (GDD §2 #16), said aloud to the room as its heading tells ("Nói với
## phòng"). A slot sends its line at once through the chat, so the server's chat rules and the bubble over the player
## apply unchanged. With a mouse a slot is an icon (ui_emote_icons_v01) with the line as its tooltip; on touch the slots
## grow to a finger's size in a 2×2 grid with the line written out. A view only: the shell sends what `line_chosen`
## carries, and hides the bar while the chat is open (the box has the same lines, sent where it writes to).

signal line_chosen(text: String)

## The lines (owner, 2026-12-07), and each one's icon in the strip.
const LINES: Array[String] = ["Chào!", "Tới ngay", "Chờ chút", "Hay quá!"]
const ICONS: Array[int] = [0, 5, 4, 3]
## A slot with a keyboard and mouse, and on touch (UI_STYLE.md: touch targets of 44 px at least).
const SLOT := Vector2(22.0, 22.0)
const TOUCH_SLOT := Vector2(78.0, 44.0)
const TOUCH_COLUMNS := 2
const ICON_SIZE := 16.0

## The icon strip: icons of ICON_SIZE side by side.
@export var icons: Texture2D

var _touch_enabled: bool = false
var _slots: Array[Button] = []


func _ready() -> void:
	for index in LINES.size():
		var slot := Button.new()
		slot.name = "Slot%d" % (index + 1)
		slot.theme_type_variation = &"EmoteSlot"
		# Never focused: Enter and Space keep their use in the world.
		slot.focus_mode = Control.FOCUS_NONE
		slot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		slot.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		slot.icon = icon_of(icons, index)
		slot.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slot.tooltip_text = LINES[index]
		slot.accessibility_name = LINES[index]
		slot.pressed.connect(choose.bind(index))
		%Row.add_child(slot)
		_slots.append(slot)
	_size_slots()


## The icon of line `index` in the strip `icons`.
static func icon_of(icons: Texture2D, index: int) -> AtlasTexture:
	var icon := AtlasTexture.new()
	icon.atlas = icons
	icon.region = Rect2(ICONS[index] * ICON_SIZE, 0.0, ICON_SIZE, ICON_SIZE)
	return icon


## Finger-sized slots with their lines in a 2×2 grid under the heading on touch; with a keyboard and mouse, 22 px icons
## in one thin line after it.
func set_touch_enabled(on: bool) -> void:
	_touch_enabled = on
	if is_node_ready():
		_size_slots()


func _size_slots() -> void:
	(%Rows as BoxContainer).vertical = _touch_enabled
	(%Row as GridContainer).columns = TOUCH_COLUMNS if _touch_enabled else _slots.size()
	for index in _slots.size():
		_slots[index].text = LINES[index] if _touch_enabled else ""
		_slots[index].icon_alignment = HORIZONTAL_ALIGNMENT_LEFT if _touch_enabled else HORIZONTAL_ALIGNMENT_CENTER
		_slots[index].custom_minimum_size = TOUCH_SLOT if _touch_enabled else SLOT


## Sends the line of slot `index`.
func choose(index: int) -> void:
	if index >= 0 and index < LINES.size():
		line_chosen.emit(LINES[index])
