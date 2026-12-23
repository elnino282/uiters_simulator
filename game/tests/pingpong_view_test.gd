extends SceneTreeTest
## godot --headless --path game --script res://tests/pingpong_view_test.gd
## The table-tennis view without a scene (PD-104): the camera's projection and its way back onto the paddle's
## surface, the reach of the pointer, the sway, and the size of the 3D layer for a window.

const PARAMS: PingpongParams = preload("res://data/minigames/pingpong/match.tres")
const VIEW: PingpongViewParams = preload("res://data/minigames/pingpong/view.tres")


func run_tests() -> void:
	_projection()
	_pointer()
	_straight_up()
	_sway()
	_pixels()
	check(true, "Ran to the end")


func _projection() -> void:
	var camera := PingpongCamera.new(VIEW)
	check(camera.project(VIEW.look_at).is_equal_approx(Vector2(320, 180)), "The point looked at is the middle of the canvas")
	var near_left := camera.project(Vector3(-PARAMS.half_width(), 0.0, PARAMS.half_length()))
	var near_right := camera.project(Vector3(PARAMS.half_width(), 0.0, PARAMS.half_length()))
	var far_left := camera.project(Vector3(-PARAMS.half_width(), 0.0, -PARAMS.half_length()))
	var far_right := camera.project(Vector3(PARAMS.half_width(), 0.0, -PARAMS.half_length()))
	check(Rect2(0, 0, 640, 360).has_point(near_left) and Rect2(0, 0, 640, 360).has_point(far_right), "The whole table is on the canvas")
	check(near_left.y > far_left.y and is_equal_approx(near_left.y, near_right.y), "The near end is lower, and level")
	check(near_right.x - near_left.x > 1.8 * (far_right.x - far_left.x), "And about twice as wide as the far end")
	check(is_equal_approx(near_left.x + near_right.x, 640.0), "The table is centred")
	check(camera.scale_at(Vector3(0, 0, 1.0)) > camera.scale_at(Vector3(0, 0, -1.0)), "Nearer things are drawn larger")
	# A Camera3D with the same numbers projects the same pixel (the 3D layer and the pointer agree).
	var node := Camera3D.new()
	root.add_child(node)
	node.fov = VIEW.fov
	node.transform = camera.transform()
	var point := Vector3(0.4, 0.2, 0.9)
	var local := node.global_transform.affine_inverse() * point
	var half := tan(deg_to_rad(node.fov) * 0.5)
	var by_node := Vector2(320.0 + local.x / (-local.z * half) * 180.0, 180.0 - local.y / (-local.z * half) * 180.0)
	check(camera.project(point).is_equal_approx(by_node), "The scene's camera, set from it, sees a point at the same pixel")
	node.free()


func _pointer() -> void:
	var camera := PingpongCamera.new(VIEW)
	for place: Vector2 in [Vector2(0.0, 1.4), Vector2(-0.6, 0.8), Vector2(0.9, 2.0), Vector2(0.3, 0.3)]:
		var pixel := camera.project(PARAMS.seat_point(0, place.x, place.y))
		var back := camera.to_seat(pixel, PARAMS)
		check(back.distance_to(place) < 0.002, "A pointer on the paddle puts the paddle there (%s, got %s)" % [place, back])
	var low := camera.to_seat(Vector2(320, 358), PARAMS)
	var high := camera.to_seat(Vector2(320, 2), PARAMS)
	check(low.y > PARAMS.half_length() and low.y <= PARAMS.far_depth + 0.0001, "The bottom of the canvas is behind the table's end (%s)" % low)
	check(is_equal_approx(high.y, PARAMS.near_depth), "The top of the canvas is as near the net as the paddle goes")
	var left := camera.to_seat(Vector2(0, 300), PARAMS)
	var right := camera.to_seat(Vector2(640, 300), PARAMS)
	check(left.x < -PARAMS.half_width() and is_equal_approx(left.x, -right.x), "The canvas's sides reach past the table's (%s)" % left)
	var step_low := camera.to_seat(Vector2(320, 300), PARAMS).y - camera.to_seat(Vector2(320, 290), PARAMS).y
	var step_high := camera.to_seat(Vector2(320, 150), PARAMS).y - camera.to_seat(Vector2(320, 140), PARAMS).y
	check(step_low > 0.0 and step_high > step_low and step_high < step_low * 4.0,
			"A pointer going up takes the paddle toward the net, faster further away, but not wildly (%.3f, %.3f)" % [step_low, step_high])


## A pointer going straight up the canvas is a swing straight down the table, wherever on the canvas it is.
func _straight_up() -> void:
	var camera := PingpongCamera.new(VIEW)
	var sim := PingpongSim.new(PARAMS)
	for x: float in [140.0, 320.0, 500.0]:
		var from := camera.to_seat(Vector2(x, 290.0), PARAMS)
		var to := camera.to_seat(Vector2(x, 278.0), PARAMS)
		var paddle := PARAMS.seat_point(0, from.x, from.y)
		var swing := (PARAMS.seat_point(0, to.x, to.y) - paddle) * 30.0
		var out := sim.stroke(0, Vector3(paddle.x, 0.2, paddle.z), Vector3(0.0, -0.5, 3.0), Vector3.ZERO, swing)
		check(absf(out[0].x / out[0].z) < 0.04, "A pointer going up at x %d sends the ball straight (%.1f degrees off; the paddle itself goes %.1f off)" % [
				x, rad_to_deg(atan(out[0].x / -out[0].z)), rad_to_deg(atan(swing.x / -swing.z))])
		var left := camera.to_seat(Vector2(x - 8.0, 282.0), PARAMS)
		var leaning := (PARAMS.seat_point(0, left.x, left.y) - paddle) * 30.0
		check(sim.stroke(0, Vector3(paddle.x, 0.2, paddle.z), Vector3(0.0, -0.5, 3.0), Vector3.ZERO, leaning)[0].x < -0.4,
				"And one going up and to the left sends it left")


func _sway() -> void:
	var camera := PingpongCamera.new(VIEW)
	var still := camera.project(Vector3.ZERO)
	camera.set_sway(0.7)
	check(camera.eye.x > 0.0 and camera.project(Vector3.ZERO).x < still.x, "With the ball to the right the camera goes right")
	camera.set_sway(0.0)
	camera.follow(0.7)
	var one := camera.eye.x
	camera.set_sway(0.0)
	camera.follow(0.7, 0.5)
	camera.follow(0.7, 0.5)
	check(one > 0.0 and one < 0.7 * VIEW.sway and is_equal_approx(camera.eye.x, one), "It follows a share at a time, the same at any frame rate")


func _pixels() -> void:
	check_eq(VIEW.pixel_scale_max, 1, "Desktop court renders one sample per logical pixel")
	check_eq(VIEW.pixel_scale_touch, 1, "Touch court uses the same logical grid")
	check_eq(PingpongStage.pixels_for(1), Vector2i(640, 360), "The 3D layer is the game's own 640 x 360 grid")
	check_eq(PingpongStage.pixels_for(2), Vector2i(1280, 720), "Or a whole multiple of it")
	check_eq(PingpongStage.pixels_for(0), Vector2i(640, 360), "Never less than the grid")
	check_eq(PingpongStage.scale_for(Vector2i(1280, 720), 3), 2, "A 1280 x 720 window draws it at 2x")
	check_eq(PingpongStage.scale_for(Vector2i(1920, 1080), 3), 3, "A 1920 x 1080 one at 3x")
	check_eq(PingpongStage.scale_for(Vector2i(1800, 1000), 3), 2, "Between whole scales, the lower one")
	check_eq(PingpongStage.scale_for(Vector2i(2560, 1440), 2), 2, "Never above its cap (a touch screen's is lower)")
	check_eq(PingpongStage.scale_for(Vector2i(500, 300), 3), 1, "Never under the grid itself")
	check_eq(PingpongStage.scale_for(Vector2i(1920, 1080), 2), 1, "A 3x phone never resamples a 2x court at 1.5x")
	check_eq(PingpongStage.scale_for(Vector2i(2560, 1440), 3), 2, "A 4x display doubles the 2x court")
	for display in range(1, 9):
		for limit in range(1, 5):
			var layer := PingpongStage.scale_for(PingpongStage.BASE * display + Vector2i(19, 7), limit)
			check(layer > 0 and layer <= limit and display % layer == 0, "Whole pixels at %dx, cap %d" % [display, limit])
	check_eq(VIEW.pixel_rows, 360.0, "The outline's pixel is a pixel of the game's grid at any scale")
	var stage := PingpongStage.new()
	root.add_child(stage)
	stage.build(PARAMS, VIEW)
	check_eq(stage.viewport.size, PingpongStage.pixels_for(PingpongStage.scale_for(root.size, VIEW.pixel_scale_max)), "The SubViewport has the window's scale")
	stage.max_scale = 1
	check_eq(stage.viewport.size, Vector2i(640, 360), "Capped at 1 it is the grid itself")
	check(stage.viewport.msaa_3d == Viewport.MSAA_DISABLED and stage.viewport.screen_space_aa == Viewport.SCREEN_SPACE_AA_DISABLED,
			"It is drawn without smoothing")
	var picture := stage.get_child(1) as TextureRect
	check_eq(picture.texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST, "And scaled up pixel for pixel")
	# GF-02: the screen places the 3D nodes between ticks itself; a SubViewport does not inherit the Control's OFF.
	check(not stage.court.is_physics_interpolated() and not stage.court.camera.is_physics_interpolated(),
			"The 3D court and its camera are not physics interpolated")
	# The court: flat colours and pixel textures, no light.
	var court := stage.court
	var palette := _palette()
	for node in court.find_children("*", "MeshInstance3D", true, false):
		var material := (node as MeshInstance3D).material_override as StandardMaterial3D
		if material == null or material.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED:
			check(false, "%s is unshaded" % node.name)
		elif material.albedo_texture != null and material.texture_filter != BaseMaterial3D.TEXTURE_FILTER_NEAREST:
			check(false, "%s's texture is not smoothed" % node.name)
		elif material.albedo_texture == null and not palette.has(material.albedo_color.to_html(false)):
			check(false, "%s has a colour of upl_core_v1 (%s)" % [node.name, material.albedo_color.to_html(false)])
	check(court.find_children("*", "Light3D", true, false).is_empty(), "No light in the court")
	# Feedback: the paddle leans with its swing, a fast ball has a trail, a meeting shows a spark.
	court.set_camera(PingpongCamera.new(VIEW).transform())
	court.set_paddle(0, Vector3(0.0, 0.2, 1.5))
	var still := court.paddles[0].rotation
	court.set_paddle(0, Vector3(0.0, 0.2, 1.5), Vector3(3.0, 0.0, 0.0))
	var right := court.paddles[0].rotation
	court.set_paddle(0, Vector3(0.0, 0.2, 1.5), Vector3(0.0, 0.0, -4.0))
	var forward := court.paddles[0].rotation
	check(still.is_zero_approx() and right.z < 0.0 and is_zero_approx(right.x), "A swing to the right leans the paddle right")
	check(forward.x < 0.0 and is_zero_approx(forward.z), "A swing forward tips it forward")
	court.set_paddle(1, Vector3(0.0, 0.2, -1.5), Vector3(0.0, 0.0, 4.0))
	check(court.paddles[1].rotation.x > 0.0, "The far paddle tips toward the near seat")
	for step in 8:
		court.push_trail(Vector3(0.0, 0.2, 1.0 - step * 0.1))
	# (Drawn many times between two ticks, as a fast screen does: the trail is the ticks', not the frames'.)
	for frame in 5:
		court.set_ball(Vector3(0.0, 0.2, 0.3), Basis.IDENTITY, 6.0)
	var trail := court.find_children("*", "MeshInstance3D", true, false).filter(func(node: Node) -> bool:
		return node != court.ball and (node as MeshInstance3D).mesh == court.ball.mesh and node.visible and node.scale.x < 1.0)
	check_eq(trail.size(), PingpongCourt3D.TRAIL, "A fast ball draws its last places behind it")
	check(trail.all(func(node: Node) -> bool: return (node as Node3D).position.z > 0.35 and (node as Node3D).position.z < 0.65),
			"Those of the last ticks, however many frames were drawn")
	court.set_ball(Vector3(0.0, 0.2, 0.2), Basis.IDENTITY, 2.0)
	trail = trail.filter(func(node: Node) -> bool: return node.visible)
	check(trail.is_empty(), "A slow one does not")
	var low := court.shadow.scale.x
	court.set_ball(Vector3(0.0, 0.5, 0.2))
	check(court.shadow.scale.x < low and is_equal_approx(court.shadow.position.y, PingpongCourt3D.LIFT), "The shadow lies on the table and shrinks as the ball rises")
	court.set_ball(Vector3(1.2, 0.2, 0.2))
	check(court.shadow.position.y < -0.5, "Beside the table it lies on the floor")
	court.spark(Vector3(0.0, 0.2, 1.0), 5.0)
	check_eq(court.sparks_shown, 1, "A meeting shows a spark")
	stage.queue_free()


func _palette() -> Dictionary:
	var colours := {}
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art_source/palettes/upl_core_v1.json"))
	for colour: Dictionary in data.colors:
		colours[(colour.hex as String).trim_prefix("#")] = true
	return colours
