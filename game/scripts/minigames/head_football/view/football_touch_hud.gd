class_name FootballTouchHud
extends Control
## Touch controls for 1v1 UIT Head Football (PD-068 Pha 3).
## Left: Left, Right, Jump; Right: Kick, Super; Pause sits at the upper right.

@export var super_unready_texture: Texture2D

@onready var _left: TouchActionButton = %LeftBtn
@onready var _right: TouchActionButton = %RightBtn
@onready var _kick: TouchActionButton = %KickBtn
@onready var _jump: TouchActionButton = %JumpBtn
@onready var _super: TouchActionButton = %SuperBtn
@onready var _pause: TouchActionButton = %PauseBtn
@onready var _super_ready_texture: Texture2D = _super.skin_texture


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	MobilePlatform.bind_viewport_safe_area(self, _apply_viewport_safe_area)
	_apply_viewport_safe_area()
	set_super_ready(false)


func apply_safe_area(insets: Dictionary) -> void:
	MobilePlatform.apply_full_rect_safe_area(self, insets)


func _apply_viewport_safe_area() -> void:
	apply_safe_area(MobilePlatform.viewport_safe_insets(self))


func release_all() -> void:
	for btn: TouchActionButton in [_left, _right, _kick, _jump, _super, _pause]:
		if btn != null:
			btn.release_all()


func set_super_ready(ready: bool) -> void:
	var texture := _super_ready_texture if ready else super_unready_texture
	if _super != null and _super.skin_texture != texture:
		_super.skin_texture = texture
		_super.accent = ready


func set_active(active: bool) -> void:
	visible = active
	if not active:
		release_all()


## Shows or hides the playing buttons; the Pause button stays (a lesson's demo plays by itself but can be paused).
func set_play_controls(shown: bool) -> void:
	($LeftCluster as Control).visible = shown
	($RightCluster as Control).visible = shown

