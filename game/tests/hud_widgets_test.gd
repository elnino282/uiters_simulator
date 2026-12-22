extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/hud_widgets_test.gd
## InteractionPrompt (placement over the target, camera follow, edge clamping, slide and bob without
## alpha, detector focus) and QuestHud (rows, wrapping, flash on step change only, completion, a click on the
## desktop), KeyHints ([M] and [Esc] clickable, the words back on hover) and ClockPanel (hover or click shows the
## status again), the preview page, and the widgets on the real main scene (the [E] over the gate check).

const PROMPT_SCENE := "res://scenes/ui/interaction_prompt.tscn"
const HUD_SCENE := "res://scenes/ui/quest_hud.tscn"
const INTERACTABLE_SCENE := "res://scenes/interaction/interactable.tscn"
const PREVIEW_SCENE := "res://scenes/tests/gallery/hud_preview.tscn"
const SAFE_AREA := Rect2(8, 8, 624, 344)
const LONG_LABEL := "Trình giấy báo nhập học ở Cổng A"
## Frames that outlast the 0.08 s slide at 60 fps; the bob starts 0.5 s later.
const SLIDE_TICKS := 8
## Frames that outlast the 0.25 s flash at 60 fps.
const FLASH_TICKS := 20

var layer: CanvasLayer
var ui: Control
var world: Node2D


func run_tests() -> void:
	layer = CanvasLayer.new()
	root.add_child(layer)
	ui = Control.new()
	ui.size = Vector2(640, 360)
	layer.add_child(ui)
	world = Node2D.new()
	root.add_child(world)
	_test_prompt_style()
	await _test_prompt_position()
	await _test_prompt_under_feet()
	await _test_prompt_follows_camera()
	await _test_prompt_clamps()
	await _test_prompt_avoids_panels()
	await _test_prompt_over_own_tag()
	await _test_prompt_slide()
	await _test_prompt_bob()
	await _test_prompt_target_changes()
	await _test_prompt_click()
	await _test_prompt_detector_focus()
	await _test_hud_rows()
	await _test_hud_flash()
	await _test_hud_wrapping()
	await _test_hud_completion()
	await _test_hud_finished_progress()
	await _test_hud_views()
	await _test_hud_chip_and_hold()
	await _test_hud_text_samples()
	await _test_hud_click()
	await _test_key_hints()
	await _test_clock_peek()
	await _test_preview()
	layer.free()
	world.free()
	await _test_main_scene()


func _make_prompt() -> InteractionPrompt:
	var prompt := (load(PROMPT_SCENE) as PackedScene).instantiate() as InteractionPrompt
	ui.add_child(prompt)
	return prompt


func _make_target(at: Vector2, label: String) -> Interactable:
	var target := Interactable.new()
	target.position = at
	target.prompt = label
	world.add_child(target)
	return target


func _make_hud() -> QuestHud:
	var hud := (load(HUD_SCENE) as PackedScene).instantiate() as QuestHud
	ui.add_child(hud)
	return hud


func _make_quest(title: String, descriptions: Array[String]) -> QuestDefinition:
	var quest := QuestDefinition.new()
	quest.quest_id = &"quest_test"
	quest.title = title
	quest.giver_id = &"npc_giver"
	for i in descriptions.size():
		var objective := QuestObjective.new()
		objective.kind = QuestObjective.Kind.VISIT
		objective.target_id = StringName("loc_step_%d" % i)
		objective.description = descriptions[i]
		quest.objectives.append(objective)
	return quest


func _make_tracker(quest: QuestDefinition) -> QuestTracker:
	var quests: Array[QuestDefinition] = [quest]
	return QuestTracker.new(GameState.new(), quests)


func _is_whole(point: Vector2) -> bool:
	return point == point.round()


func _test_prompt_style() -> void:
	var prompt := _make_prompt()
	var key := prompt.get_node("%Key") as ColorRect
	var tag := prompt.get_node("%Tag") as Label
	var glyph := key.get_node("Glyph") as Label
	check_eq(key.color.to_html(false), "222034", "Key outline color")
	check_eq((key.get_node("Face") as ColorRect).color.to_html(false), "c46c56", "Key face color")
	check_eq((key.get_node("Shadow") as ColorRect).color.to_html(false), "914b4b", "Key shadow color")
	check_eq(glyph.text, "E", "Key shows E")
	check_eq(glyph.get_theme_color(&"font_color").to_html(false), "222034", "Key glyph color")
	check_eq(glyph.get_theme_font_size(&"font_size"), 10, "Key glyph stays on the theme's body size")
	check_eq(tag.theme_type_variation, &"UiTagLabel", "Action label sits on the paper tag")
	check_eq(tag.position.x - key.get_rect().end.x, 2.0, "Action label stands 2 px from the key")
	check_eq(key.get_rect().end.y, tag.get_rect().end.y, "Key and tag share a bottom edge")
	prompt.free()


## The prompt never sits on a HUD panel (audit 2026-11-24): it moves just past one it would cover.
func _test_prompt_avoids_panels() -> void:
	var prompt := _make_prompt()
	var top := Panel.new()
	top.position = Vector2(10, 10)
	top.size = Vector2(196, 53)
	ui.add_child(top)
	var bottom := Panel.new()
	bottom.position = Vector2(10, 252)
	bottom.size = Vector2(220, 100)
	ui.add_child(bottom)
	var panels: Array[Control] = [top, bottom]
	prompt.avoid = panels
	var target := _make_target(Vector2(100, 70), "Ra ngoài")
	prompt.show_target(target, false)
	await ticks(2)
	check(not prompt.get_global_rect().intersects(top.get_global_rect()), "The prompt is clear of a panel over its target (%s)" % prompt.get_global_rect())
	check_eq(prompt.get_global_rect().position.y, 67.0, "4 px under a panel in the top half")
	check(_is_whole(prompt.position), "on whole pixels")
	top.hide()
	await ticks(2)
	check_eq(prompt.get_global_rect().end.y, 70.0 - prompt.target_height - 4.0, "A hidden panel is not avoided: back above the target")
	target.position = Vector2(100, 300)
	await ticks(2)
	check(not prompt.get_global_rect().intersects(bottom.get_global_rect()), "It is clear of a panel in the bottom half too")
	check_eq(prompt.get_global_rect().end.y, 248.0, "4 px above it")
	prompt.free()
	target.free()
	top.free()
	bottom.free()


## UI-08: the prompt over a target beside the player stands above the player's own name tag, never on it.
func _test_prompt_over_own_tag() -> void:
	var prompt := _make_prompt()
	var labels := (load("res://scenes/ui/overhead_labels.tscn") as PackedScene).instantiate() as OverheadLabels
	world.add_child(labels)
	labels.set_display_name("Bạn")
	prompt.own_labels = labels
	var target := _make_target(Vector2(320, 200), "Nói chuyện với An")
	# The player's head top beside An's: the tag would sit where the prompt stands.
	labels.position = Vector2(330, 196)
	prompt.show_target(target, false)
	await ticks(2)
	var tag := labels.get_global_transform_with_canvas() * labels.tag_rect()
	var rect := prompt.get_global_rect()
	check(tag.has_area() and rect.end.y <= tag.position.y, "The prompt's bottom edge is above the tag's top edge (%s, %s)" % [rect, tag])
	check(_is_whole(prompt.position), "on whole pixels")
	labels.position = Vector2(330, 260)
	await ticks(2)
	check_eq(prompt.get_global_rect().end.y, 200.0 - prompt.target_height - 4.0, "Away from the tag it stands over the target again")
	labels.set_display_name("")
	labels.position = Vector2(330, 196)
	await ticks(2)
	check_eq(prompt.get_global_rect().end.y, 200.0 - prompt.target_height - 4.0, "Without a name tag (offline) nothing moves")
	prompt.free()
	target.free()
	labels.free()


## PX-08: for someone to talk to the prompt stands under the lower of the two characters, clear of both faces; a quiet
## name tag is not shown and keeps no room.
func _test_prompt_under_feet() -> void:
	var prompt := _make_prompt()
	var walker := Node2D.new()
	world.add_child(walker)
	prompt.player = walker
	var target := _make_target(Vector2(320, 160), "Nói chuyện với An")
	target.hint = Interactable.Hint.TALK
	for at: Vector2 in [Vector2(320, 190), Vector2(300, 140), Vector2(340, 160)]:
		walker.position = at
		prompt.show_target(target, false)
		await ticks(2)
		var lower := maxf(at.y, target.position.y)
		check_eq(prompt.get_global_rect().position.y, lower + InteractionPrompt.FEET + 4.0, "Under the feet with the player at %s" % at)
		check(_is_whole(prompt.position), "on whole pixels")
	walker.position = Vector2(320, 340)
	await ticks(2)
	check(prompt.get_global_rect().end.y <= 352.0, "and inside the safe margin at the bottom edge")
	var labels := (load("res://scenes/ui/overhead_labels.tscn") as PackedScene).instantiate() as OverheadLabels
	world.add_child(labels)
	labels.set_display_name("Bạn")
	labels.set_quiet(true)
	labels.set_name_hidden(false)
	check(not labels.name_shown() and not (labels.get_node("Tag") as Label).visible and not labels.tag_rect().has_area(), "A quiet name is put away")
	labels.set_quiet(false)
	check(labels.name_shown() and (labels.get_node("Tag") as Label).visible, "and comes back")
	prompt.free()
	target.free()
	walker.free()
	labels.free()


func _test_prompt_position() -> void:
	var prompt := _make_prompt()
	check(not prompt.visible, "Prompt starts hidden")
	var target := _make_target(Vector2(320, 200), "Nói chuyện với An")
	prompt.show_target(target)
	await ticks(SLIDE_TICKS)
	check(prompt.visible, "Prompt shows for a target")
	check_eq(prompt.text, "[E] Nói chuyện với An", "Prompt names the action")
	check_eq(prompt.get_rect().get_center().x, 320.0, "Prompt centers over the target")
	check_eq(prompt.get_rect().end.y, 200.0 - prompt.target_height - 4.0, "Prompt stands 4 px above the sprite top")
	target.position = Vector2(250.25, 150.75)
	await ticks(1)
	check(_is_whole(prompt.position), "Prompt stays on whole pixels for a fractional target")
	check(absf(prompt.get_rect().get_center().x - 250.25) <= 0.75, "Prompt tracks the moving target")
	prompt.free()
	target.free()


func _test_prompt_follows_camera() -> void:
	var prompt := _make_prompt()
	var target := _make_target(Vector2(320, 200), "Xem")
	prompt.show_target(target)
	await ticks(SLIDE_TICKS)
	var settled := prompt.position
	root.canvas_transform = Transform2D(0, Vector2(-40, 12))
	await ticks(1)
	check_eq(prompt.position, settled + Vector2(-40, 12), "Prompt follows the camera")
	root.canvas_transform = Transform2D(0, Vector2(2, 2), 0, Vector2(-320, -200))
	await ticks(1)
	check_eq(prompt.get_rect().end.y, 200.0 - 2.0 * prompt.target_height - 4.0, "Sprite top scales with camera zoom")
	root.canvas_transform = Transform2D.IDENTITY
	prompt.free()
	target.free()


func _test_prompt_clamps() -> void:
	var prompt := _make_prompt()
	var target := _make_target(Vector2.ZERO, LONG_LABEL)
	prompt.show_target(target)
	await ticks(SLIDE_TICKS)
	var spots: Array[Vector2] = [
		Vector2(639, 180), Vector2(1, 180), Vector2(320, 0), Vector2(320, 420), Vector2(639, 0), Vector2(1, 420),
		Vector2(-200, -200), Vector2(900, 900),
	]
	for spot in spots:
		target.position = spot
		await ticks(1)
		check(SAFE_AREA.encloses(prompt.get_rect()), "Prompt stays in the safe margin at %s: %s" % [spot, prompt.get_rect()])
		check(_is_whole(prompt.position), "Clamped prompt stays on whole pixels at %s" % spot)
	target.position = Vector2(639, 180)
	await ticks(1)
	check_eq(prompt.get_rect().end.x, 632.0, "Long label stops at the right margin")
	target.position = Vector2(1, 180)
	await ticks(1)
	check_eq(prompt.position.x, 8.0, "Long label stops at the left margin")
	prompt.free()
	target.free()


func _test_prompt_slide() -> void:
	var prompt := _make_prompt()
	var target := _make_target(Vector2(320, 200), "Xem")
	var rest := 200.0 - prompt.target_height - 4.0 - prompt.size.y
	prompt.show_target(target)
	check(prompt.visible, "Show starts at once")
	check_eq(prompt.position.y, rest + 4.0, "Show starts 4 px low")
	var last := prompt.position.y
	for i in SLIDE_TICKS:
		await ticks(1)
		check(_is_whole(prompt.position), "Show slides on whole pixels")
		check(prompt.position.y <= last, "Show only rises")
		last = prompt.position.y
	check_eq(last, rest, "Show settles at rest")
	prompt.show_target(null)
	check(prompt.visible, "Hide plays before it hides")
	var hidden_after := -1
	for i in SLIDE_TICKS:
		await ticks(1)
		check(_is_whole(prompt.position), "Hide slides on whole pixels")
		if not prompt.visible and hidden_after < 0:
			hidden_after = i
		elif prompt.visible:
			check(prompt.position.y >= last, "Hide only sinks")
			last = prompt.position.y
		check_eq(prompt.modulate, Color.WHITE, "Hide does not use alpha")
		check_eq(prompt.self_modulate, Color.WHITE, "Hide does not use self alpha")
	check(hidden_after >= 0, "Hide finishes")
	prompt.show_target(target)
	await ticks(2)
	prompt.show_target(null)
	await ticks(2)
	prompt.show_target(target)
	await ticks(SLIDE_TICKS)
	check(prompt.visible and prompt.position.y == rest, "Coming back during a hide settles at rest")
	prompt.show_target(null, false)
	check(not prompt.visible, "Unanimated hide is immediate")
	prompt.show_target(target, false)
	check(prompt.visible and prompt.position.y == rest, "Unanimated show is at rest on the same frame")
	await ticks(3)
	check_eq(prompt.position.y, rest, "Unanimated show stays still")
	prompt.free()
	target.free()


func _test_prompt_bob() -> void:
	var prompt := _make_prompt()
	var target := _make_target(Vector2(320, 200), "Xem")
	var rest := 200.0 - prompt.target_height - 4.0 - prompt.size.y
	prompt.show_target(target)
	await ticks(SLIDE_TICKS)
	var heights := {}
	for i in 70:
		await ticks(1)
		heights[prompt.position.y] = true
	check_eq(heights.size(), 2, "Bob uses two heights")
	check(heights.has(rest) and heights.has(rest - 1.0), "Bob moves by 1 px")
	prompt.free()
	target.free()


func _test_prompt_target_changes() -> void:
	var prompt := _make_prompt()
	var first := _make_target(Vector2(200, 200), "Một")
	var second := _make_target(Vector2(400, 120), "Hai")
	prompt.show_target(first)
	await ticks(SLIDE_TICKS)
	prompt.show_target(second)
	check_eq(prompt.text, "[E] Hai", "Prompt switches label")
	check_eq(prompt.get_rect().end.y, 120.0 - prompt.target_height - 4.0, "Switching targets does not replay the slide")
	second.free()
	await ticks(2)
	check(prompt.visible, "A freed target leaves the prompt until focus changes")
	prompt.show_target(null)
	await ticks(SLIDE_TICKS)
	check(not prompt.visible, "Prompt hides after a freed target")
	var blank := _make_target(Vector2(320, 200), "")
	prompt.show_target(blank)
	check(not (prompt.get_node("%Tag") as Label).visible, "An empty action shows the key alone")
	check_eq(prompt.size.x, (prompt.get_node("%Key") as Control).size.x, "Key alone keeps the prompt narrow")
	prompt.free()
	first.free()
	blank.free()


## A click or a tap on the prompt interacts once (PD-091); the mouse click a tap also emulates is ignored.
func _test_prompt_click() -> void:
	var prompt := _make_prompt()
	var target := _make_target(Vector2(200, 200), "Một")
	var clicks: Array[int] = [0]
	prompt.prompt_clicked.connect(func() -> void: clicks[0] += 1)
	prompt.show_target(target)
	await ticks(SLIDE_TICKS)
	var tap := InputEventScreenTouch.new()
	tap.pressed = true
	prompt._gui_input(tap)
	var emulated := _left_click()
	emulated.device = InputEvent.DEVICE_ID_EMULATION
	prompt._gui_input(emulated)
	check_eq(clicks[0], 1, "A tap on the prompt interacts once, not again for its emulated click")
	prompt._gui_input(_left_click())
	check_eq(clicks[0], 2, "A mouse click on the prompt interacts")
	prompt.show_target(null)
	prompt._gui_input(_left_click())
	check_eq(clicks[0], 2, "A leaving prompt ignores clicks")
	prompt.free()
	target.free()


func _test_prompt_detector_focus() -> void:
	var prompt := _make_prompt()
	var detector := InteractionDetector.new()
	var reach := CollisionShape2D.new()
	reach.shape = CircleShape2D.new()
	(reach.shape as CircleShape2D).radius = 20.0
	detector.add_child(reach)
	detector.position = Vector2(320, 200)
	world.add_child(detector)
	detector.focus_changed.connect(prompt.show_target)
	var near := (load(INTERACTABLE_SCENE) as PackedScene).instantiate() as Interactable
	near.prompt = "Gần"
	near.position = Vector2(326, 200)
	world.add_child(near)
	var far := (load(INTERACTABLE_SCENE) as PackedScene).instantiate() as Interactable
	far.prompt = "Xa"
	far.position = Vector2(345, 200)
	world.add_child(far)
	await ticks(4)
	check(prompt.visible and prompt.text.contains("Gần"), "Prompt shows only the detector's focus")
	var focus_changes := record(detector.focus_changed)
	detector.enabled = false
	check_eq(focus_changes, [[null]], "Disabling the detector reports a null focus")
	await ticks(SLIDE_TICKS)
	check(not prompt.visible, "Prompt hides while the detector is disabled")
	detector.enabled = true
	await ticks(SLIDE_TICKS)
	check(prompt.visible and prompt.text.contains("Gần"), "Prompt returns with the detector")
	prompt.free()
	detector.free()
	near.free()
	far.free()


func _test_hud_rows() -> void:
	var hud := _make_hud()
	var quest := _make_quest("Ngày đầu đến trường", ["Đến trước Tòa A", "Gặp Bình"] as Array[String])
	var tracker := _make_tracker(quest)
	hud.bind(tracker)
	await ticks(2)
	check(not hud.visible, "HUD starts hidden")
	var font := ThemeDB.get_project_theme().default_font
	check(font.has_char("·".unicode_at(0)), "Font has the period separator")
	tracker.record_event(QuestTracker.TALKED_TO, &"npc_giver")
	await ticks(2)
	check(hud.visible, "HUD shows when the quest starts")
	check_eq((hud.get_node("%Meta") as Label).text, "Sáng · Ngày đầu đến trường", "Row 1 is the period and the quest")
	check_eq((hud.get_node("%Meta") as Label).theme_type_variation, &"UiNote", "Row 1 uses the secondary style")
	check(not (hud.get_node("%Title") as Label).visible, "No separate quest row: the card is two rows")
	check_eq((hud.get_node("%Step") as Label).text, "Đến trước Tòa A", "Row 2 is the step")
	check_eq(hud.text, "Sáng · Ngày đầu đến trường\nĐến trước Tòa A", "text reads the rows")
	check_eq(hud.get_rect(), Rect2(8, 8, 320, 50), "Two rows are 50 px tall")
	var meta := hud.get_node("%Meta") as Control
	var step := hud.get_node("%Step") as Control
	check_eq(step.get_global_rect().position.y - meta.get_global_rect().position.y, 18.0, "Rows keep the 18 px line pitch")
	check_eq(meta.get_global_rect().position.x - hud.position.x, 8.0, "Side padding is 8 px")
	check_eq((hud.get_node("%Meta") as Control).get_global_rect().position.y - hud.position.y, 8.0, "Top padding is 8 px")
	check_eq(hud.get_global_rect().end.y - step.get_global_rect().end.y, 8.0, "Bottom padding is 8 px")
	hud.period = "Chiều"
	check_eq((hud.get_node("%Meta") as Label).text, "Chiều · Ngày đầu đến trường", "Period setter updates row 1")
	check(hud.text.ends_with("Đến trước Tòa A"), "Period setter leaves the quest rows alone")
	hud.free()


func _test_hud_flash() -> void:
	var hud := _make_hud()
	var quest := _make_quest("Tuần đầu", ["Một", "Hai", "Ba"] as Array[String])
	var tracker := _make_tracker(quest)
	hud.bind(tracker)
	var flash := hud.get_node("%Flash") as ColorRect
	var step := hud.get_node("%Step") as Label
	check_eq(flash.color.to_html(false), "e5ac69", "Flash uses the highlight color")
	check_eq(hud.FLASH_LABEL, &"UiInkLabel", "Flash text uses the ink label")
	tracker.record_event(QuestTracker.TALKED_TO, &"npc_giver")
	check(not flash.visible, "No flash when the quest starts")
	await ticks(FLASH_TICKS)
	check(not flash.visible and step.theme_type_variation == &"", "Still no flash after the quest starts")
	tracker.record_event(QuestTracker.VISITED, &"loc_step_0")
	check_eq(step.text, "Hai", "Step row shows the next step")
	check(flash.visible, "Flash when the step changes")
	check_eq(step.get_theme_color(&"font_color").to_html(false), "222034", "Flash text swaps to ink")
	await ticks(2)
	check_eq(hud.get_rect(), Rect2(8, 8, 320, 50), "Flash does not move the layout")
	check_eq(step.modulate, Color.WHITE, "Flash does not use alpha")
	await ticks(FLASH_TICKS)
	check(not flash.visible and step.theme_type_variation == &"", "Flash returns to normal")
	tracker.record_event(QuestTracker.VISITED, &"loc_step_1")
	await ticks(10)
	check(flash.visible, "Flash runs again on the next step")
	tracker.record_event(QuestTracker.VISITED, &"loc_step_2")
	check(not flash.visible and step.theme_type_variation == &"", "Completing a quest ends the flash")
	await ticks(FLASH_TICKS)
	check(not flash.visible, "Completion does not flash")
	hud.free()


func _test_hud_wrapping() -> void:
	var hud := _make_hud()
	var long_step := "Đi qua cổng chính rồi tìm phòng đào tạo ở tầng một của Tòa A"
	var quest := _make_quest("Tuần đầu", [long_step, "Ngắn"] as Array[String])
	var tracker := _make_tracker(quest)
	hud.bind(tracker)
	tracker.record_event(QuestTracker.TALKED_TO, &"npc_giver")
	await ticks(3)
	check_eq((hud.get_node("%Step") as Label).get_line_count(), 2, "Long step wraps")
	check_eq(hud.get_rect(), Rect2(8, 8, 320, 68), "Wrapped step adds one 18 px line")
	tracker.record_event(QuestTracker.VISITED, &"loc_step_0")
	await ticks(3)
	check_eq(hud.get_rect(), Rect2(8, 8, 320, 50), "HUD shrinks back after a short step")
	hud.free()


func _test_hud_completion() -> void:
	var hud := _make_hud()
	var quest := _make_quest("Tuần đầu", ["Một"] as Array[String])
	var tracker := _make_tracker(quest)
	hud.bind(tracker)
	tracker.record_event(QuestTracker.TALKED_TO, &"npc_giver")
	tracker.record_event(QuestTracker.VISITED, &"loc_step_0")
	await ticks(3)
	check(hud.visible, "HUD stays visible when the quest completes")
	check_eq(hud.text, "Hoàn thành: Tuần đầu", "HUD shows completion")
	check(not (hud.get_node("%Meta") as Label).visible, "Completion hides the period row")
	check(not (hud.get_node("%Step") as Label).visible, "Completion hides the step row")
	check_eq(hud.get_rect(), Rect2(8, 8, 320, 32), "One line is 32 px tall")
	hud.free()


## Progress loaded from the server may already have finished the quest that started by itself: its card goes away.
func _test_hud_finished_progress() -> void:
	var hud := _make_hud()
	var quest := _make_quest("Tuần đầu", ["Một"] as Array[String])
	var tracker := _make_tracker(quest)
	hud.bind(tracker)
	tracker.record_event(QuestTracker.TALKED_TO, &"npc_giver")
	await ticks(1)
	check(hud.visible and hud.view == QuestHud.View.CARD, "The started quest shows its card")
	tracker.state.quest_status[quest.quest_id] = GameState.QuestStatus.COMPLETED
	hud.show_current()
	await ticks(1)
	check(not hud.visible and hud.view == QuestHud.View.HIDDEN, "With every quest finished, show_current hides the card")
	check(not hud.toggle(), "and Tab has nothing to open")
	hud.free()


## Previews and the theme test write sample rows straight into `text`, before or after _ready.
func _test_hud_text_samples() -> void:
	var hud := (load(HUD_SCENE) as PackedScene).instantiate() as QuestHud
	hud.text = "Sáng · Nhiệm vụ\nNgày đầu\nGặp An"
	ui.add_child(hud)
	hud.show()
	await ticks(2)
	check_eq((hud.get_node("%Step") as Label).text, "Gặp An", "Text set before _ready shows up")
	check_eq(hud.get_rect(), Rect2(8, 8, 320, 68), "Sample keeps three rows")
	hud.text = "Ngày đầu\nGặp An"
	await ticks(2)
	check((hud.get_node("%Meta") as Label).visible and not (hud.get_node("%Title") as Label).visible, "Two lines are a header and a step")
	check_eq(hud.get_rect(), Rect2(8, 8, 320, 50), "Two lines are 50 px tall")
	hud.free()
	var prompt := (load(PROMPT_SCENE) as PackedScene).instantiate() as InteractionPrompt
	prompt.text = "[E] Trình giấy tờ"
	ui.add_child(prompt)
	check_eq((prompt.get_node("%Tag") as Label).text, "Trình giấy tờ", "Prompt text drops the key prefix")
	check_eq(prompt.text, "[E] Trình giấy tờ", "Prompt text reads the prefix back")
	prompt.free()


## The preview embeds in a larger page, so it is tested away from the page origin.
func _test_preview() -> void:
	var host := Control.new()
	host.position = Vector2(640, 360)
	ui.add_child(host)
	var preview := (load(PREVIEW_SCENE) as PackedScene).instantiate() as Control
	host.add_child(preview)
	await ticks(3)
	check_eq(preview.size, Vector2(640, 360), "Preview is one screen")
	check(preview.theme == null, "Preview inherits the project theme")
	var samples: Array[Control] = preview.get("samples")
	check_eq(samples.size(), 3, "Preview lists its samples")
	var rects: Array[Rect2] = []
	for sample in samples:
		check(sample.is_visible_in_tree(), "Preview shows " + sample.name)
		check(SAFE_AREA.encloses(sample.get_rect()), sample.name + " stays in the safe margin")
		rects.append(sample.get_rect())
	var hud := preview.get("hud") as QuestHud
	check_eq(hud.get_rect(), Rect2(8, 8, 320, 68), "Preview HUD has three rows")
	check_eq(hud.text.get_slice_count("\n"), 3, "Preview HUD text has three lines")
	var center := preview.get("center_prompt") as InteractionPrompt
	check_eq(center.get_rect().get_center().x, 320.0, "Preview prompt centers on its target")
	check_eq(center.get_rect().end.y, 180.0, "Preview prompt stands on its target")
	check_eq((preview.get("edge_prompt") as InteractionPrompt).get_rect().end.x, 632.0, "Preview edge prompt is clamped")
	await ticks(3)
	for i in samples.size():
		check_eq(samples[i].get_rect(), rects[i], samples[i].name + " is static")
	host.free()


func _test_main_scene() -> void:
	var game := (load("res://scenes/main/game.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await ticks(3)
	var main := game.get_node("LevelHost/Main") as Node2D
	var player := main.get_node("World/Player") as Player
	var prompt := game.get_node("HUD/InteractionPrompt") as InteractionPrompt
	var hud := game.get_node("HUD/QuestHud") as QuestHud
	var box := game.get_node("HUD/DialogueBox") as DialogueBox
	var binh := main.get_node("World/NPCs/StudentBinh") as NPC
	player.global_position = binh.global_position + Vector2(0, 24)
	await ticks(SLIDE_TICKS)
	check(prompt.visible, "Main: prompt shows near Bình")
	check_eq(prompt.get_parent_area_size(), Vector2(640, 360), "Main: prompt clamps against the 640x360 viewport")
	var target := binh.get_node("Interactable") as Interactable
	var origin := target.get_global_transform_with_canvas().origin
	check_eq(prompt.get_rect().get_center().x, origin.x, "Main: prompt centers over Bình under the real camera")
	check_eq(target.marker_height, Paperdoll.HEAD_TOP + 4.0, "Main: Bình's marker sits 4 px above his 32 px head")
	check_eq(prompt.get_rect().position.y, origin.y + 24.0 + InteractionPrompt.FEET + 4.0, "Main: the prompt stands under the player's feet, 24 px south of Bình")
	await tap_action(&"interact")
	await ticks(SLIDE_TICKS)
	check(box.visible, "Main: dialogue opens")
	check(not prompt.visible, "Main: prompt is hidden while the dialogue is open")
	# Bình's three lines and the reply to the first choice (binh_default).
	for i in 4:
		await _next_line(box)
	await ticks(SLIDE_TICKS)
	check(not box.visible and prompt.visible, "Main: prompt returns after the dialogue")
	# The card's period is the clock's (Việt Nam time), so the two never disagree.
	var clock := game.get_node("HUD/ClockPanel") as ClockPanel
	clock.clock = func() -> int: return 1794848400 + 9 * 3600 + 30 * 60
	clock.refresh()
	check(hud.visible and hud.text.begins_with("Sáng · Trở thành Uiter"), "Main: HUD shows the period and the quest")
	clock.clock = func() -> int: return 1794848400 + 23 * 3600
	clock.refresh()
	check(hud.text.begins_with("Đêm · Trở thành Uiter"), "Main: the card's period follows the clock")
	# The gate check's [E] stands over the closed gate leaves, not on them.
	var checkpoint := main.get_node("World/GateA/Checkpoint") as GateCheckpoint
	var leaf := main.get_node("World/GateA/Barrier/ClosedArt/LeafLeft") as Sprite2D
	var prompt_bottom := checkpoint.global_position.y - (checkpoint.marker_height - InteractionPrompt.MARKER_GAP)
	check(prompt_bottom <= leaf.global_position.y + leaf.offset.y,
			"Main: the gate check's prompt stands above the gate leaves (%s <= %s)" % [prompt_bottom, leaf.global_position.y + leaf.offset.y])
	# ONB-01: the key hints say how to move until the player has walked 32 px (a step aside on joining does not count).
	var shell := game as GameShell
	var hints := shell.key_hints as KeyHints
	check(hints.shows_move_hint(), "Main: the key hints say how to move before the first steps")
	var hint_rect := hints.get_global_rect()
	check(SAFE_AREA.encloses(hint_rect), "Main: with the move hint the key hints stay in the safe margin (%s)" % hint_rect)
	for i in 15:  # 15 frames at 120 px/s: 30 px
		player.motion_updated.emit(Vector2.RIGHT, Vector2(120, 0))
	check(hints.shows_move_hint(), "Main: 30 px walked, the hint stays")
	player.motion_updated.emit(Vector2.RIGHT, Vector2(120, 0))
	check(not hints.shows_move_hint(), "Main: 32 px walked, the hint goes")
	# The key hints' caps open what their keys open.
	(game.get_node("HUD/KeyHints/Row/MenuKey") as Control).gui_input.emit(_left_click())
	await ticks(2)
	check(shell.menu.is_open(), "Main: clicking [Esc] opens the menu")
	shell.menu.close()
	await ticks(2)
	(game.get_node("HUD/KeyHints/Row/MapKey") as Control).gui_input.emit(_left_click())
	await ticks(2)
	var map := shell.gameplay.campus_map
	check(map != null and (map.visible if not map.locked else shell.toast.current() == Toast.MAP_LOCKED or shell.toast._queue.has(Toast.MAP_LOCKED)),
			"Main: clicking [M] opens the map, or says why it is still locked")
	shell.menu.close()
	game.queue_free()
	await ticks(1)


func _left_click() -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	return event


## The tracker folds and opens on a click without touch mode too (UX audit 2026-12-02).
func _test_hud_click() -> void:
	var hud := _make_hud()
	var tracker := _make_tracker(_make_quest("Tuần đầu", ["Một", "Hai"] as Array[String]))
	hud.bind(tracker)
	tracker.record_event(QuestTracker.TALKED_TO, &"npc_giver")
	await ticks(2)
	check_eq(hud.mouse_filter, Control.MOUSE_FILTER_STOP, "Click: the tracker takes clicks on the desktop")
	check_eq(hud.mouse_default_cursor_shape, Control.CURSOR_POINTING_HAND, "Click: with a pointing hand")
	check_eq(hud.tooltip_text, QuestHud.CLICK_TOOLTIP, "Click: and a tooltip")
	var before := hud.view
	hud.gui_input.emit(_left_click())
	await ticks(1)
	check(hud.view != before, "Click: a click changes the view (%s -> %s)" % [before, hud.view])
	hud.gui_input.emit(_left_click())
	await ticks(1)
	check_eq(hud.view, before, "Click: another click changes it back")
	hud.free()


func _test_key_hints() -> void:
	var hints := (load("res://scenes/ui/key_hints.tscn") as PackedScene).instantiate() as KeyHints
	ui.add_child(hints)
	await ticks(1)
	var fired: Array[String] = []
	hints.map_pressed.connect(func() -> void: fired.append("map"))
	hints.menu_pressed.connect(func() -> void: fired.append("menu"))
	var map_key := hints.get_node("Row/MapKey") as Control
	var menu_key := hints.get_node("Row/MenuKey") as Control
	check(map_key.tooltip_text == KeyHints.MAP_TOOLTIP and menu_key.tooltip_text == KeyHints.MENU_TOOLTIP, "Hints: the caps have tooltips")
	check(map_key.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND, "Hints: and a pointing hand")
	map_key.gui_input.emit(_left_click())
	menu_key.gui_input.emit(_left_click())
	var right := _left_click()
	right.button_index = MOUSE_BUTTON_RIGHT
	map_key.gui_input.emit(right)
	check_eq(fired, ["map", "menu"] as Array[String], "Hints: a left click on [M] and [Esc] asks for the map and the menu")
	for path: String in ["Row/MapLabel", "Row/MenuLabel"]:
		(hints.get_node(path) as Control).gui_input.emit(_left_click())
	check_eq(fired, ["map", "menu", "map", "menu"] as Array[String], "Hints: so does a click on the words")
	# ONB-01: how to move, until the player has walked; the shell turns it on and off.
	var move := hints.get_node("Row/MoveLabel") as Label
	check(not hints.shows_move_hint() and not move.visible, "Hints: no move hint by default")
	hints.set_move_hint(true)
	check(hints.shows_move_hint() and move.text == KeyHints.MOVE_TEXT and move.text == "WASD / mũi tên: Di chuyển", "Hints: the move hint")
	hints.set_move_hint(false)
	check(not move.visible and not (hints.get_node("Row/MoveGap") as Control).visible, "Hints: and off again")
	hints.free()


func _test_clock_peek() -> void:
	var clock := (load("res://scenes/ui/clock_panel.tscn") as PackedScene).instantiate() as ClockPanel
	ui.add_child(clock)
	await ticks(1)
	var status := clock.get_node("%Status") as Control
	status.hide()
	clock._peek_left = 0.0
	clock.mouse_entered.emit()
	check(status.visible, "Clock: hovering shows the period and the explored share")
	status.hide()
	clock._peek_left = 0.0
	clock.gui_input.emit(_left_click())
	check(status.visible, "Clock: so does a click")
	check_eq(clock._peek_left, ClockPanel.PEEK_SECONDS, "Clock: for PEEK_SECONDS")
	check_eq(clock.mouse_filter, Control.MOUSE_FILTER_PASS, "Clock: it hears the pointer without taking the clicks")
	clock.free()


## One E finishes the typing and the next moves on; the box ignores presses during its input lock.
func _next_line(box: DialogueBox) -> void:
	while box.is_input_locked():
		await ticks(1)
	if box.is_typing():
		await tap_action(&"interact")
		while box.is_input_locked():
			await ticks(1)
	await tap_action(&"interact")


## Progressive disclosure: the card peeks on every quest change, folds to the chip, Tab pins it, and the whole
## tracker hides while another overlay holds the controls.
func _test_hud_views() -> void:
	var hud := _make_hud()
	hud.peek_seconds = 0.2
	var quest := _make_quest("Tuần đầu", ["Một", "Hai"] as Array[String])
	var tracker := _make_tracker(quest)
	hud.bind(tracker)
	var chip := hud.get_node("%Chip") as Control
	tracker.record_event(QuestTracker.TALKED_TO, &"npc_giver")
	await ticks(2)
	check(hud.visible and hud.view == QuestHud.View.CARD, "Starting a quest opens the card")
	check(not chip.visible, "The card hides the chip")
	await create_timer(0.3).timeout
	await ticks(2)
	check(hud.visible and hud.view == QuestHud.View.CHIP, "The card folds to the chip by itself")
	check(chip.visible and not (hud.get_node("%Step") as Label).visible, "The chip shows no quest rows")
	check(hud.get_rect().size.x < 120.0 and hud.get_rect().size.y <= 24.0, "The chip is a thin line (%s)" % hud.get_rect().size)
	check_eq((hud.get_node("%Chip/Label") as Label).text, "Một · Tab", "PX-11: the chip says the current step")
	check(SAFE_AREA.encloses(hud.get_rect()), "The chip stays in the safe margin")
	await tap_action(&"toggle_quest")
	await ticks(2)
	check_eq(hud.view, QuestHud.View.CARD, "Tab opens the card")
	check_eq(hud.get_rect().size.x, 320.0, "The card is 320 px wide again")
	await create_timer(0.3).timeout
	check_eq(hud.view, QuestHud.View.CARD, "A card opened with Tab stays open")
	await tap_action(&"toggle_quest")
	check_eq(hud.view, QuestHud.View.CHIP, "Tab folds it again")
	hud.set_suppressed(true)
	check(not hud.visible, "Another overlay hides the tracker")
	check(not hud.toggle(), "Tab does nothing while hidden")
	hud.set_suppressed(false)
	check(hud.visible and hud.view == QuestHud.View.CHIP, "The chip comes back after the overlay")
	tracker.record_event(QuestTracker.VISITED, &"loc_step_0")
	check(hud.view == QuestHud.View.CARD and (hud.get_node("%Flash") as ColorRect).visible, "A new step peeks and flashes")
	tracker.record_event(QuestTracker.VISITED, &"loc_step_1")
	check(hud.view == QuestHud.View.CARD and hud.text.begins_with("Hoàn thành"), "Completion peeks")
	# PX-01: the server's progress may answer at any moment of the peek; it does not take the line away.
	hud.show_current()
	check(hud.view == QuestHud.View.CARD and hud.text.begins_with("Hoàn thành"), "Progress arriving at once keeps the completion line")
	await create_timer(0.1).timeout
	hud.show_current()
	check(hud.visible and hud.text.begins_with("Hoàn thành"), "and so does progress arriving halfway")
	await create_timer(0.3).timeout
	await ticks(2)
	check(not hud.visible and hud.view == QuestHud.View.HIDDEN, "With no active quest the tracker hides after the peek")
	check(not hud.toggle(), "Tab does nothing without a quest")
	hud.free()


## PX-11: a long step is cut to the chip's width, and a new player's card stays open until they have walked.
func _test_hud_chip_and_hold() -> void:
	var hud := _make_hud()
	hud.peek_seconds = 0.1
	var long_step := "Vào tòa A nhận thẻ sinh viên rồi qua quầy bên cạnh nhận áo polo và mũ tân sinh viên"
	var quest := _make_quest("Tuần đầu", [long_step, "Hai"] as Array[String])
	hud.bind(_make_tracker(quest))
	hud.hold_open(true)
	hud._tracker.record_event(QuestTracker.TALKED_TO, &"npc_giver")
	await create_timer(0.3).timeout
	check_eq(hud.view, QuestHud.View.CARD, "Held open, the card does not fold")
	hud.hold_open(false)
	check_eq(hud.view, QuestHud.View.CARD, "Released, it stays for its usual time")
	await create_timer(0.3).timeout
	await ticks(2)
	check_eq(hud.view, QuestHud.View.CHIP, "and then folds")
	var label := hud.get_node("%Chip/Label") as Label
	check(label.text.begins_with("Vào tòa A") and label.text.ends_with("… · Tab"), "A long step is cut with … (%s)" % label.text)
	hud.set_touch_enabled(true)
	await ticks(2)
	check(hud.get_rect().size.x <= 320.0, "The touch chip is no wider than the card (%s)" % hud.get_rect().size)
	hud.free()
