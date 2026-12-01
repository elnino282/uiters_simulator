class_name EmoteBar
extends PanelContainer
## The six quick lines of the bottom HUD (GDD §2 #16). Each slot shows a short mark and sends its line through the
## chat, so the server's chat rules and the bubble over the player apply unchanged. The marks stand in until the owner's
## emote icons exist. A view only: the shell sends what `line_chosen` carries.

signal line_chosen(text: String)

## Mark shown in the slot, line sent. The owner chose the lines (2026-12-01).
const LINES: Array[Array] = [["o/", "Xin chào!"], ["VS", "Đấu không?"], ["xD", "Haha"], ["!!", "Hay quá!"],
		["..", "Chờ chút"], ["\\o", "Tạm biệt"]]


func _ready() -> void:
	var slots := find_children("Slot*", "Panel", true, false)
	for index in mini(slots.size(), LINES.size()):
		var slot := slots[index] as Panel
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


## Sends the line of slot `index` (0–5).
func choose(index: int) -> void:
	if index >= 0 and index < LINES.size():
		line_chosen.emit(LINES[index][1])


func _on_slot_input(event: InputEvent, index: int) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		choose(index)
		accept_event()
