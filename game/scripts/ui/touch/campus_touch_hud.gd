class_name CampusTouchHud
extends Control
## Touch overlay for campus/interior exploration (PD-068): VirtualStick on the bottom-left and action buttons
## (Interact, Map, Menu, Chat) on the bottom-right. Only visible when touch controls are enabled and in EXPLORE mode.

@onready var _stick: VirtualStick = %Stick
@onready var _interact: TouchActionButton = %InteractBtn
@onready var _map_btn: TouchActionButton = %MapBtn
@onready var _menu_btn: TouchActionButton = %MenuBtn
@onready var _chat_btn: TouchActionButton = %ChatBtn


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func release_all() -> void:
	_stick.release_all()
	_interact.release_all()
	_map_btn.release_all()
	_menu_btn.release_all()
	_chat_btn.release_all()


func set_has_focus(has_focus: bool, action: StringName = &"interact", key_text: String = "E") -> void:
	_interact.accent = has_focus
	if not has_focus:
		_interact.action = &"interact"
		_interact.label_text = "E"
	else:
		_interact.action = action if not action.is_empty() else &"interact"
		_interact.label_text = key_text if not key_text.is_empty() else "E"


func apply_safe_area(insets: Dictionary) -> void:
	MobilePlatform.apply_full_rect_safe_area(self, insets)


func configure(touch_enabled: bool, exploring: bool, in_room: bool, has_map: bool) -> void:
	var show_hud := touch_enabled and exploring
	visible = show_hud
	if not show_hud:
		release_all()
		return
	_map_btn.visible = has_map
	_chat_btn.visible = in_room
	# In a room the stick stays above the folded chat box's last lines (two lines over the bottom edge).
	var bottom := -92.0 if in_room else -14.0
	_stick.offset_bottom = bottom
	_stick.offset_top = bottom - _stick.custom_minimum_size.y


## The chat's unread messages on the Chat button (the folded chat box has no key to show them on touch).
func set_chat_unread(count: int) -> void:
	_chat_btn.badge = count


## The invitations waiting in the menu (PD-098), on the Menu button.
func set_menu_badge(count: int) -> void:
	_menu_btn.badge = count


func chat_unread() -> int:
	return _chat_btn.badge
