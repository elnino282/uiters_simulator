class_name PixelSurface
extends TextureRect
## PD-124. Route only the draw subtree into a logical canvas. Keeping the nodes in
## place preserves physics, pointer coordinates, camera, node paths and RPCs.
var _source: CanvasItem
var _buffer: SubViewport
var _level: bool
var _routed := false


static func attach(source: CanvasItem, level: bool = false) -> PixelSurface:
	var surface := PixelSurface.new()
	surface.name = "PixelSurface"
	surface._source = source
	surface._level = level
	if level:
		# The window camera already moves the scene inside the buffer.
		var background := CanvasLayer.new()
		background.layer = -1
		source.add_child(background)
		background.add_child(surface)
	else:
		var screen := source.get_parent()
		screen.add_child(surface)
		screen.move_child(surface, source.get_index())
	return surface


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hide()
	_source.visibility_changed.connect(_fit)
	get_window().size_changed.connect(_fit)
	if _level:
		RenderingServer.frame_pre_draw.connect(_sync_camera)
	_fit()


func _fit() -> void:
	if not is_inside_tree() or not is_instance_valid(_source) or not _source.is_inside_tree():
		return
	var window := get_window()
	var active := _source.is_visible_in_tree() and window.get_final_transform().get_scale().x >= 2.0
	if active:
		if _buffer == null:
			_buffer = SubViewport.new()
			_buffer.world_2d = World2D.new()
			_buffer.disable_3d = true
			_buffer.gui_disable_input = true
			_buffer.transparent_bg = not _level
			_buffer.snap_2d_transforms_to_pixel = true
			_buffer.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
			add_child(_buffer)
			texture = _buffer.get_texture()
		_buffer.size = window.content_scale_size if _level else WindowFit.BASE
		size = Vector2(_buffer.size)
	if active != _routed:
		_route(active)
	visible = active
	_sync_buffer_update(active and is_visible_in_tree())


func _sync_buffer_update(shown: bool) -> void:
	if _buffer == null:
		return
	_buffer.render_target_update_mode = SubViewport.UPDATE_ALWAYS if shown else SubViewport.UPDATE_DISABLED
	if shown and _level:
		_buffer.canvas_transform = get_viewport().canvas_transform


func _route(active: bool) -> void:
	var parent := _source.get_parent() as CanvasItem
	var canvas := parent.get_canvas_item() if parent != null else _source.get_canvas()
	RenderingServer.canvas_item_set_parent(_source.get_canvas_item(), _buffer.world_2d.canvas if active else canvas)
	_routed = active


func _sync_camera() -> void:
	if _routed:
		_buffer.canvas_transform = get_viewport().canvas_transform


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		_sync_buffer_update(is_visible_in_tree())


func _exit_tree() -> void:
	if _routed and is_instance_valid(_source) and _source.is_inside_tree():
		_route(false)
