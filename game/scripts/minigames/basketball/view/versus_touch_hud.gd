class_name VersusTouchHud
extends Control
## Touch controls for side-view 1v1 Basketball Versus (PD-068, Figma 112:294 / 63:201).
## Left: Left, Right, Down (fake/stance); Right: Throw (large), Jump, Steal, Dash, Super; Top-left: Pause.

## The system took a finger away (a call, a gesture): the button was not let go on purpose.
signal interrupted

@onready var _left: TouchActionButton = %LeftBtn
@onready var _right: TouchActionButton = %RightBtn
@onready var _down: TouchActionButton = %DownBtn
@onready var _throw: TouchActionButton = %ThrowBtn
@onready var _jump: TouchActionButton = %JumpBtn
@onready var _steal: TouchActionButton = %StealBtn
@onready var _dash: TouchActionButton = %DashBtn
@onready var _super: TouchActionButton = %SuperBtn
@onready var _pause: TouchActionButton = %PauseBtn


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for button: TouchActionButton in [_left, _right, _down, _throw, _jump, _steal, _dash, _super]:
		button.touch_cancelled.connect(interrupted.emit)
	MobilePlatform.bind_viewport_safe_area(self, _apply_viewport_safe_area)
	_apply_viewport_safe_area()


func apply_safe_area(insets: Dictionary) -> void:
	MobilePlatform.apply_full_rect_safe_area(self, insets)


func _apply_viewport_safe_area() -> void:
	apply_safe_area(MobilePlatform.viewport_safe_insets(self))


func release_all() -> void:
	for btn: TouchActionButton in [_left, _right, _down, _throw, _jump, _steal, _dash, _super, _pause]:
		if btn != null:
			btn.release_all()


func set_super_ready(ready: bool) -> void:
	if _super != null:
		_super.accent = ready


func set_active(active: bool) -> void:
	visible = active
	if not active:
		release_all()

