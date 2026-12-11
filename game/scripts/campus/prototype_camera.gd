class_name PrototypeCamera
extends Camera2D
## Inspection camera for Campus2DPrototype: follows the target on whole pixels and adds zoom.
## Mouse wheel or + / − zoom, F fits the whole campus frame, 1 resets to 1:1.

@export var target_path: NodePath
@export_range(0.05, 1.0, 0.01) var min_zoom: float = 0.1
@export_range(1.0, 8.0, 0.1) var max_zoom: float = 4.0
@export_range(1.05, 2.0, 0.01) var zoom_step: float = 1.25

var target: Node2D
## Photo mode (CHAPTER_1 §4): back to 1:1 and the zoom keys and wheel do nothing. The debug zoom works otherwise.
var zoom_locked: bool = false:
	set(value):
		zoom_locked = value
		if zoom_locked:
			_fit_mode = false
			set_zoom_level(1.0)
var _fit_mode: bool = false


func _init() -> void:
	# It follows in _physics_process; with physics interpolation (GF-02) Godot would switch it to physics anyway, warning.
	process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS


func _ready() -> void:
	top_level = true
	if target_path != NodePath():
		target = get_node_or_null(target_path) as Node2D


func set_frame(frame: Rect2) -> void:
	limit_left = floori(frame.position.x)
	limit_top = floori(frame.position.y)
	limit_right = ceili(frame.end.x)
	limit_bottom = ceili(frame.end.y)
	set_meta(&"frame", frame)


func _physics_process(_delta: float) -> void:
	if target != null and not _fit_mode:
		global_position = target.global_position.round()


## Jumps onto the target now, without the interpolation from where the camera was (GF-04): LevelHost calls it when the
## player arrives through a door, so no frame shows the old place.
func snap_to_target() -> void:
	if target != null and not _fit_mode:
		global_position = target.global_position.round()
	reset_physics_interpolation()
	reset_smoothing()
	force_update_scroll()


func set_zoom_level(z: float) -> void:
	z = clampf(z, min_zoom, max_zoom)
	zoom = Vector2(z, z)


func fit_frame() -> void:
	var frame: Rect2 = get_meta(&"frame", Rect2())
	if frame.size == Vector2.ZERO:
		return
	var view := get_viewport_rect().size
	_fit_mode = true
	set_zoom_level(minf(view.x / frame.size.x, view.y / frame.size.y))
	global_position = frame.get_center()


func _unhandled_input(event: InputEvent) -> void:
	if zoom_locked:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			set_zoom_level(zoom.x * zoom_step)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			set_zoom_level(zoom.x / zoom_step)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_EQUAL, KEY_KP_ADD:
				_fit_mode = false
				set_zoom_level(zoom.x * zoom_step)
			KEY_MINUS, KEY_KP_SUBTRACT:
				_fit_mode = false
				set_zoom_level(zoom.x / zoom_step)
			KEY_F:
				if _fit_mode:
					_fit_mode = false
					set_zoom_level(1.0)
				else:
					fit_frame()
			KEY_1:
				_fit_mode = false
				set_zoom_level(1.0)
