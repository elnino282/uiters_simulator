extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/guidance_test.gd
## Guidance (PD-037) in isolation: ObjectivePointer ("!" on screen, 8-direction edge arrow off screen), InteractHints
## (icons near the player, none on the guided target), the bitmaps, and the quest HUD's 4 s peek.

const SCREEN := Vector2(640, 360)
const SAFE := Rect2(8, 8, 624, 344)

var ui: Control


func run_tests() -> void:
	ui = Control.new()
	ui.size = SCREEN
	root.add_child(ui)
	await _test_pointer()
	await _test_arrow_avoids_panels()
	await _test_hints()
	_test_bitmaps()
	_test_hud_peek_default()
	ui.free()


func _pointer_at(target_position: Vector2) -> ObjectivePointer:
	var pointer := (load("res://scenes/ui/objective_pointer.tscn") as PackedScene).instantiate() as ObjectivePointer
	ui.add_child(pointer)
	var target := Node2D.new()
	target.position = target_position
	root.add_child(target)
	pointer.target = target
	pointer.target_height = 20.0
	pointer.refresh()
	return pointer


func _free_pointer(pointer: ObjectivePointer) -> void:
	pointer.target.free()
	pointer.free()


func _test_pointer() -> void:
	await ticks(1)
	var on := _pointer_at(Vector2(300, 200))
	check_eq(on.size, SCREEN, "The pointer covers the screen")
	check_eq(on.shown, ObjectivePointer.Shown.MARK, "A target on screen gets the !")
	check_eq(on.mark_position, Vector2(300, 177), "The ! sits above the target's top")
	var focused := Interactable.new()
	focused.position = Vector2(300, 200)
	root.add_child(focused)
	on.focus = focused
	on.refresh()
	check_eq(on.shown, ObjectivePointer.Shown.NONE, "The [E] prompt takes over from the ! on a focused target")
	focused.free()
	on.focus = null
	_free_pointer(on)
	var cases := {
		Vector2(2000, 180): Vector2i(1, 0), Vector2(-900, 180): Vector2i(-1, 0), Vector2(320, -900): Vector2i(0, -1),
		Vector2(320, 1500): Vector2i(0, 1), Vector2(-500, -500): Vector2i(-1, -1), Vector2(1500, 1500): Vector2i(1, 1),
	}
	for target_position in cases:
		var off := _pointer_at(target_position)
		check_eq(off.shown, ObjectivePointer.Shown.ARROW, "Off screen gets the edge arrow: %s" % target_position)
		check_eq(off.arrow_direction, cases[target_position], "Arrow direction for %s" % target_position)
		check(SAFE.grow(-6).has_point(off.mark_position), "Arrow stays inside the safe margin: %s" % off.mark_position)
		check_eq(off.mark_position, off.mark_position.round(), "Arrow on whole pixels")
		_free_pointer(off)
	var idle := _pointer_at(Vector2(300, 200))
	idle.active = false
	idle.refresh()
	check_eq(idle.shown, ObjectivePointer.Shown.NONE, "Inactive guidance shows nothing")
	idle.active = true
	idle.target.free()
	idle.refresh()
	check_eq(idle.shown, ObjectivePointer.Shown.NONE, "No target shows nothing")
	idle.free()


## Owner playtest 2026-11-12: after the gate the arrow sat under the quest card. It now slides along its edge out of
## any visible panel in `avoid`, keeping its direction, and comes back when the panel hides.
func _test_arrow_avoids_panels() -> void:
	var card := Panel.new()
	card.position = Vector2(8, 8)
	card.size = Vector2(320, 72)
	ui.add_child(card)
	var toast := Panel.new()
	toast.position = Vector2(400, 8)
	toast.size = Vector2(232, 40)
	ui.add_child(toast)
	await ticks(1)
	var arrow_box := func(p: Vector2) -> Rect2:
		return Rect2(p - Vector2.ONE * ObjectivePointer.ARROW_EXTENT, Vector2.ONE * ObjectivePointer.ARROW_EXTENT * 2.0)
	for target_position: Vector2 in [Vector2(-300, -900), Vector2(-900, -300), Vector2(-900, -900), Vector2(900, -900)]:
		var pointer := _pointer_at(target_position)
		var ideal := pointer.mark_position
		var direction := pointer.arrow_direction
		pointer.avoid = [card, toast] as Array[Control]
		pointer.refresh()
		var box: Rect2 = arrow_box.call(pointer.mark_position)
		var where := "%s -> %s" % [target_position, pointer.mark_position]
		check(not box.intersects(card.get_global_rect()) and not box.intersects(toast.get_global_rect()), "The arrow is clear of the panels: " + where)
		check_eq(pointer.arrow_direction, direction, "Same direction: " + where)
		check(SAFE.encloses(box), "Still inside the safe margin: " + where)
		check_eq(pointer.mark_position, pointer.mark_position.round(), "Whole pixels: " + where)
		check(pointer.mark_position.x == ideal.x or pointer.mark_position.y == ideal.y, "It slid along its edge: " + where)
		card.hide()
		toast.hide()
		pointer.refresh()
		check_eq(pointer.mark_position, ideal, "Hidden panels: back to the ideal spot: " + where)
		card.show()
		toast.show()
		_free_pointer(pointer)
	card.free()
	toast.free()


func _interactable(at: Vector2, kind: Interactable.Hint) -> Interactable:
	var target := (load("res://scenes/interaction/interactable.tscn") as PackedScene).instantiate() as Interactable
	target.position = at
	target.hint = kind
	root.add_child(target)
	return target


func _test_hints() -> void:
	var sensor := InteractionHintSensor.new()
	var shape := CollisionShape2D.new()
	shape.shape = CircleShape2D.new()
	(shape.shape as CircleShape2D).radius = 96.0
	sensor.add_child(shape)
	sensor.position = Vector2(200, 200)
	root.add_child(sensor)
	var near_talk := _interactable(Vector2(260, 200), Interactable.Hint.TALK)
	var near_look := _interactable(Vector2(200, 260), Interactable.Hint.LOOK)
	var far := _interactable(Vector2(500, 200), Interactable.Hint.LOOK)
	var hints := (load("res://scenes/ui/interact_hints.tscn") as PackedScene).instantiate() as InteractHints
	ui.add_child(hints)
	hints.bind(sensor, null)
	await ticks(3)
	var shown := hints.shown_targets()
	check(shown.has(near_talk) and shown.has(near_look), "Icons for the interactables within 96 px")
	check(not shown.has(far), "No icon beyond the hint range")
	hints.exclude_point = near_talk.global_position
	check(not hints.shown_targets().has(near_talk), "No icon on the guided target (it has the !)")
	hints.active = false
	check(hints.shown_targets().is_empty(), "No icons outside EXPLORE")
	hints.active = true
	near_look.global_position = Vector2(200, 400)
	await ticks(3)
	check(not hints.shown_targets().has(near_look), "Leaving the range removes the icon")
	for node in [hints, sensor, near_talk, near_look, far]:
		node.free()


func _test_bitmaps() -> void:
	for rows in [UiMarks.EXCLAIM, UiMarks.BUBBLE, UiMarks.EYE]:
		var width := (rows as PackedStringArray)[0].length()
		var even := true
		for row in rows:
			even = even and row.length() == width
		check(even, "Bitmap rows have one width (%d)" % width)
	check_eq(Interactable.new().hint, Interactable.Hint.LOOK, "Things default to the LOOK icon")
	check_eq(UiMarks.bitmap_size(UiMarks.EXCLAIM), Vector2(10, 22), "Marks use 2 px cells")


func _test_hud_peek_default() -> void:
	var hud := (load("res://scenes/ui/quest_hud.tscn") as PackedScene).instantiate() as QuestHud
	check_eq(hud.peek_seconds, 4.0, "The quest card folds after 4 s (owner, 2026-11-11)")
	hud.free()
