extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/guidance_test.gd
## Guidance (PD-037) in isolation: ObjectivePointer ("!" on screen, 8-direction edge arrow off screen, a route of
## waypoints, MAP-01), InteractHints (icons near the player, none on the guided target), the bitmaps, the quest HUD's
## 4 s peek, the tour of the play spots and An's court offer held back at the piano (ONB-04).

const SCREEN := Vector2(640, 360)
const SAFE := Rect2(8, 8, 624, 344)

var ui: Control


func run_tests() -> void:
	ui = Control.new()
	ui.size = SCREEN
	root.add_child(ui)
	await _test_pointer()
	await _test_arrow_avoids_panels()
	_test_route()
	await _test_hints()
	_test_bitmaps()
	_test_hud_peek_default()
	_test_play_spots()
	_test_court_first()
	_test_offer_waits_at_piano()
	ui.free()
	await _test_returning_player()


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


## MAP-01: the straight line from gate A to the Tòa A door ran into a hedge. With a route the arrow points at the
## nearest waypoint the follower has not passed (even on screen: there is nothing to press E on there); reaching one
## passes it and every one before it; once all are behind, the target gets its "!" again.
func _test_route() -> void:
	var pointer := _pointer_at(Vector2(320, -900))
	var follower := Node2D.new()
	follower.position = Vector2(300, 180)
	root.add_child(follower)
	var a := Node2D.new()
	a.position = Vector2(100, 180)
	var b := Node2D.new()
	b.position = Vector2(320, -300)
	var c := Node2D.new()
	c.position = Vector2(320, -700)
	for point in [a, b, c]:
		root.add_child(point)
	pointer.set_route([a, b, c] as Array[Node2D])
	pointer.refresh()
	check(pointer.aim() == pointer.target, "No follower: the route is ignored")
	pointer.follower = follower
	pointer.refresh()
	check(pointer.aim() == a, "The arrow points at the nearest waypoint not passed")
	check_eq(pointer.shown, ObjectivePointer.Shown.ARROW, "A waypoint on screen gets the arrow, not the !")
	check_eq(pointer.arrow_direction, Vector2i(-1, 0), "The arrow points towards the waypoint")
	follower.position = Vector2(130, 180)
	pointer.refresh()
	check(pointer.passed == 1 and pointer.aim() == b, "Within reach the waypoint is passed and the next one is aimed at")
	check_eq(pointer.arrow_direction, Vector2i(0, -1), "The arrow turns to the next waypoint")
	follower.position = Vector2(300, -400)
	pointer.refresh()
	check(pointer.passed == 2 and pointer.aim() == c, "Passing b off-centre keeps the arrow pointing forward")
	follower.position = Vector2(320, -600)
	pointer.refresh()
	check(pointer.passed == 2 and pointer.aim() == c, "The arrow keeps pointing at c")
	pointer.set_route([a, b, c] as Array[Node2D])
	check_eq(pointer.passed, 2, "Setting the same route again keeps what was passed")
	follower.position = Vector2(320, -680)
	pointer.refresh()
	check(pointer.passed == 3 and pointer.aim() == pointer.target, "Reaching c passes b too: the arrow points at the target")
	pointer.set_route([c] as Array[Node2D])
	check_eq(pointer.passed, 0, "Another route starts again")
	pointer.set_route([] as Array[Node2D])
	pointer.target.position = Vector2(300, 200)
	follower.position = Vector2(320, 180)
	pointer.refresh()
	check_eq(pointer.shown, ObjectivePointer.Shown.MARK, "No route: the target on screen gets its ! as before")
	for node in [follower, a, b, c]:
		node.free()
	_free_pointer(pointer)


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


## PlaySpots (audit 2026-11-24): after a quest completes in the session, the nearest play spot not stood at yet.
func _test_play_spots() -> void:
	var court := MinigameEntry.new()
	court.court_id = &"loc_court"
	court.position = Vector2(100, 0)
	var door := LevelExit.new()
	door.target_level = &"level_inside"
	door.position = Vector2(-400, 0)
	root.add_child(court)
	root.add_child(door)
	var list: Array[Interactable] = [door, court]
	var spots := PlaySpots.new()
	check_eq(PlaySpots.id_of(court), &"loc_court", "A minigame entry is known by its place")
	check_eq(PlaySpots.id_of(door), &"level_inside", "A door by the level it leads to")
	check(spots.next(list, Vector2.ZERO) == null, "No tour before a quest completes in the session")
	spots.touring = true
	check(spots.next(list, Vector2.ZERO) == court, "Touring: the nearest spot comes first")
	check(spots.next(list, Vector2(-300, 0)) == door, "nearest to where the player stands")
	spots.mark_seen(court)
	check(spots.is_seen(court) and spots.next(list, Vector2.ZERO) == door, "A spot the player stood at is skipped")
	var same_place := MinigameEntry.new()
	same_place.court_id = &"loc_court"
	check(spots.is_seen(same_place), "A reloaded level's node for the same place is still seen")
	same_place.free()
	spots.mark_seen(door)
	check(spots.next(list, Vector2.ZERO) == null, "With every spot seen the tour ends")
	court.free()
	door.free()


## After the first quest the tour leads to the shootout court first (owner review 2026-12-06, item 2): from another
## level through the door towards the campus, on the campus to the court even past a nearer spot, then the nearest
## spots once the player stood at it. The free tour ("Tiếp tục khám phá") goes straight to the nearest spots.
func _test_court_first() -> void:
	var tracker := QuestTracker.new(GameState.new())
	var spots := PlaySpots.new()
	var inside := _facade(&"level_toa_a")
	var piano := MinigameEntry.new()
	piano.court_id = &"loc_toa_a_piano"
	var out_door := LevelExit.new()
	out_door.target_level = PlaySpots.COURT_LEVEL
	out_door.position = Vector2(500, 0)
	inside.add_child(piano)
	inside.add_child(out_door)
	inside.play_spots = [piano] as Array[Interactable]
	inside.exits = [out_door] as Array[LevelExit]
	var wiring := GuidanceWiring.new(tracker, null, null, null, null, null, null, null, inside, spots)
	var tours := record(wiring.tour_started)
	check(wiring.target_node() == null, "No arrow before the quest completes")
	tracker.quest_completed.emit(QuestDefinition.new())
	check(spots.touring and spots.court_first and spots.court_pending(), "Completing the quest starts the tour with the court first")
	check_eq(tours.size(), 1, "and announces the tour once")
	check(wiring.target_node() == out_door, "Inside, the arrow points at the door towards the court, not the nearer piano")
	wiring.release()

	var campus := _facade(PlaySpots.COURT_LEVEL)
	var near := MinigameEntry.new()
	near.court_id = &"loc_football_pitch"
	near.position = Vector2(10, 0)
	var court := MinigameEntry.new()
	court.court_id = PlaySpots.COURT
	court.position = Vector2(900, 0)
	campus.add_child(near)
	campus.add_child(court)
	campus.play_spots = [near, court] as Array[Interactable]
	wiring = GuidanceWiring.new(tracker, null, null, null, null, null, null, null, campus, spots)
	check(wiring.target_node() == court, "On the campus the arrow points at the shootout court, past a nearer spot")
	spots.mark_seen(court)
	check(not spots.court_pending() and wiring.target_node() == near, "Once the player stood at the court the tour goes on to the nearest spot")
	wiring.release()

	var free_spots := PlaySpots.new()
	wiring = GuidanceWiring.new(tracker, null, null, null, null, null, null, null, campus, free_spots)
	tracker.quest_completed.emit(QuestDefinition.new())
	check(wiring.target_node() == court, "Before the answer the court comes first")
	wiring.set_court_first(false)
	check(not free_spots.court_first and wiring.target_node() == near, "The free tour points at the nearest spot")
	wiring.release()
	inside.free()
	campus.free()


## ONB-04: the quest completes at the piano; An's offer waits until the player leaves the piano's area or closes the
## piano, and comes once. Away from the piano it comes at once; one that waited comes on the next level.
func _test_offer_waits_at_piano() -> void:
	var tracker := QuestTracker.new(GameState.new())
	var spots := PlaySpots.new()
	var locations := PianoLocations.new()
	locations.at_piano = true
	root.add_child(locations)
	var wiring := GuidanceWiring.new(tracker, locations, null, null, null, null, null, null, null, spots)
	var offers := record(wiring.offer_due)
	var tours := record(wiring.tour_started)
	tracker.quest_completed.emit(QuestDefinition.new())
	check(tours.size() == 1 and offers.is_empty(), "Completed in the piano's area: the tour starts, the offer waits")
	locations.location_exited.emit(&"loc_toa_a_lobby")
	check(offers.is_empty(), "Leaving another place does not bring it")
	locations.at_piano = false
	locations.location_exited.emit(GuidanceWiring.OFFER_HOLD)
	check_eq(offers.size(), 1, "Leaving the piano's area brings it")
	locations.location_exited.emit(GuidanceWiring.OFFER_HOLD)
	wiring.piano_closed()
	check_eq(offers.size(), 1, "once")
	wiring.release()

	var played := PlaySpots.new()
	locations.at_piano = true
	wiring = GuidanceWiring.new(tracker, locations, null, null, null, null, null, null, null, played)
	offers = record(wiring.offer_due)
	tracker.quest_completed.emit(QuestDefinition.new())
	check(offers.is_empty(), "Still at the piano, the offer waits")
	wiring.piano_closed()
	check_eq(offers.size(), 1, "Closing the piano brings it there")
	wiring.release()

	var away := PlaySpots.new()
	locations.at_piano = false
	wiring = GuidanceWiring.new(tracker, locations, null, null, null, null, null, null, null, away)
	offers = record(wiring.offer_due)
	tracker.quest_completed.emit(QuestDefinition.new())
	check_eq(offers.size(), 1, "Completed away from the piano, it comes at once")
	wiring.release()

	var moved := PlaySpots.new()
	locations.at_piano = true
	wiring = GuidanceWiring.new(tracker, locations, null, null, null, null, null, null, null, moved)
	tracker.quest_completed.emit(QuestDefinition.new())
	wiring.release()
	locations.location_exited.emit(GuidanceWiring.OFFER_HOLD)
	check(moved.offer_waiting, "A released wiring no longer listens: the offer still waits")
	var campus := CampusLocations.new()
	root.add_child(campus)
	wiring = GuidanceWiring.new(tracker, campus, null, null, null, null, null, null, null, moved)
	offers = record(wiring.offer_due)
	wiring.offer_when_free()
	check(offers.size() == 1 and not moved.offer_waiting, "The next level's wiring brings the offer that waited")
	wiring.release()
	campus.free()
	locations.free()


## CampusLocations whose piano area the test says the player stands in.
class PianoLocations extends CampusLocations:
	var at_piano := false

	func is_occupied(location_id: StringName) -> bool:
		return at_piano and location_id == GuidanceWiring.OFFER_HOLD


func _facade(level_id: StringName) -> LevelFacade:
	var facade := LevelFacade.new()
	facade.level_id = level_id
	root.add_child(facade)
	return facade


## A returning player, whose quest is already done, gets the map's markers but no arrow.
func _test_returning_player() -> void:
	var game := (load("res://scenes/main/game.tscn") as PackedScene).instantiate() as GameShell
	root.add_child(game)
	await ticks(3)
	var gameplay := game.gameplay
	var facade := game.level_host.facade()
	check_eq(facade.play_spots.size(), 5, "The campus lists its play spots: two doors, the courts, the pitch, the badminton courts")
	check_eq(facade.campus_map.play_spot_count(), 5, "and the map marks them from the start")
	var done := GameState.new()
	done.quest_status[&"quest_orientation_day"] = GameState.QuestStatus.COMPLETED
	gameplay.load_progress(done.to_progress_json())
	await ticks(2)
	check_eq(gameplay.state.status_of(&"quest_orientation_day"), GameState.QuestStatus.COMPLETED, "The loaded progress has the quest done")
	check(not gameplay.play_spots.touring and gameplay.objective_pointer.target == null, "No arrow for a player who finished the quest before")
	game.queue_free()
	await ticks(1)
