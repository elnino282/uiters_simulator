extends SceneTreeTest
## godot --headless --path game --script res://tests/shot_camera_test.gd
## G6a: the first-person camera of Ném bóng (ShotCamera, like Basketball FRVR). At every spot the ball sits at the
## bottom centre, the rim and the backboard are on screen and the hoop moves aside with the spot; the camera never
## turns, so the baseline, the backboard and the backdrop's ground line stay level and the backdrop only slides by the
## parallax of its depth; farther points draw smaller; points behind the eye are not visible; a swipe straight at the
## hoop on screen throws straight at it and the rim swipe goes in.

const PARAMS := preload("res://data/minigames/basketball/shootout.tres")
const SCREEN := Rect2(0, 0, 640, 360)


func run_tests() -> void:
	var camera := ShotCamera.new(PARAMS)
	var rim := Vector3(0, 0, PARAMS.rim_z)
	var hoop_x: Array[float] = []
	for i in PARAMS.spots.size():
		var ball := PARAMS.spot_point(i)
		camera.look_from(ball)
		var at := camera.project(ball)
		check(absf(at.x - 320.0) < 0.5 and at.y > 240.0 and at.y < 330.0, "Spot %d: the ball sits at the bottom centre (%s)" % [i, at])
		var hoop := camera.project(rim)
		hoop_x.append(hoop.x)
		check(SCREEN.grow(-40).has_point(hoop) and hoop.y < at.y - 100.0, "Spot %d: the rim is on screen, well above the ball (%s)" % [i, hoop])
		for corner: Vector3 in [Vector3(-PARAMS.board_half_width, PARAMS.board_y, PARAMS.board_z_max),
				Vector3(PARAMS.board_half_width, PARAMS.board_y, PARAMS.board_z_min)]:
			check(SCREEN.has_point(camera.project(corner)), "Spot %d: the backboard is on screen" % i)
		check(camera.scale_at(ball) > camera.scale_at(rim) * 2.0, "Spot %d: the ball draws much bigger than the rim" % i)
		for y: float in [PARAMS.baseline_y, PARAMS.board_y, PARAMS.backdrop_y]:
			var left := camera.project(Vector3(-300, y, 0))
			var right := camera.project(Vector3(300, y, 0))
			check(is_equal_approx(left.y, right.y), "Spot %d: the line at y %d stays level" % [i, y])
		var anchor := camera.project(Vector3(0, PARAMS.backdrop_y, 0))
		var depth := ball.y + PARAMS.camera_back - PARAMS.backdrop_y
		check(is_equal_approx(anchor.x, 320.0 - PARAMS.focal * ball.x / depth), "Spot %d: the backdrop slides by its parallax only" % i)
		var swipe := camera.swipe_for_rim(ball)
		check(swipe.y < 0.0, "Spot %d: the rim swipe goes up the screen" % i)
		var aim := camera.swipe_to_aim(ball, swipe)
		check(absf(aim.y) < 0.001 and is_equal_approx(aim.x, ShotSolver.power_for_rim(ball, PARAMS)), "Spot %d: a swipe at the hoop throws straight at it" % i)
		var ball_sim := BallSim.new(PARAMS)
		ball_sim.hold(ball)
		ball_sim.launch(ShotSolver.aim(ball, aim.x, aim.y, PARAMS))
		for step in 600:
			if ball_sim.is_resolved():
				break
			ball_sim.step()
		check_eq(ball_sim.phase, BallSim.Phase.SCORED, "Spot %d: and it goes in" % i)
		var tilted := camera.swipe_to_aim(ball, swipe.rotated(0.2))
		check(tilted.y > 0.0, "Spot %d: a swipe turned right throws to the right" % i)
	check(absf(hoop_x[0] - 320.0) < 0.5 and absf(hoop_x[3] - 320.0) < 0.5 \
			and hoop_x[4] > 320.0 + 40.0 and hoop_x[5] < 320.0 - 40.0, "The hoop centres on spots 0/3 and moves aside on the corners (%s)" % [hoop_x])
	camera.look_from(PARAMS.spot_point(2))
	check(not camera.is_visible(PARAMS.spot_point(2) + Vector3(0, PARAMS.camera_back + 5.0, 0)), "A point behind the eye is not visible")
	var first := camera.project(Vector3(30, -60, 10))
	camera.look_from(PARAMS.spot_point(2))
	check_eq(camera.project(Vector3(30, -60, 10)), first, "The projection is the same every time")
