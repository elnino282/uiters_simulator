extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/classroom_events_test.gd
const LEVEL_SCENE := "res://scenes/levels/toa_c_classroom.tscn"
const LINES: TeacherLines = preload("res://data/minigames/classroom/teacher_lines.tres")


func run_tests() -> void:
	check_eq(LINES.speaker, "Thầy Đông", "Host")
	await _test_level()


func _test_level() -> void:
	var level := (load(LEVEL_SCENE) as PackedScene).instantiate()
	root.add_child(level)
	await ticks(2)
	var facade := level.get_node("LevelFacade") as LevelFacade
	var lecturer := facade.npcs.get_node_or_null("ThayBien") as NPC
	check(lecturer != null and lecturer.npc_id() == &"npc_lecturer_bien" and lecturer.definition.display_name == "Thầy Đông",
			"The classroom has its lecturer, a made-up character")
	check(lecturer != null and lecturer.get_node_or_null("Paperdoll") != null and Rect2(-112, -144, 224, 60).has_point(lecturer.position),
			"drawn as a 16x32 paperdoll in the front of the room")
	var crowd := facade.classroom_crowd
	check(crowd.teacher_talk != null and crowd.teacher_talk.bubble_text().is_empty(), "The crowd knows the lecturer's bubble, empty at first")
	crowd.teacher_say(LINES.opening)
	check_eq(crowd.teacher_talk.bubble_text(), LINES.opening, "Opening over lecturer")
	check_eq(lecturer.definition.dialogue.lines[0].speaker, LINES.speaker, "NPC and MC match")
	check_eq(lecturer.definition.portraits.size(), 3, "Expressions")
	level.queue_free()
	await ticks(1)
