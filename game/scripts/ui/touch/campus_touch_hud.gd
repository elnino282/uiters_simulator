class_name CampusTouchHud
extends Control
## Touch overlay for campus/interior exploration (PD-068): VirtualStick on the bottom-left and action buttons
## (Interact/Sprint, Jump and Chat) on the bottom-right and Menu beside the clock.

## The action cluster stays anchored to the safe area's bottom right, even beside a door.
@onready var right_buttons: Control = $RightButtons
@onready var _stick: VirtualStick = %Stick
@onready var _interact: TouchActionButton = %InteractBtn
@onready var _jump: TouchActionButton = %JumpBtn
@onready var _menu_btn: TouchActionButton = %MenuBtn
@onready var _chat_btn: TouchActionButton = %ChatBtn


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_jump.skin_tint.a = VirtualStick.IDLE_ALPHA
	_interact.skin_tint.a = VirtualStick.IDLE_ALPHA


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED] \
			and is_node_ready():
		release_all()


func release_all() -> void:
	_stick.release_all()
	_interact.release_all()
	_jump.release_all()
	_menu_btn.release_all()
	_chat_btn.release_all()


func set_has_focus(has_focus: bool, action: StringName = &"interact", prompt: String = "") -> void:
	_interact.accent = has_focus
	var brightness := 1.0 if has_focus else 0.82
	_interact.skin_tint = Color(brightness, brightness, brightness, VirtualStick.IDLE_ALPHA)
	_interact.cancel_tap()
	_interact.action = action if has_focus and not action.is_empty() else &"interact"
	var verb := prompt.get_slice(" ", 0)
	_interact.label_text = verb if has_focus and verb in ["Nói", "Vào", "Chơi", "Ngồi", "Đọc", "Ra", "Lên", "Xuống", "Xem", "Chào"] else "Tương tác"


func apply_safe_area(insets: Dictionary) -> void:
	MobilePlatform.apply_full_rect_safe_area(self, insets)


func menu_gutter() -> float:
	return _menu_btn.size.x + 6.0 if visible else 0.0


func set_move_hint(on: bool) -> void:
	(%MoveHint as Control).visible = on


## `at_door`: a door's curtain is closed (PD-091). The HUD hides, which lets every action go, but the stick keeps the
## thumb that holds it and walks on when the curtain opens, as a held key does.
func configure(touch_enabled: bool, exploring: bool, in_room: bool, at_door: bool = false) -> void:
	var usable := touch_enabled and exploring
	visible = usable and not at_door
	if not usable:
		release_all()
	if not visible:
		return
	_chat_btn.visible = in_room


## The chat's unread messages on the Chat button (the folded chat box has no key to show them on touch).
func set_chat_unread(count: int) -> void:
	_chat_btn.badge = count


## The invitations waiting in the menu (PD-098), on the Menu button.
func set_menu_badge(count: int) -> void:
	_menu_btn.badge = count


func chat_unread() -> int:
	return _chat_btn.badge
