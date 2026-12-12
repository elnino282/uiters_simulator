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


func set_has_focus(has_focus: bool, action: StringName = &"interact", prompt: String = "") -> void:
	_interact.accent = has_focus
	var next_action := action if has_focus and not action.is_empty() else &"interact"
	if _interact.action != next_action:
		_interact.release_all()
		_interact.action = next_action
	var verb := prompt.get_slice(" ", 0)
	_interact.label_text = verb if has_focus and verb in ["Nói", "Vào", "Chơi", "Ngồi", "Đọc", "Ra", "Lên", "Xuống"] else "Tương tác"


func apply_safe_area(insets: Dictionary) -> void:
	MobilePlatform.apply_full_rect_safe_area(self, insets)


func set_move_hint(on: bool) -> void:
	(%MoveHint as Control).visible = on


func configure(touch_enabled: bool, exploring: bool, in_room: bool, has_map: bool) -> void:
	var show_hud := touch_enabled and exploring
	visible = show_hud
	if not show_hud:
		release_all()
		return
	_map_btn.visible = has_map
	_chat_btn.visible = in_room


## The chat's unread messages on the Chat button (the folded chat box has no key to show them on touch).
func set_chat_unread(count: int) -> void:
	_chat_btn.badge = count


## The invitations waiting in the menu (PD-098), on the Menu button.
func set_menu_badge(count: int) -> void:
	_menu_btn.badge = count


func chat_unread() -> int:
	return _chat_btn.badge
