class_name PingpongStage
extends Control
## The 3D layer of the table-tennis screen (PD-104): a SubViewport with its own World3D holding the court
## (PingpongCourt3D), shown through a TextureRect that fills this control. The SubViewport is the game's own
## 640 x 360 grid times the whole-number scale the window shows the game at (PingpongViewParams.pixel_scale_max),
## drawn without smoothing: the textures keep the game's big pixels, and what moves moves by screen pixels. No
## input goes into it.

const BASE := Vector2i(640, 360)

var court: PingpongCourt3D
var viewport: SubViewport
## The largest scale the layer takes (the screen lowers it on a touch screen).
var max_scale: int = 1:
	set(value):
		max_scale = maxi(value, 1)
		_fit()
var _picture: TextureRect


func build(params: PingpongParams, view: PingpongViewParams) -> void:
	max_scale = view.pixel_scale_max
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.transparent_bg = false
	viewport.gui_disable_input = true
	viewport.handle_input_locally = false
	viewport.positional_shadow_atlas_size = 0
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	# The screen places the ball and paddles itself, between ticks (GF-02): no physics interpolation on top of that.
	viewport.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(viewport)
	court = PingpongCourt3D.new()
	viewport.add_child(court)
	court.build(params, view)
	_picture = TextureRect.new()
	_picture.texture = viewport.get_texture()
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_SCALE
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_picture)
	get_tree().root.size_changed.connect(_fit)
	_fit()


## Use the largest divisor within the GPU budget. A 2x texture on a 3x canvas would stretch by 1.5x.
static func scale_for(window: Vector2i, most: int) -> int:
	@warning_ignore("integer_division")
	var display_scale := maxi(1, mini(window.x / BASE.x, window.y / BASE.y))
	var layer_scale := clampi(most, 1, display_scale)
	while display_scale % layer_scale != 0:
		layer_scale -= 1
	return layer_scale


## The SubViewport's size at `pixel_scale`.
static func pixels_for(pixel_scale: int) -> Vector2i:
	return BASE * maxi(pixel_scale, 1)


func _fit() -> void:
	if viewport != null and is_inside_tree():
		viewport.size = pixels_for(scale_for(get_tree().root.size, max_scale))
