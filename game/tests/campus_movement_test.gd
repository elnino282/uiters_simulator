extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/campus_movement_test.gd

const PLAYER := preload("res://scenes/player/player.tscn")


func run_tests() -> void:
	var player := PLAYER.instantiate() as Player
	root.add_child(player)
	await ticks()
	await _test_jump(player)
	await _test_run(player)
	await _test_wall(player)
	await _test_locks(player)
	await _test_focus_loss(player)
	player.queue_free()
	await ticks()


func _test_jump(player: Player) -> void:
	var shadow := player.get_node("JumpShadow") as Sprite2D
	var ground := player.position
	var tag := player.overhead().position
	_key(KEY_SPACE, true)
	await ticks(12)
	check_eq(player.paperdoll().position.y, -Player.JUMP_HEIGHT, "Space reaches the apex")
	check_eq(player.position, ground, "A stationary jump keeps the ground position")
	check_eq((player.get_node("Camera2D") as Camera2D).global_position, ground, "The camera stays down")
	check(shadow.visible and shadow.global_position == ground + Vector2(0, 6), "Shadow marks the feet")
	check_eq(player.overhead().position, tag + player.paperdoll().position, "The name follows the head")
	check_eq((player.get_node("PlayerSilhouette") as Node2D).position, player.paperdoll().position, "The silhouette follows")
	await ticks(12)
	check(not shadow.visible and player.paperdoll().position.y == 0.0, "Lands even while held")
	await ticks(3)
	check(shadow.visible, "Holding Space starts a second hop")
	_key(KEY_SPACE, false)
	await ticks(22)
	check(not shadow.visible and player.overhead().position == tag, "Release finishes the arc and restores the tag")


func _test_run(player: Player) -> void:
	var meter := player.get_node("Stamina") as ColorRect
	_key(KEY_SHIFT, true)
	await ticks(10)
	check(not meter.visible and player.stamina.fraction == 1.0, "Shift alone costs nothing")
	_key(KEY_D, true)
	_key(KEY_W, true)
	await tap_action(&"campus_jump")
	check(player.paperdoll().position.y < 0.0, "Can jump during a sprint")
	var speed := player.velocity.length()
	check(is_equal_approx(speed, 168.0) and player.velocity.normalized().is_equal_approx(Vector2(1, -1).normalized()),
			"Shift keeps the diagonal direction and limits speed")
	check(speed < NetMovementRules.MAX_SPEED * NetMovementRules.TOLERANCE, "The room can accept sustained running")
	await ticks(118)
	check(meter.visible and is_equal_approx(player.stamina.fraction, 0.5), "Two seconds use half the bar")
	_key(KEY_W, false)
	await ticks(121)
	check_eq(player.velocity, Vector2.RIGHT * player.move_speed, "Exhaustion drops to walking")
	await ticks(60)
	check(player.stamina.exhausted and player.stamina.fraction > 0.2 and player.velocity.x == player.move_speed,
			"Held Shift cannot flicker between running and walking while recovering")
	await ticks(180)
	check(not player.stamina.exhausted and player.velocity.x > player.move_speed, "Holding Shift resumes after recovery")
	_key(KEY_SHIFT, false)
	await ticks(5)
	check(not meter.visible and player.velocity.x == player.move_speed, "Walking tops up and hides the bar")
	_key(KEY_D, false)
	await ticks()


func _test_wall(player: Player) -> void:
	var wall := StaticBody2D.new()
	wall.collision_layer = 2
	wall.position = player.position + Vector2(20, 0)
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(8, 100)
	collision.shape = shape
	wall.add_child(collision)
	root.add_child(wall)
	await ticks()
	for action: StringName in [&"move_right", &"campus_jump", &"campus_sprint"]:
		Input.action_press(action)
	await ticks(12)
	check(player.position.x <= wall.position.x - 10 and player.paperdoll().position.y < 0, "Jumping cannot bypass walls")
	check_eq(player.stamina.fraction, 1.0, "Pushing into a wall recovers stamina")
	player.release_move_keys()
	wall.queue_free()
	await ticks(15)


func _test_locks(player: Player) -> void:
	Input.action_press(&"campus_jump")
	await ticks(3)
	player.sit_at(player.position, 4.0)
	await ticks(10)
	check_eq(player.paperdoll().position.y, -4.0, "Sitting cancels the jump and preserves seat height")
	player.stand_up(player.position)
	await ticks(3)
	player.set_controls_enabled(false)
	Input.action_press(&"campus_sprint")
	Input.action_press(&"move_right")
	await ticks(5)
	check(player.velocity.is_zero_approx() and player.paperdoll().position.y == 0, "Overlay locks both actions")
	player.set_controls_enabled(true)
	await ticks(3)
	check(not Input.is_action_pressed(&"campus_sprint") and player.paperdoll().position.y == 0, "No stale input on resume")


## The key-up of a held key goes to the window that took the focus; the Web build reports that loss as WM_WINDOW_FOCUS_OUT.
func _test_focus_loss(player: Player) -> void:
	for notice: int in [Node.NOTIFICATION_APPLICATION_FOCUS_OUT, Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT, Node.NOTIFICATION_APPLICATION_PAUSED]:
		_key(KEY_D, true)
		_key(KEY_SHIFT, true)
		_key(KEY_SPACE, true)
		await ticks(5)
		check(player.velocity.x > player.move_speed and player.paperdoll().position.y < 0.0, "%d: running and jumping before" % notice)
		player.notification(notice)
		await ticks(2)
		var at := player.position
		await ticks(30)
		check(player.position == at and player.paperdoll().position.y == 0.0, "%d: a lost focus stops the player" % notice)
		check(not Input.is_action_pressed(&"campus_sprint") and not Input.is_action_pressed(&"campus_jump"),
				"%d: sprint and jump are let go" % notice)
		for code: Key in [KEY_D, KEY_SHIFT, KEY_SPACE]:
			_key(code, false)
		await ticks(2)
		_key(KEY_D, true)
		await ticks(5)
		check_eq(player.velocity.x, player.move_speed, "%d: the key walks again after the focus returns" % notice)
		_key(KEY_D, false)
		await ticks(2)


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
