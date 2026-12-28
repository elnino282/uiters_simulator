extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/touch_controls_test.gd
## PD-068: TouchSettings (Auto / On / Off, first-touch auto-enable), VirtualStick, TouchActionButton,
## slide groups (a finger sliding ← → on the minigame pads, UI-01), CampusTouchHud visibility/hiding by mode, SettingsPage touch_mode persistence, and touch-friendly Map/SignView.

const GAME_SCENE := "res://scenes/main/game.tscn"
const TEST_SETTINGS := "user://test_touch_controls_settings.cfg"


func run_tests() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	TouchSettings.reset_session_touch()
	_test_touch_settings()
	await _test_widgets()
	await _test_floating_follow_and_deadzone()
	await _test_slide_group()
	await _test_running_jump()
	await _test_door()
	await _test_shell_integration()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


func _test_touch_settings() -> void:
	var local := LocalSettings.new(TEST_SETTINGS)
	check_eq(TouchSettings.mode_of(local), TouchSettings.Mode.AUTO, "Default touch mode is AUTO")
	check(not TouchSettings.is_enabled(local), "AUTO is disabled on desktop before any touch")
	TouchSettings.set_mode(local, TouchSettings.Mode.ON)
	check(TouchSettings.is_enabled(local), "ON enables touch controls on desktop")
	TouchSettings.set_mode(local, TouchSettings.Mode.OFF)
	check(not TouchSettings.is_enabled(local), "OFF disables touch controls")
	TouchSettings.set_mode(local, TouchSettings.Mode.AUTO)
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	TouchSettings.note_touch_event(touch)
	check(TouchSettings.is_enabled(local), "AUTO enables after first screen touch")
	TouchSettings.reset_session_touch()


func _test_widgets() -> void:
	var btn := TouchActionButton.new()
	btn.action = &"interact"
	btn.label_text = "E"
	btn.size = Vector2(44, 44)
	root.add_child(btn)
	await ticks(1)
	var touch_down := InputEventScreenTouch.new()
	touch_down.index = 0
	touch_down.pressed = true
	touch_down.position = Vector2(22, 22)
	Input.parse_input_event(touch_down)
	await ticks(1)
	check(btn.is_pressed(), "TouchActionButton presses on screen touch")
	check(Input.is_action_pressed(&"interact"), "TouchActionButton sets InputMap action")
	btn.hide()
	await ticks(1)
	check(not btn.is_pressed(), "TouchActionButton releases when hidden")
	check(not Input.is_action_pressed(&"interact"), "InputMap action is released when button hides")
	# A touch the system takes away: the button says so before it lets the action go. On the Web the browser's
	# touchcancel comes through TouchInput.cancel_touch, and the plain release Godot reports after it changes nothing.
	btn.show()
	var cancels := record(btn.touch_cancelled)
	var held_at_cancel: Array[bool] = []
	btn.touch_cancelled.connect(func() -> void: held_at_cancel.append(Input.is_action_pressed(&"interact")))
	Input.parse_input_event(touch_down)
	await ticks(1)
	TouchInput.cancel_touch(3)
	await ticks(1)
	check(btn.is_pressed() and cancels.is_empty(), "Cancelling another finger leaves the TouchActionButton held")
	TouchInput.cancel_touch(0)
	await ticks(1)
	check_eq(cancels.size(), 1, "A cancelled touch makes the TouchActionButton emit touch_cancelled")
	check(held_at_cancel == [true], "touch_cancelled comes before the action is let go")
	check(not btn.is_pressed() and not Input.is_action_pressed(&"interact"), "and the button is let go")
	var touch_up := InputEventScreenTouch.new()
	touch_up.index = 0
	touch_up.position = Vector2(22, 22)
	Input.parse_input_event(touch_up)
	await ticks(1)
	check_eq(cancels.size(), 1, "The release Godot's Web build reports after a touchcancel emits nothing more")
	Input.parse_input_event(touch_down)
	await ticks(1)
	Input.parse_input_event(touch_up)
	await ticks(1)
	check(cancels.size() == 1 and not btn.is_pressed(), "A release by the player is not a cancel")
	btn.queue_free()

	var stick := VirtualStick.new()
	stick.size = Vector2(76, 76)
	root.add_child(stick)
	await ticks(1)
	var stick_down := InputEventScreenTouch.new()
	stick_down.index = 1
	stick_down.pressed = true
	stick_down.position = Vector2(38, 38)
	Input.parse_input_event(stick_down)
	var stick_drag := InputEventScreenDrag.new()
	stick_drag.index = 1
	stick_drag.position = Vector2(70, 38)
	Input.parse_input_event(stick_drag)
	await ticks(1)
	check(Input.is_action_pressed(&"move_right"), "VirtualStick drag right triggers move_right")
	stick.hide()
	await ticks(1)
	check(not Input.is_action_pressed(&"move_right"), "VirtualStick releases move_right when hidden")
	stick.queue_free()
	await ticks(1)

	var host := Control.new()
	host.size = Vector2(640, 360)
	root.add_child(host)
	var field := LineEdit.new()
	host.add_child(field)
	var bar := TouchComposeBar.new()
	bar.enabled = true
	host.add_child(bar)
	bar.bind_field(field)
	await ticks(1)
	bar.open_for(field)
	await ticks(1)
	check(bar.visible, "TouchComposeBar opens without auto-dismissing before keyboard appears")
	bar.keyboard_height_override_px = 320
	await ticks(1)
	check(bar.visible, "TouchComposeBar remains visible while virtual keyboard is open")
	bar.keyboard_height_override_px = 0
	await ticks(TouchComposeBar.VK_CLOSE_FRAMES + 1)
	check(not bar.visible, "TouchComposeBar auto-dismisses when virtual keyboard closes (e.g. Android IME Back)")
	host.queue_free()
	await ticks(1)


## Floating-follow geometry, deadzone (no double clipping with Input.get_vector), direction reversal,
## diagonal normalization, multi-touch ownership, and fixed-stick isolation.
func _test_floating_follow_and_deadzone() -> void:
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var hud := (load("res://scenes/ui/touch/campus_touch_hud.tscn") as PackedScene).instantiate() as CampusTouchHud
	layer.add_child(hud)
	hud.configure(true, true, true)
	await ticks(2)
	var stick := hud.get_node("%Stick") as VirtualStick
	var rest_center := stick.stick_center()
	var origin := hud.size * Vector2(0.30, 0.72)

	# 1. Neutral first touch sets floating origin with zero velocity.
	_finger(0, true, origin)
	await ticks(1)
	check(stick.is_active(), "Floating stick activates on touch inside left-bottom zone")
	check(stick.stick_vector().is_zero_approx(), "First touch is neutral (zero vector)")
	var start_center_hud := stick.get_global_transform_with_canvas() * stick.stick_center()
	check(start_center_hud.distance_to(origin) < 0.5, "Floating center spawns exactly at first touch")

	# 2. Deadzone check: 4.0 px (< 14% of 34 = 4.76 px) stays zero; 6.0 px triggers immediately (no 0.2 double deadzone).
	_drag(0, origin + Vector2(4.0, 0.0))
	await ticks(1)
	check(stick.stick_vector().is_zero_approx() and Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down").is_zero_approx(),
			"Small tremor inside 14% deadzone produces zero movement")
	_drag(0, origin + Vector2(6.0, 0.0))
	await ticks(1)
	var vec_6px := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	check(vec_6px.dot(Vector2.RIGHT) > 0.99 and is_equal_approx(vec_6px.length(), 1.0),
			"Drag just past 14% deadzone (6 px) fires crisp unit direction with no double deadzone")
	var center_within := stick.get_global_transform_with_canvas() * stick.stick_center()
	check(center_within.distance_to(origin) < 0.5, "Center stays fixed while thumb remains within radius")

	# 3. Diagonal normalization (strictly unit length).
	_drag(0, origin + Vector2(20.0, -20.0))
	await ticks(1)
	var diag := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	check(is_equal_approx(diag.length(), 1.0) and diag.x > 0.7 and diag.y < -0.7,
			"Diagonal drag outputs unit-normalized vector (never faster than cardinal)")

	# 4. Follow radius: dragging 90 px right moves center +56 px so distance == radius (34 px).
	var far_pos := origin + Vector2(90.0, 0.0)
	_drag(0, far_pos)
	await ticks(1)
	var followed_hud := stick.get_global_transform_with_canvas() * stick.stick_center()
	check(is_equal_approx(followed_hud.distance_to(far_pos), stick.radius),
			"Dragging beyond radius shifts floating center to keep distance == radius")
	check(followed_hud.x > origin.x + 55.0, "Floating center actually followed the thumb right")

	# 5. Immediate 180-degree reversal from followed center (no need to drag back to original origin).
	_drag(0, followed_hud + Vector2(-12.0, 0.0))
	await ticks(1)
	check(Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down").dot(Vector2.LEFT) > 0.99,
			"Immediate 180-degree reversal works around followed center")

	# 6. Multi-touch ownership: second finger in stick zone cannot steal or reset the stick.
	_finger(1, true, origin)
	await ticks(1)
	var still_followed := stick.get_global_transform_with_canvas() * stick.stick_center()
	check(still_followed.distance_to(followed_hud) < 0.5 and Input.is_action_pressed(&"move_left"),
			"Second finger in activation zone cannot steal ownership")
	_finger(1, false, origin)

	# 7. Dragging far into the right half keeps ownership.
	var right_half := hud.size * Vector2(0.75, 0.72)
	_drag(0, right_half)
	await ticks(1)
	check(stick.is_active() and Input.is_action_pressed(&"move_right"),
			"Original finger keeps steering when dragged outside left activation zone")

	# 8. Release stops immediately and returns stick to rest position.
	_finger(0, false, right_half)
	await ticks(1)
	check(not stick.is_active() and stick.stick_center().distance_to(rest_center) < 0.5
			and Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down").is_zero_approx(),
			"Release stops movement immediately and returns floating stick to rest")

	# 9. Fixed stick (floating = false) never moves its center even when dragged far beyond radius.
	var fixed := VirtualStick.new()
	fixed.floating = false
	fixed.size = Vector2(76, 76)
	layer.add_child(fixed)
	await ticks(1)
	var fixed_rest := fixed.stick_center()
	_finger(2, true, fixed_rest)
	_drag(2, fixed_rest + Vector2(6, 0))
	await ticks(1)
	check(not Input.is_action_pressed(&"move_right"), "Fixed stick keeps its original 18% deadzone")
	_drag(2, fixed_rest + Vector2(17, 0))
	await ticks(1)
	check(is_equal_approx(Input.get_action_strength(&"move_right"), 0.5),
			"Half a radius on a fixed stick still sends half strength")
	_drag(2, fixed_rest + Vector2(100.0, 0.0))
	await ticks(1)
	check(fixed.stick_center().distance_to(fixed_rest) < 0.5,
			"Fixed minigame stick center never drifts when dragged beyond radius")
	TouchInput.cancel_touch(2)
	await ticks(1)
	check(not fixed.is_active(), "Touch cancel releases fixed stick cleanly")

	layer.queue_free()
	await ticks(1)


## UI-01: a finger held on ← that slides onto → without lifting lets the first action go and presses the second;
## lifting it lets both go. Action buttons such as Thủ and Nhảy take their own touches.
func _test_slide_group() -> void:
	var pads := {
		"res://scenes/minigames/basketball/versus_touch_hud.tscn": [&"move_left", &"move_right"],
		"res://scenes/minigames/head_football/football_touch_hud.tscn": [&"hf_p1_left", &"hf_p1_right"],
		"res://scenes/minigames/badminton/badminton_touch_hud.tscn": [&"bd_left", &"bd_right"],
	}
	for path: String in pads:
		var actions: Array = pads[path]
		var hud := (load(path) as PackedScene).instantiate() as Control
		root.add_child(hud)
		await ticks(1)
		var left := hud.get_node("%LeftBtn") as TouchActionButton
		var right := hud.get_node("%RightBtn") as TouchActionButton
		var at := func(btn: Control) -> Vector2: return root.get_final_transform() * btn.get_global_rect().get_center()
		var down := InputEventScreenTouch.new()
		down.index = 0
		down.pressed = true
		down.position = at.call(left)
		Input.parse_input_event(down)
		await ticks(1)
		check(Input.is_action_pressed(actions[0]), "%s: a finger on ← presses %s" % [hud.name, actions[0]])
		var drag := InputEventScreenDrag.new()
		drag.index = 0
		drag.position = at.call(right)
		Input.parse_input_event(drag)
		await ticks(1)
		check(not Input.is_action_pressed(actions[0]) and Input.is_action_pressed(actions[1]),
				"%s: sliding onto → lets %s go and presses %s in one frame" % [hud.name, actions[0], actions[1]])
		check(not left.is_pressed() and right.is_pressed(), "%s: → shows pressed, ← does not" % hud.name)
		if hud is VersusTouchHud:
			drag.position = at.call(hud.get_node("%DownBtn"))
			Input.parse_input_event(drag)
			await ticks(1)
			check(Input.is_action_pressed(actions[1]) and not Input.is_action_pressed(&"move_down"),
					"VersusTouchHud: dragging from the direction pad onto Thủ keeps the direction held")
		drag.position = at.call(hud.get_node("%JumpBtn"))
		Input.parse_input_event(drag)
		await ticks(1)
		check(Input.is_action_pressed(actions[1]) and not (hud.get_node("%JumpBtn") as TouchActionButton).is_pressed(),
				"%s: off the group the last button stays held; Nhảy is not in the group" % hud.name)
		var up := InputEventScreenTouch.new()
		up.index = 0
		up.pressed = false
		up.position = drag.position
		Input.parse_input_event(up)
		await ticks(1)
		var any_held := false
		for action: StringName in actions:
			any_held = any_held or Input.is_action_pressed(action)
		check(not any_held and not left.is_pressed() and not right.is_pressed(), "%s: lifting the finger lets every action go" % hud.name)
		hud.queue_free()
		await ticks(1)


func _finger(index: int, down: bool, at: Vector2) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = at
	event.pressed = down
	root.push_input(event, true)


func _test_running_jump() -> void:
	var player := (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as Player
	var hud := (load("res://scenes/ui/touch/campus_touch_hud.tscn") as PackedScene).instantiate() as CampusTouchHud
	root.add_child(player)
	var layer := CanvasLayer.new()
	root.add_child(layer)
	layer.add_child(hud)
	hud.configure(true, true, true)
	await ticks(2)
	var stick := (hud.get_node("%Stick") as Control).get_global_rect().get_center()
	var hand := hud.get_node("%InteractBtn") as TouchActionButton
	var tap := hand.get_global_rect().get_center()
	var jump := hud.get_node("%JumpBtn") as TouchActionButton
	var up := jump.get_global_rect()
	check(is_equal_approx(jump.skin_tint.a, VirtualStick.IDLE_ALPHA)
			and is_equal_approx(hand.skin_tint.a, VirtualStick.IDLE_ALPHA), "Both action buttons match the idle stick opacity")
	check(hud.right_buttons.get_global_rect().encloses(up), "The quest arrow avoids the entire jump button")
	check(up.size == Vector2(48, 48) and jump.skin_texture != null and up.end.y < hand.get_global_rect().position.y,
			"The jump arrow has its own touch area above the hand")
	var taps := record(hand.tapped)
	var start := hud.size * Vector2(0.38, 0.75)
	_finger(0, true, start)
	await ticks(2)
	check(player.velocity.is_zero_approx(), "Touching away from home sets a neutral origin")
	_drag(0, start + Vector2(-34, 0))
	await ticks(2)
	check_eq(player.velocity, Vector2.LEFT * player.move_speed, "Steer relative to the new origin")
	_finger(0, false, start)
	await ticks(2)
	check(player.velocity.is_zero_approx(), "Releasing the floating stick stops movement")
	_finger(0, true, hud.size * Vector2(0.65, 0.7))
	_drag(0, start)
	await ticks(2)
	check(player.velocity.is_zero_approx(), "Dragging in from the right does not take the stick")
	_finger(0, false, start)
	_finger(1, true, stick)
	_drag(1, stick + Vector2.RIGHT * 34)
	_finger(2, true, tap)
	await ticks(5)
	check_eq(player.velocity, Vector2.RIGHT * player.move_speed, "Start walking while the tap is undecided")
	hud.set_has_focus(true, &"interact_alt", "Ra sân")
	check(is_equal_approx(hand.skin_tint.a, VirtualStick.IDLE_ALPHA), "Interaction focus preserves the hand opacity")
	await ticks(12)
	check(player.velocity.x > player.move_speed and player.stamina.fraction < 1.0, "Holding through a focus change sprints")
	_finger(3, true, up.get_center())
	await ticks(4)
	check(player.paperdoll().position.y < 0 and player.velocity.x > player.move_speed, "Three fingers steer, sprint and jump together")
	_finger(3, false, up.get_center())
	_finger(2, false, tap)
	await ticks(3)
	check(player.velocity.x == player.move_speed and taps.is_empty(), "Releasing sprint keeps walking without interacting")
	_finger(2, true, tap)
	await ticks(2)
	TouchInput.cancel_touch(2)
	await ticks(2)
	check(taps.is_empty() and not hand.is_pressed(), "A system cancellation never taps")
	_finger(2, true, tap)
	await ticks(15)
	TouchInput.cancel_touch(2)
	await ticks(2)
	check(not Input.is_action_pressed(&"campus_sprint") and taps.is_empty(), "Cancelled sprint releases without a tap")
	for notice: int in [Node.NOTIFICATION_APPLICATION_FOCUS_OUT, Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		_finger(1, true, stick)
		_drag(1, stick + Vector2.RIGHT * 34)
		_finger(2, true, tap)
		await ticks(2)
		hud.notification(notice)
		await ticks(15)
		check(not hand.is_pressed() and not Input.is_action_pressed(&"campus_sprint") and taps.is_empty(),
				"%d: focus loss cancels the pending gesture" % notice)
		check(player.velocity.is_zero_approx() and not Input.is_action_pressed(&"move_right"), "%d: and lets the stick go" % notice)
		_finger(2, true, tap)
		await ticks(15)
		hud.notification(notice)
		await ticks(2)
		check(not Input.is_action_pressed(&"campus_sprint") and taps.is_empty(), "%d: and ends a held sprint" % notice)
	_finger(1, true, stick)
	_drag(1, stick + Vector2.RIGHT * 34)
	_finger(2, true, tap)
	_finger(3, true, up.get_center())
	await ticks(16)
	hud.configure(true, false, true)
	await ticks(2)
	check(not Input.is_action_pressed(&"campus_sprint") and not Input.is_action_pressed(&"campus_jump")
			and player.velocity.is_zero_approx() and taps.is_empty(), "Leaving exploration releases every finger")
	layer.queue_free()
	player.queue_free()
	await ticks()


## A door hides the HUD while its curtain is closed and can change the view (PD-069). A thumb still on the stick then
## walks the player on, as a held key does; a lifted one, a lost focus or a menu does not.
func _test_door() -> void:
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var hud := (load("res://scenes/ui/touch/campus_touch_hud.tscn") as PackedScene).instantiate() as CampusTouchHud
	layer.add_child(hud)
	hud.configure(true, true, true)
	await ticks(2)
	var stick := hud.get_node("%Stick") as Control
	var at := stick.get_global_rect().get_center()
	var up := at + Vector2(0, -34)
	_finger(0, true, at)
	_drag(0, up)
	await ticks(1)
	check(Input.is_action_pressed(&"move_up"), "The thumb pushes up before the door")
	hud.configure(true, true, true, true)
	await ticks(1)
	check(not hud.visible and not Input.is_action_pressed(&"move_up"), "The curtain hides the HUD and lets the direction go")
	hud.configure(true, true, true)
	await ticks(1)
	check(is_equal_approx(Input.get_action_strength(&"move_up"), 1.0), "A thumb that never moved walks on after the curtain")
	hud.configure(true, true, true, true)
	_drag(0, at + Vector2(34, 0))
	hud.configure(true, true, true)
	await ticks(1)
	check(Input.is_action_pressed(&"move_right") and not Input.is_action_pressed(&"move_up"), "A turn behind the curtain counts")
	_drag(0, up)
	await ticks(1)

	# From a wide view to the 640x360 stage: the stick moves on the screen, the thumb does not.
	_finger(0, false, up)
	var window_size := root.size
	root.size = Vector2i(2532, 1170)
	WindowFit.apply(root, true)
	await ticks(2)
	at = stick.get_global_rect().get_center()
	_finger(0, true, at)
	_drag(0, at + Vector2(0, -34))
	var thumb := root.get_final_transform() * (at + Vector2(0, -34))
	await ticks(1)
	hud.configure(true, true, true, true)
	WindowFit.apply(root)
	await ticks(1)
	check(not (root.get_final_transform() * stick.get_global_rect()).has_point(thumb), "The stick moved from under the thumb")
	hud.configure(true, true, true)
	await ticks(1)
	check_eq(Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down"), Vector2.UP, "The thumb still pushes up in the new view")
	_drag(0, root.get_final_transform().affine_inverse() * (thumb + Vector2(1, 0)))
	await ticks(1)
	check(Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down").dot(Vector2.UP) > 0.99, "and so does its next small move")
	_finger(0, false, at)

	# The window itself changes under a held thumb (a phone browser's address bar folds away, the phone turns): the stick
	# is steered from its new place.
	for resized: Vector2i in [Vector2i(2532, 1020), Vector2i(1170, 2532)]:
		root.size = Vector2i(2532, 1170)
		WindowFit.apply(root, true)
		await ticks(2)
		at = stick.get_global_rect().get_center()
		_finger(0, true, at)
		_drag(0, at + Vector2(0, -34))
		root.size = resized
		WindowFit.apply(root, true)
		await ticks(2)
		_drag(0, stick.get_global_rect().get_center() + Vector2(0, -34))
		await ticks(1)
		check(Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down").dot(Vector2.UP) > 0.99,
				"%s: up is up after the window changed" % resized)
		_finger(0, false, at)
	# Away from the home pad the thumb goes on where it is.
	root.size = Vector2i(2532, 1170)
	WindowFit.apply(root, true)
	await ticks(2)
	at = hud.size * Vector2(0.4, 0.75)
	_finger(0, true, at)
	_drag(0, at + Vector2(0, -25))
	thumb = root.get_final_transform() * (at + Vector2(0, -25))
	root.size = Vector2i(2532, 1020)
	WindowFit.apply(root, true)
	await ticks(2)
	_drag(0, root.get_final_transform().affine_inverse() * thumb + Vector2(0, -2))
	await ticks(1)
	check(Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down").dot(Vector2.UP) > 0.99,
			"A floating thumb still walks up after the window changed")
	_finger(0, false, at)
	root.size = window_size
	WindowFit.apply(root)
	await ticks(2)

	at = stick.get_global_rect().get_center()
	for lost: Callable in [func() -> void: _finger(0, false, at), func() -> void: TouchInput.cancel_touch(0),
			func() -> void: hud.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT),
			func() -> void: hud.configure(true, false, true)]:
		_finger(0, true, at)
		_drag(0, at + Vector2(0, -34))
		hud.configure(true, true, true, true)
		await ticks(1)
		lost.call()
		await ticks(1)
		hud.configure(true, true, true)
		await ticks(1)
		check(not Input.is_action_pressed(&"move_up"), "A thumb that left behind the curtain does not walk on")
		_finger(0, true, at + Vector2(0, -20))
		_drag(0, at + Vector2(0, -42))
		await ticks(1)
		check(Input.is_action_pressed(&"move_up"), "and the stick takes the next one")
		_finger(0, false, at)
		await ticks(1)
	layer.queue_free()
	await ticks(1)


func _drag(index: int, at: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = at
	root.push_input(event, true)


func _test_shell_integration() -> void:
	var local := LocalSettings.new(TEST_SETTINGS)
	TouchSettings.set_mode(local, TouchSettings.Mode.ON)
	var game := (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	root.add_child(game)
	current_scene = game
	await ticks(3)
	check(game.touch_hud.visible, "CampusTouchHud is visible when touch_mode is ON and exploring")
	check(not game.key_hints.visible, "KeyHints is hidden while CampusTouchHud is active")
	game.apply_safe_area({"left": 12.0, "top": 6.0, "right": 24.0, "bottom": 8.0})
	await ticks(1)
	var menu_rect := (game.touch_hud.get_node("%MenuBtn") as Control).get_global_rect()
	check(game.clock_panel.get_global_rect().end.x < menu_rect.position.x, "The clock stays beside Menu inside the safe area")
	var move_hint := game.touch_hud.get_node("%MoveHint") as Control
	check(move_hint.is_visible_in_tree() and move_hint.size.y <= 22.0, "The first touch movement hint fits on one line")
	for step: int in 34:
		game.hud._on_player_motion(Vector2.RIGHT, Vector2.RIGHT * Engine.physics_ticks_per_second)
	check(not move_hint.visible, "The touch movement hint clears once the player has walked")
	game.gameplay.modes.request(ModeController.Mode.MENU)
	game._refresh_bottom_hud()
	await ticks(1)
	check(not game.touch_hud.visible, "CampusTouchHud hides when entering MENU mode")
	var map := game.level_host.facade().campus_map
	map.locked = false
	await tap_action(&"toggle_map")
	check(not map.visible, "toggle_map action does not open map while MENU holds controls")
	game.gameplay.modes.release(ModeController.Mode.MENU)
	game._refresh_bottom_hud()
	await ticks(1)
	check(game.touch_hud.visible, "CampusTouchHud returns when back in EXPLORE")
	await tap_action(&"toggle_map")
	check(map.visible, "toggle_map action opens map in EXPLORE")
	(game.game_menu.get_node("%Close") as Button).pressed.emit()
	await ticks(1)
	check(not map.visible, "GameMenu Close button closes map when over_map")
	game.menu.open(GameMenu.Tab.SETTINGS)
	await ticks(1)
	check(game.game_menu.visible, "Settings tab opens")
	(game.game_menu.get_node("%Close") as Button).pressed.emit()
	await ticks(1)
	check(not game.game_menu.visible, "GameMenu Close button closes Settings tab")
	game.menu.open(GameMenu.Tab.WARDROBE)
	await ticks(1)
	check(game.wardrobe_screen.visible, "Wardrobe tab opens")
	(game.wardrobe_screen.get_node("%Close") as Button).pressed.emit()
	await ticks(1)
	check(not game.wardrobe_screen.visible, "WardrobeScreen Close button closes Wardrobe")
	await _test_tower_b_exit(game)
	await _tap_seat(game, "campus/Benches_Item_003.1")
	await _walk_through_door(game)
	await _tap_seat(game, "level_toa_a/BenchStone1.0")
	game.queue_free()
	await ticks(1)

	var cal := (load("res://scenes/minigames/piano/piano_calibration.tscn") as PackedScene).instantiate() as PianoCalibration
	root.add_child(cal)
	cal.open(0)
	cal.clock.start(Time.get_ticks_usec(), 0)
	await ticks(1)
	var tap_ev := InputEventScreenTouch.new()
	tap_ev.pressed = true
	(cal.get_node("%BigKey") as Control).gui_input.emit(tap_ev)
	await ticks(1)
	check_eq(cal.errors.size(), 1, "PianoCalibration BigKey accepts tap input")
	cal.queue_free()
	await ticks(1)


## Into Tòa A with the thumb on the stick: it walks the player on once the curtain is open.
func _walk_through_door(game: GameShell) -> void:
	game.gameplay.state.has_student_card = true
	var stick := game.touch_hud.get_global_rect().position + game.touch_hud.size * Vector2(0.35, 0.78)
	check(not (game.touch_hud.get_node("%Stick") as Control).get_global_rect().has_point(stick),
			"The door walk starts outside the home pad")
	_finger(1, true, stick)
	_drag(1, stick + Vector2(0, -34))
	game._on_exit_requested(&"level_toa_a", &"entrance")
	await ticks(1)
	check(game.scene_transition.is_playing() and not Input.is_action_pressed(&"move_up"), "The door's curtain closes and the player stops")
	await through_door(game.scene_transition)
	check_eq(game.level_host.facade().level_id, &"level_toa_a", "The door leads into Tòa A")
	var at := game.gameplay.player.global_position
	await ticks(10)
	check(game.gameplay.player.global_position.y < at.y - 10.0, "The held thumb walks the player on in Tòa A")
	_finger(1, false, stick)
	await ticks(1)


## Enter at the paved side by Tòa E and tap the exit at the camera's lower-right limit.
func _test_tower_b_exit(game: GameShell) -> void:
	game.apply_safe_area({})
	var hud := game.touch_hud
	var button := hud.get_node("%InteractBtn") as TouchActionButton
	var chat := hud.get_node("%ChatBtn") as Control
	var jump := hud.get_node("%JumpBtn") as Control
	var home := button.get_global_rect()
	var cluster := hud.right_buttons.get_global_rect()
	var chat_home := chat.get_global_rect()
	var jump_home := jump.get_global_rect()
	var keys_right := game.key_hints.offset_right
	var campus := game.level_host.facade()
	campus.player.global_position = Vector2(317, -1454)
	await ticks(6)
	var prompt := game.gameplay.prompt
	check(prompt.is_visible_in_tree() and prompt.text.contains("Vào Tòa C"), "The side door offers entry from the pavement")
	var stamina := campus.player.stamina
	_finger(1, true, button.get_global_rect().get_center())
	await ticks(18)
	_finger(1, false, button.get_global_rect().get_center())
	await ticks(2)
	check(game.level_host.facade() == campus and not game.scene_transition.is_playing(), "Holding by the door never enters")
	await tap_action(&"interact")
	await through_door(game.scene_transition)
	var floor := game.level_host.facade()
	check_eq(floor.level_id, &"level_toa_c_f1", "Interact enters Tòa C")
	if floor.level_id != &"level_toa_c_f1":
		return
	check(floor.player.stamina == stamina, "The door keeps the same stamina pool")
	check(floor.detector.focus == null, "Arrival triggers neither the stair nor the street door")
	check(hud.right_buttons.get_global_rect() == cluster and button.get_global_rect() == home,
			"Entering beside stair B keeps the touch cluster in place")
	check(game.key_hints.offset_right < keys_right, "The desktop key strip clears the doorway")
	floor.player.global_position = Vector2(1450, 320)
	await ticks(5)
	check_eq(hud.right_buttons.get_global_rect(), cluster, "Walking into the corridor keeps the touch cluster in place")
	check_eq(game.key_hints.offset_right, keys_right, "The desktop strip returns to the corner")
	floor.player.global_position = Vector2(1598, 280)
	await ticks(5)
	check(button.label_text == "Lên" and button.get_global_rect() == home, "The stair changes the action without moving it")
	var stair_hit := prompt.get_global_transform_with_canvas() * prompt.touch_hit_rect()
	check(prompt.is_visible_in_tree() and not stair_hit.intersects(jump_home), "The stair prompt clears Jump")
	floor.player.global_position = Vector2(1600, 336)
	await ticks(8)
	hud.configure(true, true, true)
	check(floor.detector.focus == floor.corner_exit and button.label_text == "Ra", "The action changes to Ra at the street door")
	var feet := floor.player.get_global_transform_with_canvas().origin
	var player_rect := Rect2(feet - Vector2(8, 24), Vector2(16, 32))
	var hit := prompt.get_global_transform_with_canvas() * prompt.touch_hit_rect()
	check(prompt.is_visible_in_tree() and prompt.text.contains("Ra ngoài") and not hit.intersects(player_rect), "The exit prompt clears the player")
	check_eq(button.get_global_rect(), home, "Ra stays at the normal interaction position")
	check_eq(chat.get_global_rect(), chat_home, "Chat stays in place at the exit")
	check_eq(jump.get_global_rect(), jump_home, "Jump stays in place at the exit")
	for control: Control in [button, chat, jump]:
		check(not control.get_global_rect().intersects(hit), "The exit prompt remains tappable beside " + control.name)
	var tap := button.get_global_rect().get_center()
	for down in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = tap
		event.pressed = down
		root.push_input(event, true)
		await ticks(2)
	await through_door(game.scene_transition)
	check(game.level_host.facade() == campus and campus.player.global_position == campus.spawn_point(&"toa_c_tower_b_door").global_position, "A tap returns to the matching campus door")
	check(button.get_global_rect() == home and not button.is_pressed(), "Switching levels keeps the button in place and releases the tap")


func _tap_seat(game: GameShell, id: String) -> void:
	var facade := game.level_host.facade()
	var point := NetServer.BENCHES.position_of(facade.bench_seats.level, id)
	facade.player.global_position = point + BenchPlaces.stand_offset(id)
	# The previous doorway can leave the player facing the adjacent seat.
	facade.player.face_toward(point)
	await ticks(10)
	var prompt := game.gameplay.prompt
	check(prompt.is_visible_in_tree() and prompt.text.contains("Ngồi") and prompt.touch_enabled, "Touch prompt at " + id)
	for down in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = prompt.get_global_rect().get_center()
		event.pressed = down
		root.push_input(event, true)
		await ticks(2)
	check(facade.bench_seats.is_seated() and facade.player.global_position == point, "Tapping sits at " + id)
	await ticks(8)
	check(not prompt.visible, "The prompt clears after sitting")
