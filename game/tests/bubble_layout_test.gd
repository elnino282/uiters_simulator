extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/bubble_layout_test.gd
## Chat bubbles in a crowd (chat audit A1–A3): BubbleLayout lifts or folds bubbles so none covers another; an
## OverheadLabels keeps two bubbles at most, times each by its length, greys the older one's text, draws a tail and folds to
## "…"; BubbleArranger lays out twenty speakers on one spot and thins the name tags of a crowd (UI-10); SpawnSpread steps
## a new member off the spawn.

const OVERHEAD := "res://scenes/ui/overhead_labels.tscn"


func run_tests() -> void:
	_test_layout()
	await _test_two_bubbles()
	await _test_crowd()
	await _test_priority()
	_test_name_lifts()
	_test_name_lifts_shortcuts()
	await _test_six_close()
	await _test_name_crowd()
	await _test_spawn_spread()


func _test_layout() -> void:
	var apart: Array[Rect2] = [Rect2(0, 0, 40, 20), Rect2(100, 0, 40, 20)]
	check_eq(BubbleLayout.arrange(apart, 64.0), PackedFloat32Array([0.0, 0.0]), "Bubbles apart keep their place")
	var same: Array[Rect2] = [Rect2(0, 0, 40, 20), Rect2(10, 0, 40, 20)]
	var lifts := BubbleLayout.arrange(same, 64.0)
	check_eq(lifts[0], 0.0, "The first of two covering bubbles stays")
	check_eq(lifts[1], 20.0 + BubbleLayout.GAP, "the second rises above it with a gap")
	var front: Array[Rect2] = [Rect2(0, 0, 40, 20), Rect2(0, 10, 40, 20)]
	lifts = BubbleLayout.arrange(front, 64.0)
	check(lifts[1] == 0.0 and lifts[0] > 0.0, "The bubble lowest on screen (the speaker in front) keeps its place")
	var crowd: Array[Rect2] = []
	for i in 20:
		crowd.append(Rect2(i, 0, 60, 22))
	lifts = BubbleLayout.arrange(crowd, 64.0)
	var shown: Array[Rect2] = []
	var folded := 0
	for i in crowd.size():
		if lifts[i] == BubbleLayout.FOLD:
			folded += 1
		else:
			check(lifts[i] <= 64.0, "No bubble rises more than the limit")
			shown.append(Rect2(crowd[i].position - Vector2(0, lifts[i]), crowd[i].size))
	check(folded > 0 and shown.size() >= 3, "Twenty on one spot: a few stack, the rest fold (%d folded)" % folded)
	check(not _any_overlap(shown), "No two shown bubbles cover each other")
	var ranked: Array[int] = [2, 1]
	lifts = BubbleLayout.arrange(front, 64.0, ranked)
	check(lifts[0] == 0.0 and lifts[1] > 0.0, "A higher rank keeps its place before a lower bubble")
	var sign: Array[Rect2] = [Rect2(0, 5, 30, 19)]
	var lone: Array[Rect2] = [Rect2(0, 0, 40, 20)]
	lifts = BubbleLayout.arrange(lone, 64.0, [], sign)
	check_eq(lifts[0], 15.0 + BubbleLayout.GAP, "A bubble rises above the prompt it would cover")
	var empty: Array[Rect2] = [Rect2(), Rect2(0, 0, 40, 20)]
	check_eq(BubbleLayout.arrange(empty, 64.0), PackedFloat32Array([0.0, 0.0]), "A speaker without a bubble is left alone")


func _test_two_bubbles() -> void:
	var holder := Node2D.new()
	root.add_child(holder)
	var overhead := (load(OVERHEAD) as PackedScene).instantiate() as OverheadLabels
	holder.add_child(overhead)
	await ticks(1)
	overhead.set_display_name("Lan")
	check_eq(overhead.bubble_time("Haha"), OverheadLabels.BUBBLE_MIN, "A short line shows for the shortest time")
	check_eq(overhead.bubble_time("x".repeat(120)), OverheadLabels.BUBBLE_MAX, "a long one for the longest")
	var mid := "x".repeat(50)
	check(is_equal_approx(overhead.bubble_time(mid), OverheadLabels.BUBBLE_BASE + OverheadLabels.BUBBLE_PER_CHAR * 50),
			"and one in between by its length")
	overhead.say("Đấu không?")
	overhead.say("Haha")
	await ticks(1)
	var bubble := overhead.get_node("Bubble") as Label
	var older := overhead.get_node("Older") as Label
	check_eq(overhead.bubble_text(), "Haha", "The new line is the bubble over the head")
	check_eq(overhead.older_text(), "Đấu không?", "the previous one moves up")
	check(older.visible and older.position.y + older.size.y == bubble.position.y - OverheadLabels.GAP,
			"above the new one, 2 px apart")
	check(older.get_theme_color(&"font_color").is_equal_approx(Color("674c3b")) and older.modulate == Color.WHITE,
			"its text in the secondary colour, without alpha (UI_STYLE.md section 1)")
	overhead.say("Chờ chút")
	await ticks(1)
	check_eq(overhead.older_text(), "Haha", "A third line drops the oldest: two bubbles at most")
	var tag := overhead.get_node("Tag") as Label
	check_eq(bubble.position.y + bubble.size.y, tag.position.y - OverheadLabels.GAP, "The new bubble still sits 2 px above the tag")
	var before := overhead.bubble_rect()
	overhead.set_bubble_lift(30.0)
	await ticks(1)
	check_eq(bubble.position.y + bubble.size.y, tag.position.y - OverheadLabels.GAP - 30.0, "A lift raises the bubbles")
	check_eq(overhead.bubble_rect(), before, "but the arranger still sees where they stand unlifted")
	overhead.set_collapsed(true)
	await ticks(1)
	check(bubble.text == OverheadLabels.COLLAPSED_TEXT and not older.visible, "Folded, the bubbles become one small \"…\"")
	check_eq(overhead.bubble_text(), "Chờ chút", "while the line itself is kept")
	check_eq(overhead.bubble_rect(), before, "and its place in the layout does not change (no flicker)")
	overhead.set_collapsed(false)
	overhead.set_bubble_lift(0.0)
	await ticks(1)
	check(bubble.text == "Chờ chút" and older.visible, "Unfolded, both lines come back")
	overhead.bubble_seconds = 0.2
	overhead.say("Bye")
	await create_timer(0.3).timeout
	await ticks(1)
	check(overhead.bubble_text() == "" and overhead.older_text() == "" and not overhead.has_bubble(),
			"When the newest bubble's time is up both hide")
	holder.free()


## Twenty speakers on one spot, all talking: after one layout no two shown bubbles cover each other.
func _test_crowd() -> void:
	var holder := Node2D.new()
	root.add_child(holder)
	var labels: Array = []
	for i in 20:
		var overhead := (load(OVERHEAD) as PackedScene).instantiate() as OverheadLabels
		overhead.position = Vector2(200 + (i % 4) * 6, 200 + (i % 3) * 4)
		holder.add_child(overhead)
		labels.append(overhead)
	await ticks(1)
	for i in labels.size():
		(labels[i] as OverheadLabels).set_display_name("SV %d" % i)
		(labels[i] as OverheadLabels).say("Xin chào cả phòng %d" % i)
	await ticks(1)
	BubbleArranger.arrange(labels)
	await ticks(1)
	var shown: Array[Rect2] = []
	var folded := 0
	for item in labels:
		var label := item as OverheadLabels
		if label.is_collapsed():
			folded += 1
			continue
		var bubble := label.get_node("Bubble") as Label
		shown.append(Rect2(bubble.global_position, bubble.size))
	check(shown.size() >= 3 and folded > 0, "A crowd shows a few bubbles and folds the rest (%d shown)" % shown.size())
	check(not _any_overlap(shown), "No two shown bubbles cover each other in a crowd of twenty")
	for item in labels:
		(item as OverheadLabels).set_bubble_lift(0.0)
	(labels[0] as OverheadLabels).bubble_seconds = 0.01
	(labels[0] as OverheadLabels).say("x")
	await create_timer(0.05).timeout
	BubbleArranger.arrange(labels)
	check(not (labels[0] as OverheadLabels).is_collapsed() and (labels[0] as OverheadLabels).bubble_lift() == 0.0,
			"A speaker whose bubble is gone is reset")
	holder.free()


## Who is near the player, then who spoke last, keeps the place (item 12); the clapping hands sit under the bubble.
func _test_priority() -> void:
	var holder := Node2D.new()
	root.add_child(holder)
	var labels: Array = []
	for x: float in [0.0, 10.0, 20.0]:
		var overhead := (load(OVERHEAD) as PackedScene).instantiate() as OverheadLabels
		overhead.position = Vector2(300.0 + x, 200.0)
		holder.add_child(overhead)
		labels.append(overhead)
	await ticks(1)
	for label: OverheadLabels in labels:
		label.say("Xin chào cả phòng")
	BubbleArranger.arrange(labels, Vector2(300, 200))
	check((labels[2] as OverheadLabels).bubble_lift() == 0.0 and (labels[0] as OverheadLabels).bubble_lift() > 0.0, "Among people nearby the last to speak keeps the place")
	BubbleArranger.arrange(labels, Vector2(300.0 - BubbleArranger.NEAR + 5.0, 200))
	check((labels[0] as OverheadLabels).bubble_lift() == 0.0 and (labels[2] as OverheadLabels).bubble_lift() > 0.0, "Someone near goes before someone who spoke later further off")
	var clapper := labels[0] as OverheadLabels
	clapper.set_bubble_lift(0.0)
	var top := (clapper.get_node("Bubble") as Label).position.y
	clapper.clap()
	var hands := clapper.get_node("Clap") as Sprite2D
	check(clapper.is_clapping() and hands.visible and (clapper.get_node("Bubble") as Label).position.y == top - 18.0, "A clap shows the hands and moves the bubble up")
	clapper._process(OverheadLabels.CLAP_SECONDS + 0.1)
	check(not clapper.is_clapping() and not hands.visible and clapper.has_bubble(), "for a moment; the bubble stays")
	var alone := (load(OVERHEAD) as PackedScene).instantiate() as OverheadLabels
	holder.add_child(alone)
	alone.clap()
	check(hands != null and not alone.has_bubble() and alone.is_processing(), "Without a bubble the hands show alone")
	alone._process(OverheadLabels.CLAP_SECONDS + 0.1)
	check(not alone.is_processing(), "and go")
	holder.free()


## The pure layout of name tags: tags apart keep their place; in a pile the nearest does and the others rise, within the
## limit, the pinned ones finding room first.
func _test_name_lifts() -> void:
	var apart: Array[Rect2] = [Rect2(0, 0, 40, 18), Rect2(100, 0, 40, 18), Rect2(40, 0, 40, 18)]
	var none: Array[bool] = [false, false, false]
	var far: Array[float] = [0.0, 1.0, 2.0]
	check_eq(BubbleArranger.name_lifts(apart, far, none), PackedFloat32Array([0, 0, 0]), "Tags apart (or side by side) keep their place")
	var pair: Array[Rect2] = [Rect2(0, 0, 40, 18), Rect2(10, 3, 40, 18)]
	var two: Array[bool] = [false, false]
	var nearer: Array[float] = [20.0, 5.0]
	var lifts := BubbleArranger.name_lifts(pair, nearer, two)
	check(lifts[1] == 0.0 and lifts[0] > 0.0 and not pair[1].intersects(Rect2(pair[0].position - Vector2(0, lifts[0]), pair[0].size)),
			"Of two that cover each other the farther one moves up a line (%s)" % lifts)
	two = [true, false]
	check_eq(BubbleArranger.name_lifts(pair, nearer, two), lifts, "also when it belongs to a friend or a speaker")
	var pile: Array[Rect2] = []
	var distances: Array[float] = []
	var pinned: Array[bool] = []
	for i in 20:
		pile.append(Rect2(i % 5 * 3, i % 4 * 2, 40, 18))
		distances.append(float(i))
		pinned.append(false)
	lifts = BubbleArranger.name_lifts(pile, distances, pinned)
	check(lifts[0] == 0.0 and _shown(lifts) == BubbleArranger.MAX_CROWD_NAMES, "In a pile the nearest keeps its place and the limit shows (%d)" % _shown(lifts))
	check(not _any_overlap(_raised(pile, lifts)), "each on its own line")
	pinned[19] = true
	lifts = BubbleArranger.name_lifts(pile, distances, pinned)
	check(lifts[19] != BubbleLayout.FOLD and lifts[0] == 0.0, "A pinned name (a friend, a speaker) finds room even furthest off")
	check(not _any_overlap(_raised(pile, lifts)), "and covers nobody's")


## name_lifts() skips the layout when no tags touch and stops looking at the first tag one touches: the same answer as
## the whole layout, for random crowds from sparse to dense, with empty tags, ties and pinned ones.
func _test_name_lifts_shortcuts() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var different := 0
	var apart := 0
	for i in 3000:
		var rects: Array[Rect2] = []
		var distances: Array[float] = []
		var pinned: Array[bool] = []
		var spread := [40, 200, 1200, 4000][i % 4] as int
		for j in rng.randi_range(0, 14):
			var tag := Vector2.ZERO if rng.randi() % 8 == 0 else Vector2(rng.randi_range(20, 70), 18)
			rects.append(Rect2(Vector2(rng.randi_range(0, spread), rng.randi_range(0, spread / 2)), tag))
			distances.append(float(rng.randi_range(0, 20)))
			pinned.append(rng.randi() % 5 == 0)
		apart += 1 if BubbleArranger._all_apart(rects) else 0
		if BubbleArranger.name_lifts(rects, distances, pinned) != _whole_name_lifts(rects, distances, pinned):
			different += 1
	check(different == 0 and apart > 500 and apart < 2500, "The shortcuts change no name's place (%d differ, %d of 3000 crowds apart)" % [different, apart])


## BubbleArranger.name_lifts() without its shortcuts.
func _whole_name_lifts(rects: Array[Rect2], distances: Array[float], pinned: Array[bool]) -> PackedFloat32Array:
	var count := rects.size()
	var order: Array[int] = []
	for i in count:
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool:
		return distances[a] < distances[b] or (distances[a] == distances[b] and a < b))
	var nearest: Array[int] = []
	nearest.resize(count)
	var first: Array[int] = []
	first.resize(count)
	var shown := rects.duplicate()
	var room := BubbleArranger.MAX_CROWD_NAMES
	for place in count:
		var i := order[place]
		var alone := true
		for j in count:
			alone = alone and (j == i or not rects[i].intersects(rects[j]))
		nearest[i] = count - place + (2 * count if alone else 0)
		first[i] = nearest[i] + (count if pinned[i] and not alone else 0)
		if not alone and not pinned[i]:
			room -= 1
			if room < 0:
				shown[i] = Rect2()
	var chosen := BubbleLayout.arrange(shown, BubbleArranger.MAX_NAME_LIFT, first)
	for i in count:
		if chosen[i] == BubbleLayout.FOLD:
			shown[i] = Rect2()
	var lifts := BubbleLayout.arrange(shown, BubbleArranger.MAX_NAME_LIFT, nearest)
	if lifts.has(BubbleLayout.FOLD):
		lifts = chosen
	for i in count:
		if not shown[i].has_area():
			lifts[i] = BubbleLayout.FOLD
	return lifts


## Six people within a tile or two of each other (PX-14): every name shows and none covers another, wherever they stand,
## and someone who steps back and forth does not make the names swap lines.
func _test_six_close() -> void:
	var holder := Node2D.new()
	root.add_child(holder)
	var labels: Array = []
	for i in 6:
		var overhead := (load(OVERHEAD) as PackedScene).instantiate() as OverheadLabels
		holder.add_child(overhead)
		labels.append(overhead)
	await ticks(1)
	for i in labels.size():
		(labels[i] as OverheadLabels).set_display_name("Nguyễn Văn %d" % i)
		(labels[i] as OverheadLabels).set_year(1 + i % 5)
	var me := labels[0] as OverheadLabels
	var rng := RandomNumberGenerator.new()
	rng.seed = 14
	var worst := 6
	var overlaps := 0
	for round in 200:
		for item in labels:
			var label := item as OverheadLabels
			label.position = Vector2(300 + rng.randi_range(-24, 24), 200 + rng.randi_range(-24, 24))
		BubbleArranger.arrange_names(labels, me.global_position, [me])
		worst = mini(worst, labels.filter(func(label: OverheadLabels) -> bool: return label.name_shown()).size())
		if _any_overlap(_tags(labels)):
			overlaps += 1
	check_eq(worst, 6, "Six people close together all show their names")
	check_eq(overlaps, 0, "and none covers another, in 200 ways to stand")
	for i in labels.size():
		(labels[i] as OverheadLabels).position = Vector2(300, 200)
	BubbleArranger.arrange_names(labels, me.global_position, [me])
	check(me.name_lift() == 0.0 and not _any_overlap(_tags(labels)) and labels.all(func(label: OverheadLabels) -> bool: return label.name_shown()),
			"All six on one spot: six lines, the player's own the lowest")
	# Two people as far as each other, one of them stepping a pixel back and forth.
	var left := labels[1] as OverheadLabels
	var right := labels[2] as OverheadLabels
	left.position = Vector2(290, 200)
	right.position = Vector2(311, 200)
	var pair: Array = [left, right]
	var swaps := 0
	var was_left := left.name_lift() > 0.0
	for step in 20:
		right.position.x = 309.0 if step % 2 == 0 else 311.0
		BubbleArranger.arrange_names(pair, Vector2(300, 200))
		swaps += int((left.name_lift() > 0.0) != was_left)
		was_left = left.name_lift() > 0.0
	check(swaps <= 1, "A step back and forth does not swap two names (%d swaps)" % swaps)
	# A name raised into someone else's bubble hides while the bubble is there.
	left.position = Vector2(300, 200)
	right.position = Vector2(300, 201)
	left.set_name_lift(0.0)
	right.set_name_lift(0.0)
	for turn in 3:
		BubbleArranger.arrange_names(pair, Vector2(300, 205))
	check(left.name_lift() > 0.0 and left.name_shown(), "The farther of two names stands on the second line")
	right.say("Chào")
	BubbleArranger.arrange(pair, Vector2(300, 205))
	BubbleArranger.arrange_names(pair, Vector2(300, 205))
	check(not left.name_shown() or not _tags([left])[0].intersects(right.shown_bubble_rect()), "Said by the nearer one, a line is not covered by that name")
	holder.free()


func _shown(lifts: PackedFloat32Array) -> int:
	return lifts.size() - lifts.count(BubbleLayout.FOLD)


## `rects` where their `lifts` put them, without the ones that hide.
func _raised(rects: Array[Rect2], lifts: PackedFloat32Array) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for i in rects.size():
		if lifts[i] != BubbleLayout.FOLD:
			out.append(Rect2(rects[i].position - Vector2(0, lifts[i]), rects[i].size))
	return out


## The name tags (with badge and title) `labels` show, in global coordinates.
func _tags(labels: Array) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for item in labels:
		var label := item as OverheadLabels
		if label.name_shown():
			out.append(Rect2(label.global_position + label.tag_rect().position, label.tag_rect().size))
	return out


## Twenty players in 170×70 px, one a friend and one speaking: the names shown stay under the limit and none covers
## another (the 18-bot criterion of UI-10, measured on the tags); the pointer shows a hidden one.
func _test_name_crowd() -> void:
	var holder := Node2D.new()
	root.add_child(holder)
	var labels: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	for i in 20:
		var overhead := (load(OVERHEAD) as PackedScene).instantiate() as OverheadLabels
		overhead.position = Vector2(200 + rng.randi_range(0, 170), 200 + rng.randi_range(0, 70))
		holder.add_child(overhead)
		labels.append(overhead)
	await ticks(1)
	for i in labels.size():
		(labels[i] as OverheadLabels).set_display_name("Nguyễn Văn %d" % i)
	var me := labels[0] as OverheadLabels
	var friend := labels[7] as OverheadLabels
	var speaker := labels[13] as OverheadLabels
	speaker.say("Chào mọi người")
	await ticks(1)
	BubbleArranger.arrange_names(labels, me.global_position, [me, friend])
	await ticks(1)
	var shown: Array[Rect2] = []
	for item in labels:
		var label := item as OverheadLabels
		check_eq((label.get_node("Tag") as Label).visible, label.name_shown(), "A hidden name hides its tag")
		if label.name_shown():
			shown.append(Rect2((label.get_node("Tag") as Label).global_position, (label.get_node("Tag") as Label).size))
	check(shown.size() < labels.size(), "A crowd hides some names (%d of %d shown)" % [shown.size(), labels.size()])
	check(shown.size() <= BubbleArranger.MAX_CROWD_NAMES + 3, "no more than the limit plus the player, a friend and a speaker")
	check(not _any_overlap(shown), "No two names shown cover each other")
	check(me.name_shown() and friend.name_shown() and speaker.name_shown(), "The player's, a friend's and a speaker's names show")
	# A hidden one with no other character in front of it where the pointer goes.
	var hidden: OverheadLabels = null
	for item in labels:
		var label := item as OverheadLabels
		var point := label.global_position + Vector2(0, 16)
		if not label.name_shown() and not labels.any(func(other: OverheadLabels) -> bool:
				return other.global_position.y > label.global_position.y and Rect2(other.global_position
						+ BubbleArranger.REVEAL_BOX.position, BubbleArranger.REVEAL_BOX.size).has_point(point)):
			hidden = label
			break
	BubbleArranger.arrange_names(labels, me.global_position, [me, friend], hidden.global_position + Vector2(0, 16))
	check(hidden.name_shown(), "The pointer on a character shows its hidden name")
	# In the shell the pointer comes from `pointer_at` (PlayerPicker: the mouse, or on touch the last tap), not from the
	# mouse itself, which on a phone is wherever the last touch landed (often the stick).
	var arranger := BubbleArranger.new()
	var tapped: Array[Vector2] = [Vector2.INF]
	arranger.source = func() -> Array: return labels
	arranger.listener = func() -> Vector2: return me.global_position
	arranger.kept = func() -> Array: return [me, friend]
	arranger.pointer_at = func() -> Vector2: return tapped[0]
	holder.add_child(arranger)
	Input.warp_mouse(hidden.get_global_transform_with_canvas().origin + Vector2(0, 16))
	await ticks(2)
	check(not hidden.name_shown(), "Touch, before any tap: the mouse position shows no hidden name")
	tapped[0] = hidden.global_position + Vector2(0, 16)
	await ticks(2)
	check(hidden.name_shown(), "A tap on a character shows its hidden name")
	arranger.free()
	var bubble_y := (speaker.get_node("Bubble") as Label).position.y
	speaker.set_name_hidden(true)
	check(not speaker.name_shown() and (speaker.get_node("Bubble") as Label).position.y == bubble_y,
			"A hidden name leaves the bubble where it was")
	speaker.set_name_hidden(false)
	for i in labels.size():
		(labels[i] as OverheadLabels).position = Vector2(40 + i * 90, 400)
	BubbleArranger.arrange_names(labels, me.global_position, [])
	check(labels.all(func(label: OverheadLabels) -> bool: return label.name_shown()), "Spread out, every name shows again")
	holder.free()


func _test_spawn_spread() -> void:
	var seen: Array[Vector2] = []
	for slot in SpawnSpread.OFFSETS.size():
		var offset := SpawnSpread.offset(slot)
		check(offset == offset.round(), "Slot %d is on whole pixels" % slot)
		check(slot == 0 or offset.length() >= 24.0, "Slot %d stands clear of the spawn (%s)" % [slot, offset])
		check(not seen.has(offset), "Slot %d is its own place" % slot)
		seen.append(offset)
	check_eq(SpawnSpread.offset(SpawnSpread.OFFSETS.size() + 1), SpawnSpread.offset(1), "Slots wrap around")
	var world := Node2D.new()
	root.add_child(world)
	var body := CharacterBody2D.new()
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	(shape.shape as RectangleShape2D).size = Vector2(13, 14)
	body.add_child(shape)
	world.add_child(body)
	# A wall on the right blocks slot 1: the body takes the next free one.
	var wall := StaticBody2D.new()
	var wall_shape := CollisionShape2D.new()
	wall_shape.shape = RectangleShape2D.new()
	(wall_shape.shape as RectangleShape2D).size = Vector2(8, 80)
	wall.add_child(wall_shape)
	wall.position = Vector2(22, 0)
	world.add_child(wall)
	await physics_frame
	await physics_frame
	check(SpawnSpread.step_aside(body, Vector2.ZERO, 0) and body.global_position == Vector2.ZERO, "The first member stays on the spawn")
	check(SpawnSpread.step_aside(body, Vector2.ZERO, 1), "The second steps aside")
	check_eq(body.global_position, SpawnSpread.offset(2), "to the next slot when a wall blocks its own")
	check(not SpawnSpread.step_aside(body, Vector2.ZERO, 3), "A member already off the spawn is not moved again")
	# Someone who joined earlier still stands on slot 2: a member joining third (slot 2) takes the next free one.
	body.global_position = Vector2.ZERO
	var taken: Array[Vector2] = [SpawnSpread.offset(2)]
	check(SpawnSpread.step_aside(body, Vector2.ZERO, 2, taken), "A member steps aside")
	check_eq(body.global_position, SpawnSpread.offset(3), "past the slot another member stands on")
	body.global_position = Vector2.ZERO
	taken = [Vector2(3, -2)]
	check(SpawnSpread.step_aside(body, Vector2.ZERO, 0, taken) and body.global_position != Vector2.ZERO,
			"Even the first slot is left when someone stands on the spawn")
	world.free()


static func _any_overlap(rects: Array[Rect2]) -> bool:
	for i in rects.size():
		for j in range(i + 1, rects.size()):
			if rects[i].intersects(rects[j]):
				return true
	return false
