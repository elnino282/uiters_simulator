class_name RewardDialog
extends Control
## The box for items received at a ĐRL milestone (G12b; Figma 28 "Nhận vật phẩm · Lên năm" 207:4220, half scale): over
## a dark overlay, a wood panel with the title ("Lên Năm 2!" with the year's badge when a school year starts, else
## "Nhận vật phẩm"), the milestone line, up to four items in a row (icon, name, fun line, a red "new" dot), a hint and
## two buttons: Mở Tủ đồ and Nhận (E or Enter). Several rewards wait in a queue and show one after another. Only a view:
## `opened` / `closed` let the shell hold the game, `wardrobe_requested` opens the wardrobe.
## Clothes a quest gives (the polo and the cap of the first quest, ONB-03) come without a milestone and with a third
## button, Mặc ngay (`wear_requested`). E and Enter (also on a focused button) count only OPEN_GUARD after a reward
## shows, so the key that closed the dialogue before it does not close the box too (GF-09).

signal opened
signal closed
signal wardrobe_requested
## Mặc ngay: put these items on.
signal wear_requested(items: Array[ItemDefinition])

const RECEIVED := "Nhận vật phẩm"
const YEAR_UP := "Lên %s!"
const LINE_FORMAT := "Mốc %d ĐRL · bạn nhận được %d món mới"
## A reward without a milestone (a quest's clothes).
const QUEST_LINE_FORMAT := "Bạn nhận được %d món mới"
const WEAR_TEXT := "Mặc ngay"
const OPEN_GUARD := 0.3
const HINT := "Đồ mới đã vào Tủ đồ · chấm đỏ là món chưa xem"
const MAX_ITEMS := 4
const BOLD := preload("res://assets/ui/font/be_vietnam_pro_bold.ttf")
const MILESTONES: DrlMilestoneList = preload("res://data/progression/drl_milestones.tres")

## Rewards waiting: {items: Array[ItemDefinition], badge: int (0 when no year starts), drl: int, wear: bool}.
var _queue: Array[Dictionary] = []
## The items of the reward on show (for Mặc ngay).
var _shown_items: Array[ItemDefinition] = []
var _guard: SceneTreeTimer
var _touch_enabled: bool = false
var _wardrobe: Button
var _wear: Button
var _title: Label
var _badge: TextureRect
var _line: Label
var _row: HBoxContainer
var _ok: Button


func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var overlay := ColorRect.new()
	overlay.color = Color(0.133333, 0.12549, 0.203922, 0.7)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.theme_type_variation = &"OnlinePanel"
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(panel)
	var rows := VBoxContainer.new()
	rows.alignment = BoxContainer.ALIGNMENT_CENTER
	rows.add_theme_constant_override(&"separation", 8)
	panel.add_child(rows)
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override(&"separation", 6)
	rows.add_child(head)
	_badge = TextureRect.new()
	_badge.custom_minimum_size = Vector2(18, 18)  # the 9x9 badge at x2
	_badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_badge.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	head.add_child(_badge)
	_title = Label.new()
	_title.name = "Title"
	_title.theme_type_variation = &"OnlineHeading"
	head.add_child(_title)
	_line = Label.new()
	_line.name = "Line"
	_line.theme_type_variation = &"OnlineMeta"
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(_line)
	_row = HBoxContainer.new()
	_row.name = "Items"
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override(&"separation", 12)
	rows.add_child(_row)
	var hint := Label.new()
	hint.text = HINT
	hint.theme_type_variation = &"OnlineMeta"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(hint)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override(&"separation", 8)
	rows.add_child(buttons)
	_wardrobe = Button.new()
	_wardrobe.name = "OpenWardrobe"
	_wardrobe.text = "Mở Tủ đồ"
	_wardrobe.pressed.connect(func() -> void:
		_queue.clear()
		_close()
		wardrobe_requested.emit())
	buttons.add_child(_wardrobe)
	_wear = Button.new()
	_wear.name = "WearNow"
	_wear.text = WEAR_TEXT
	_wear.pressed.connect(func() -> void:
		wear_requested.emit(_shown_items.duplicate())
		_next())
	buttons.add_child(_wear)
	_ok = Button.new()
	_ok.name = "Accept"
	_ok.text = "Nhận"
	_ok.theme_type_variation = &"OnlinePrimary"
	_ok.pressed.connect(_next)
	buttons.add_child(_ok)
	set_touch_enabled(_touch_enabled)


## The three buttons are a finger's target (at least 44x44) on touch; "Nhận" alone is narrower than that.
func set_touch_enabled(on: bool) -> void:
	_touch_enabled = on
	if _ok == null:
		return  # Before _ready: applied there.
	for button: Button in [_wardrobe, _wear, _ok]:
		TouchUi.apply_min_height(button, on)
		button.custom_minimum_size.x = TouchUi.DEFAULT_TOUCH_MIN_HEIGHT if on else 0.0


## E is always Nhận. Enter and Space press the focused button (A11Y-05: ← then Enter opens the wardrobe); they are Nhận
## only when no button has the focus. Within OPEN_GUARD the focused button does not see Enter either (GF-09).
func _input(event: InputEvent) -> void:
	if not visible or event.is_echo():
		return
	if event.is_action_pressed(&"interact"):
		get_viewport().set_input_as_handled()
		if not _guarded():
			_next()
	elif event.is_action_pressed(&"ui_accept") and _guarded():
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or event.is_echo() or not event.is_action_pressed(&"ui_accept"):
		return
	# A focused button sees ui_accept without marking it handled, so it reaches here too.
	var focused := get_viewport().gui_get_focus_owner()
	if focused == null or not is_ancestor_of(focused):
		get_viewport().set_input_as_handled()
		_next()


## True for OPEN_GUARD after a reward shows.
func _guarded() -> bool:
	return _guard != null and _guard.time_left > 0.0


## Adds a reward to the queue: the item definitions, the year badge (0 when no year starts) and the milestone's ĐRL
## (0 for a quest's reward); `wear` offers Mặc ngay.
func add_reward(items: Array[ItemDefinition], badge: int, drl: int, wear: bool = false) -> void:
	if items.is_empty():
		return
	_queue.append({"items": items, "badge": badge, "drl": drl, "wear": wear})
	if not visible:
		_show_next()
		opened.emit()


func pending() -> int:
	return _queue.size()


func title_text() -> String:
	return _title.text


func _next() -> void:
	if _queue.is_empty():
		_close()
		return
	_show_next()


func _show_next() -> void:
	if _queue.is_empty():
		_close()
		return
	var reward: Dictionary = _queue.pop_front()
	var badge := int(reward.badge)
	_badge.visible = badge > 0
	if badge > 0:
		_badge.texture = OverheadLabels.BADGES[clampi(badge, 1, 5)]
	_title.text = YEAR_UP % ("Năm %d" % badge if badge <= DrlRules.MAX_YEAR else "Tốt nghiệp") if badge > 0 else RECEIVED
	var items: Array = reward.items
	# Mặc ngay must only save items the player can see, even when more rewards went into the wardrobe.
	_shown_items.assign(items.slice(0, MAX_ITEMS))
	_line.text = LINE_FORMAT % [int(reward.drl), items.size()] if int(reward.drl) > 0 else QUEST_LINE_FORMAT % items.size()
	_wear.visible = bool(reward.get("wear", false))
	for child in _row.get_children():
		_row.remove_child(child)
		child.queue_free()
	for item in _shown_items:
		_row.add_child(_tile(item))
	show()
	if is_inside_tree():
		_guard = get_tree().create_timer(OPEN_GUARD)
	_ok.grab_focus.call_deferred()


func _close() -> void:
	if visible:
		hide()
		closed.emit()


func _tile(item: ItemDefinition) -> Control:
	var tile := VBoxContainer.new()
	tile.name = "Item_" + String(item.item_id)
	tile.alignment = BoxContainer.ALIGNMENT_BEGIN
	tile.custom_minimum_size.x = 110
	var slot := PanelContainer.new()
	slot.theme_type_variation = &"AvatarSlot"
	slot.custom_minimum_size = Vector2(56, 56)
	slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tile.add_child(slot)
	var icon := TextureRect.new()
	icon.texture = item.icon if item.icon != null else load("res://assets/ui/wardrobe/icons/icon_title.png")
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(48, 48)
	slot.add_child(icon)
	var name_label := Label.new()
	name_label.text = item.title_text if not item.title_text.is_empty() else item.display_name
	name_label.theme_type_variation = &"OnlineTitle"
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tile.add_child(name_label)
	var line := Label.new()
	line.text = item.description
	# Small, in the body colour: an explanation, not a short label (A11Y-03).
	line.theme_type_variation = &"UiSmall"
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tile.add_child(line)
	return tile
