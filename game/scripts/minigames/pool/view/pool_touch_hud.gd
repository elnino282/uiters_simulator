class_name PoolTouchHud
extends Control
## Touch buttons of the pool match (PD-102, PD-068): two small turns of the cue (a finger on the table aims
## coarsely, these finish the aim) and the pause. Aiming, the power bar and
## the spin picker are touched directly and need no button. release_all() on hide, pause and exit, so that a held
## turn never sticks; the buttons keep clear of the screen's safe area.

@onready var _left: TouchActionButton = %TurnLeftBtn
@onready var _right: TouchActionButton = %TurnRightBtn
@onready var _pause: TouchActionButton = %PauseBtn


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	MobilePlatform.bind_viewport_safe_area(self, _apply_viewport_safe_area)
	_apply_viewport_safe_area()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		release_all()
	elif what == NOTIFICATION_EXIT_TREE:
		release_all()


func release_all() -> void:
	for button: TouchActionButton in [_left, _right, _pause]:
		if button != null:
			button.release_all()


func set_active(active: bool) -> void:
	visible = active
	if active:
		_apply_viewport_safe_area()
	else:
		release_all()


func apply_safe_area(insets: Dictionary) -> void:
	MobilePlatform.apply_full_rect_safe_area(self, insets)


func _apply_viewport_safe_area() -> void:
	apply_safe_area(MobilePlatform.viewport_safe_insets(self))
