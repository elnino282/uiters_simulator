class_name BadmintonTouchHud
extends Control
## Multi-touch controls for side-view 1v1 UIT Badminton (PD-074 / PD-068).
## Left: Left, Right; Right: Dash (Trượt), Jump (Nhảy), Swing (Đánh, primary); Top-right: Pause (II).
## Always keeps `release_all()` on hide/pause/exit so held actions never stick, and applies viewport safe-area
## insets from zero base offsets so repeated resizes never drift.

@onready var _left: TouchActionButton = %LeftBtn
@onready var _right: TouchActionButton = %RightBtn
@onready var _dash: TouchActionButton = %DashBtn
@onready var _jump: TouchActionButton = %JumpBtn
@onready var _swing: TouchActionButton = %SwingBtn
@onready var _pause: TouchActionButton = %PauseBtn


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if get_viewport() != null and not get_viewport().size_changed.is_connected(_apply_viewport_safe_area):
		get_viewport().size_changed.connect(_apply_viewport_safe_area)
	_apply_viewport_safe_area()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		release_all()
	elif what == NOTIFICATION_EXIT_TREE:
		release_all()


func release_all() -> void:
	for btn: TouchActionButton in [_left, _right, _dash, _jump, _swing, _pause]:
		if btn != null:
			btn.release_all()


func set_active(active: bool) -> void:
	visible = active
	if active:
		_apply_viewport_safe_area()
	else:
		release_all()


func apply_safe_area(insets: Dictionary) -> void:
	offset_left = float(insets.get("left", 0.0))
	offset_top = float(insets.get("top", 0.0))
	offset_right = -float(insets.get("right", 0.0))
	offset_bottom = -float(insets.get("bottom", 0.0))


func _apply_viewport_safe_area() -> void:
	var vp := get_viewport()
	var viewport_size := vp.get_visible_rect().size if vp != null else Vector2(640.0, 360.0)
	var window := get_window()
	var window_size := window.size if window != null else Vector2i.ZERO
	apply_safe_area(MobilePlatform.safe_area_insets(viewport_size, window_size))

