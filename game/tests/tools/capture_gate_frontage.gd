extends SceneTree
## Renders the gate A frontage of main.tscn to PNGs (needs a real renderer, not --headless):
##   godot --path game --script res://tests/tools/capture_gate_frontage.gd -- --out C:/some/folder
## Shots: gate closed and open at 1x and 2x, both fence ends at 1x, and the player on both sides of the fence.

const SCENE: PackedScene = preload("res://scenes/main/main.tscn")

var _viewport: SubViewport
var _camera: Camera2D
var _out_dir: String


func _initialize() -> void:
	call_deferred(&"_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var k := args.find("--out")
	_out_dir = args[k + 1] if k >= 0 and k + 1 < args.size() else ProjectSettings.globalize_path("user://gate_frontage")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_viewport = SubViewport.new()
	_viewport.disable_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_viewport.snap_2d_transforms_to_pixel = true
	root.add_child(_viewport)
	var main := SCENE.instantiate() as Node2D
	_viewport.add_child(main)
	_camera = Camera2D.new()
	_viewport.add_child(_camera)
	var player := main.get_node("World/Player") as Node2D
	player.process_mode = Node.PROCESS_MODE_DISABLED
	await process_frame
	(main.get_node("Camera2D") as Camera2D).enabled = false
	(main.get_node("HUD") as CanvasLayer).visible = false
	_camera.make_current()
	player.position = Vector2(-20, 40)
	await _shot("gate_closed_1x.png", Vector2(40, 40), Vector2i(1000, 360), 1.0)
	await _shot("gate_closed_2x.png", Vector2(40, 10), Vector2i(960, 400), 2.0)
	(main.get_node("World/GateA/Barrier") as GateBarrier).open()
	await _shot("gate_open_2x.png", Vector2(40, 10), Vector2i(960, 400), 2.0)
	player.position = Vector2(-170, 50)
	await _shot("sort_left_funnel_inside_3x.png", Vector2(-170, 50), Vector2i(480, 300), 3.0)
	player.position = Vector2(-140, 70)
	await _shot("sort_left_funnel_outside_3x.png", Vector2(-170, 50), Vector2i(480, 300), 3.0)
	player.position = Vector2(-500, 135)
	await _shot("sort_slope_inside_3x.png", Vector2(-500, 150), Vector2i(480, 240), 3.0)
	player.position = Vector2(-500, 175)
	await _shot("sort_slope_outside_3x.png", Vector2(-500, 150), Vector2i(480, 240), 3.0)
	await _shot("end_left_1x.png", Vector2(-2100, 290), Vector2i(640, 360), 1.0)
	await _shot("end_right_1x.png", Vector2(700, 40), Vector2i(640, 360), 1.0)
	player.position = Vector2(-620, 165)
	await _shot("sidewalk_left_2x.png", Vector2(-560, 190), Vector2i(1000, 500), 2.0)
	await _shot("corner_left_2x.png", Vector2(-300, 200), Vector2i(1000, 620), 2.0)
	await _shot("road_gate_1x.png", Vector2(0, 170), Vector2i(1280, 720), 1.0)
	await _shot("road_right_1x.png", Vector2(560, 130), Vector2i(1000, 460), 1.0)
	await _shot("frontage_half.png", Vector2(-700, 150), Vector2i(1800, 500), 0.5)
	quit(0)


func _shot(file: String, centre: Vector2, size: Vector2i, zoom: float) -> void:
	_viewport.size = size
	_camera.position = centre
	_camera.zoom = Vector2(zoom, zoom)
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	_viewport.get_texture().get_image().save_png(_out_dir.path_join(file))
	print("wrote ", file)
