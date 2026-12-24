extends SceneTree
## Run: godot --headless --path game --script res://tests/player_day2_test.gd

const PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")
const ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down"]

var failures: int = 0
var checks: int = 0
var player: CharacterBody2D
var sprite: Paperdoll
var camera: Camera2D


func _initialize() -> void:
    call_deferred(&"_run")


func _run() -> void:
    # Keep the controller regression independent of evolving campus geography.
    var world := Node2D.new()
    player = PLAYER_SCENE.instantiate() as CharacterBody2D
    player.name = "Player"
    world.add_child(player)
    var wall := StaticBody2D.new()
    wall.collision_layer = 2
    wall.collision_mask = 0
    wall.position = Vector2(365, 190)
    var collision := CollisionShape2D.new()
    var shape := RectangleShape2D.new()
    shape.size = Vector2(170, 120)
    collision.shape = shape
    wall.add_child(collision)
    world.add_child(wall)
    root.add_child(world)
    player = world.get_node("Player") as CharacterBody2D
    sprite = player.get_node("Paperdoll") as Paperdoll
    camera = player.get_node("Camera2D") as Camera2D
    await _tick()
    _check(_anim() == &"idle_down", "Starts idle facing down")
    # PD-078: a 24x32 paperdoll (v03); every direction has its own sheet row and a 6-step walk.
    _check(sprite.layer_texture(&"body").get_size() == Vector2(Paperdoll.CELL_SIZE * Vector2i(Paperdoll.COLUMNS, Paperdoll.ROWS)), "Paperdoll sheet is 12 x 4 frames of 24x32")
    _check(Paperdoll.WALK_COLUMNS.size() >= 3, "Walk has distinct poses")
    for direction in ["up", "down", "left", "right"]:
        _check(Paperdoll.ROW_OF.has(StringName(direction)), "Direction has a row: " + direction)

    # Physical keyboard events exercise the real input map, not only action names.
    var keys: Array[Key] = [KEY_W, KEY_UP, KEY_S, KEY_DOWN, KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT]
    var directions: Array[Vector2] = [Vector2.UP, Vector2.UP, Vector2.DOWN, Vector2.DOWN, Vector2.LEFT, Vector2.LEFT, Vector2.RIGHT, Vector2.RIGHT]
    var names: Array[String] = ["up", "up", "down", "down", "left", "left", "right", "right"]
    for index in keys.size():
        player.position = Vector2(100, 100)
        _key(keys[index], true)
        await _tick()
        _check(player.velocity.is_equal_approx(directions[index] * player.move_speed), "Keyboard movement: " + OS.get_keycode_string(keys[index]))
        _check(_anim() == StringName("walk_" + names[index]), "Walk facing: " + names[index])
        _key(keys[index], false)
        await _tick()
        var stopped_at := player.position
        await _tick()
        _check(player.position.is_equal_approx(stopped_at), "Release stops movement")
        _check(_anim() == StringName("idle_" + names[index]), "Release retains facing: " + names[index])

    var cardinal_distance: float = await _travel([&"move_right"], 12)
    for horizontal in [&"move_left", &"move_right"]:
        for vertical in [&"move_up", &"move_down"]:
            var diagonal_distance: float = await _travel([horizontal, vertical], 12)
            _check(absf(diagonal_distance - cardinal_distance) < 0.05, "Diagonal distance matches cardinal: %s/%s" % [horizontal, vertical])

    # Opposing keys cancel without changing last facing.
    var previous_animation: StringName = _anim()
    Input.action_press(&"move_left")
    Input.action_press(&"move_right")
    await _tick()
    _check(player.velocity.is_zero_approx(), "Opposing keys cancel")
    _check(_anim() == previous_animation, "Opposing keys preserve idle facing")
    _release_actions()

    # GF-08: the body is a strip at the feet (12x8, -1..+7 below the origin), so it stops against objects by the feet;
    # its top stays above the origin, the Y-sort point, so a body stopped below an object is drawn in front of it.
    var foot := player.get_node("CollisionShape2D") as CollisionShape2D
    var foot_box := (foot.shape as RectangleShape2D).size
    _check(is_equal_approx(foot.position.y + foot_box.y / 2.0, 7.0), "The collision box's bottom edge is at +7")
    _check(foot_box.y <= 8.0, "The collision box is at most 8 px tall (%.0f)" % foot_box.y)
    _check(foot.position.y - foot_box.y / 2.0 <= -1.0, "The collision box's top edge is at least 1 px above the origin")
    player.position = Vector2(260, 180)
    Input.action_press(&"move_right")
    for step in 30:
        await _tick()
    _check(player.position.x <= 274.1 and player.position.x >= 273.5, "The obstacle blocks the 12 px wide foot box")
    _check(player.get_slide_collision_count() > 0, "Body reports wall collision")
    _check(_anim() == &"idle_right", "Fully blocked movement idles facing the wall")
    Input.action_press(&"move_down")
    var before_slide := player.position
    for step in 10:
        await _tick()
    _check(player.position.y > before_slide.y + 10.0 and player.position.x <= 274.1, "Diagonal motion slides along the wall")
    _check(_anim() == &"walk_right", "Sliding animates with stable diagonal facing")
    _release_actions()
    await _tick()

    # GF-01: a top-down body floats, so a diagonal wall makes it slide instead of stopping it.
    _check(player.motion_mode == CharacterBody2D.MOTION_MODE_FLOATING, "Player uses the floating motion mode")
    for degrees in [46.0, 44.0]:
        await _check_diagonal_slide(world, degrees)

    await _check_interpolation(world)

    # Fractional physics coordinates must not leak into camera coordinates.
    player.position = Vector2(101.25, 103.75)
    await _tick()
    _check(camera.global_position == player.global_position.round(), "Camera follows on the pixel grid")
    var previous_zoom := camera.zoom
    camera.zoom = Vector2(2, 2)
    await _tick()
    _check(camera.zoom == Vector2(2, 2), "Native camera zoom is configurable")
    camera.zoom = previous_zoom
    camera.limit_left = 0
    camera.limit_top = 0
    camera.limit_right = 1200
    camera.limit_bottom = 760
    await _tick()
    var center := camera.get_screen_center_position()
    _check(center.x >= 320.0 and center.y >= 180.0, "Native camera limits constrain the visible viewport")

    if "--visual" in OS.get_cmdline_user_args():
        await _check_rendered_camera()
        await _check_zoomed_face()

    world.queue_free()
    await process_frame
    if failures == 0:
        print("DAY2 PASS: %d checks" % checks)
    else:
        push_error("DAY2 FAIL: %d/%d checks failed" % [failures, checks])
    quit(0 if failures == 0 else 1)


func _check_rendered_camera() -> void:
    # Run with --fixed-fps 60 --resolution 1280x720 --script res://tests/player_day2_test.gd -- --visual.
    # Compare against the current pose so intentional head bob is not mistaken for camera drift.
    camera.limit_left = -10000000
    camera.limit_top = -10000000
    camera.limit_right = 10000000
    camera.limit_bottom = 10000000
    player.position = Vector2(100, 100)
    Input.action_press(&"move_right")
    Input.action_press(&"move_down")
    player.reset_physics_interpolation()
    camera.call(&"snap_to_target")
    var seen_frames: Dictionary = {}
    for step in 24:
        await _tick()
        await RenderingServer.frame_post_draw
        var frame := sprite.current_frame()
        seen_frames[frame] = true
        var image := root.get_texture().get_image()
        var scale := image.get_width() / 640
        var origin := image.get_size() / 2 + Vector2i(Paperdoll.CELL_OFFSET) * scale
        var cell := Vector2i(sprite.current_column(), Paperdoll.ROW_OF[sprite.facing]) * Paperdoll.CELL_SIZE
        var mask := Image.create_empty(24, 32, false, Image.FORMAT_RGBA8)
        for layer: StringName in Paperdoll.LAYER_ORDER:
            var texture := sprite.layer_texture(layer)
            if texture != null:
                mask.blend_rect(texture.get_image(), Rect2i(cell, Paperdoll.CELL_SIZE), Vector2i.ZERO)
        var background := image.get_pixel(0, 0)
        var aligned := scale > 0 and not mask.is_empty() and mask.get_used_rect().has_area()
        for y in 32 * scale:
            for x in 24 * scale:
                var visible_pixel := image.get_pixelv(origin + Vector2i(x, y)) != background
                if visible_pixel != (mask.get_pixel(x / scale, y / scale).a > 0.0):
                    aligned = false
                    break
            if not aligned:
                break
        _check(aligned, "Rendered player matches the centred pose at step %d, frame %d" % [step, frame])
    _check(seen_frames.size() > 1, "Walk animation advances frames while moving")
    _release_actions()
    await _tick()


## One wheel step out on campus used to skip both eye columns and the mouth row.
func _check_zoomed_face() -> void:
    root.size = WindowFit.BASE
    camera.zoom = Vector2.ONE / 1.25
    camera.call(&"snap_to_target")
    player.set_physics_process(false)
    sprite.set_process(false)
    var body := sprite.layer_texture(&"body").get_image()
    sprite.update_motion(Vector2.DOWN, Vector2.ZERO)
    for step in range(-1, Paperdoll.WALK_COLUMNS.size()):
        if step == 0:
            sprite.update_motion(Vector2.DOWN, Vector2.DOWN * sprite.full_speed)
        elif step > 0:
            sprite._process(1.0 / Paperdoll.WALK_FPS)
        await _tick()
        await RenderingServer.frame_post_draw
        var image := root.get_texture().get_image()
        var centre := image.get_size() / 2
        var frame := sprite.current_frame()
        var bob := 1 if frame in [1, 4, 7] else 0
        for x: int in [-2, 2]:
            _check(image.get_pixelv(centre + Vector2i(x, -11 + bob)) == body.get_pixel(9, 10), "Eye visible at 80%% zoom, frame %d, x=%d" % [frame, x])
        _check(image.get_pixelv(centre + Vector2i(0, -10 + bob)) == body.get_pixel(11, 11), "Mouth visible at 80%% zoom, frame %d" % frame)


## A square wall turned by `degrees`; the player stands against its upper-left face and pushes right, then down.
## Both keys press into that face, so every pixel the body moves is along the wall.
func _check_diagonal_slide(world: Node2D, degrees: float) -> void:
    var wall := StaticBody2D.new()
    wall.collision_layer = 2
    wall.collision_mask = 0
    wall.position = Vector2(1000, 1000)
    wall.rotation_degrees = degrees
    var collision := CollisionShape2D.new()
    var shape := RectangleShape2D.new()
    shape.size = Vector2(300, 300)
    collision.shape = shape
    wall.add_child(collision)
    world.add_child(wall)
    var normal := -Vector2.RIGHT.rotated(deg_to_rad(degrees))
    var tangent := normal.orthogonal()
    var start := wall.position + normal * (150.0 + 12.0)
    for action in [&"move_right", &"move_down"]:
        player.position = start
        await _tick()
        Input.action_press(action)
        for step in 60:
            await _tick()
        var along := absf((player.position - start).dot(tangent))
        _check(along >= 60.0, "Slides along a %s° wall with %s: %.1f px" % [degrees, action, along])
        _release_actions()
        await _tick()
    wall.free()
    await _tick()


## GF-02 / GF-04: physics interpolation is on; a door puts the camera on the player at once (LevelHost calls
## snap_to_target right after place_player), and the nodes moved in _process are not interpolated.
func _check_interpolation(world: Node2D) -> void:
    _check(ProjectSettings.get_setting("physics/common/physics_interpolation") == true and physics_interpolation, "Physics interpolation is on")
    _check(player.is_physics_interpolated_and_enabled() and camera.is_physics_interpolated_and_enabled(), "The player and its camera are interpolated")
    var facade := LevelFacade.new()
    facade.player = player as Player
    facade.camera = camera
    facade.spawns = Node2D.new()
    var spawn := Marker2D.new()
    spawn.name = "far"
    spawn.position = Vector2(2400, 1800)
    facade.spawns.add_child(spawn)
    facade.add_child(facade.spawns)
    world.add_child(facade)
    _check(facade.place_player(&"far"), "place_player finds the spawn")
    camera.call(&"snap_to_target")
    _check(camera.global_position == spawn.global_position, "The camera is on the spawn right after place_player, before a physics tick")
    _check(camera.get_screen_center_position() == spawn.global_position, "and so is the view")
    var campus_camera := PrototypeCamera.new()
    _check(campus_camera.has_method(&"snap_to_target"), "The campus camera can snap too")
    campus_camera.free()
    await _tick()
    _check(camera.global_position == player.global_position.round(), "It keeps following after the tick")
    facade.free()
    for path in ["res://scenes/net/remote_player.tscn", "res://scenes/net/player_proxy.tscn"]:
        var node := (load(path) as PackedScene).instantiate()
        _check(node.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF, "%s is moved in _process, not interpolated" % node.name)
        node.free()


func _travel(actions: Array[StringName], ticks: int) -> float:
    player.position = Vector2(100, 100)
    var start := player.position
    for action in actions:
        Input.action_press(action)
    for step in ticks:
        await _tick()
    var distance := player.position.distance_to(start)
    _check(is_equal_approx(player.velocity.length(), player.move_speed), "Movement speed is normalized")
    _check(camera.global_position == player.global_position.round(), "Camera follows after movement")
    _release_actions()
    await _tick()
    return distance


func _tick() -> void:
    await physics_frame
    await process_frame


func _key(code: Key, pressed: bool) -> void:
    var event := InputEventKey.new()
    event.physical_keycode = code
    event.pressed = pressed
    Input.parse_input_event(event)


func _release_actions() -> void:
    for action in ACTIONS:
        Input.action_release(action)


func _check(condition: bool, description: String) -> void:
    checks += 1
    if not condition:
        failures += 1
        push_error(description)


## The paperdoll's state as the old animation name (idle_/walk_ + facing).
func _anim() -> StringName:
    return StringName(("walk_" if sprite.walking else "idle_") + String(sprite.facing))
