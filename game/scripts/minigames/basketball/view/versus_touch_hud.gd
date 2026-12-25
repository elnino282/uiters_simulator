class_name VersusTouchHud
extends Control
## Touch controls for side-view 1v1 Basketball Versus (PD-068, Figma 112:294 / 63:201).
## Left: Left, Right, Jump. Right: Throw/Steal, Dash, Super and Fake/Stance. Pause sits at the upper right.

## The system took a finger away (a call, a gesture): the button was not let go on purpose.
signal interrupted

@export var fake_texture: Texture2D
@export var steal_texture: Texture2D
@export var super_unready_texture: Texture2D

@onready var _left: TouchActionButton = %LeftBtn
@onready var _right: TouchActionButton = %RightBtn
@onready var _down: TouchActionButton = %DownBtn
@onready var _throw: TouchActionButton = %ThrowBtn
@onready var _jump: TouchActionButton = %JumpBtn
@onready var _dash: TouchActionButton = %DashBtn
@onready var _super: TouchActionButton = %SuperBtn
@onready var _pause: TouchActionButton = %PauseBtn
@onready var _stance_texture: Texture2D = _down.skin_texture
@onready var _throw_texture: Texture2D = _throw.skin_texture
@onready var _super_ready_texture: Texture2D = _super.skin_texture


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for button: TouchActionButton in [_left, _right, _down, _throw, _jump, _dash, _super]:
		button.touch_cancelled.connect(interrupted.emit)
	MobilePlatform.bind_viewport_safe_area(self, _apply_viewport_safe_area)
	_apply_viewport_safe_area()


func apply_safe_area(insets: Dictionary) -> void:
	MobilePlatform.apply_full_rect_safe_area(self, insets)


func _apply_viewport_safe_area() -> void:
	apply_safe_area(MobilePlatform.viewport_safe_insets(self))


func release_all() -> void:
	for btn: TouchActionButton in [_left, _right, _down, _throw, _jump, _dash, _super, _pause]:
		if btn != null:
			btn.release_all()


func set_super_ready(ready: bool) -> void:
	var texture := _super_ready_texture if ready else super_unready_texture
	if _super.skin_texture != texture:
		_super.skin_texture = texture
		_super.accent = ready


func set_ball_possession(has_ball: bool) -> void:
	var texture := fake_texture if has_ball else _stance_texture
	if _down.skin_texture != texture:
		_down.skin_texture = texture
		_down.label_text = "Giả ném" if has_ball else "Thủ"
	var shot_texture := _throw_texture if has_ball else steal_texture
	if _throw.skin_texture != shot_texture:
		_throw.skin_texture = shot_texture
		_throw.label_text = "Ném" if has_ball else "Cướp"


func set_active(active: bool) -> void:
	visible = active
	if not active:
		release_all()


## Shows or hides the playing buttons; the Pause button stays (a lesson's demo plays by itself but can be paused).
func set_play_controls(shown: bool) -> void:
	($LeftCluster as Control).visible = shown
	($RightCluster as Control).visible = shown

