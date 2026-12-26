extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/npc_interaction_test.gd
## Isolated fixture: NPC enum state machine, Interactable signals, InteractionDetector focus/request
## through the real `interact` action, its facing-aware choice and hysteresis (GF-06), and Player.set_controls_enabled.

const PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")
const NPC_SCENE: PackedScene = preload("res://scenes/npc/npc.tscn")

var world: Node2D
var player: Player
var detector: InteractionDetector
var npc_a: NPC
var npc_b: NPC


func run_tests() -> void:
	world = Node2D.new()
	world.y_sort_enabled = true
	player = PLAYER_SCENE.instantiate() as Player
	player.position = Vector2(400, 300)
	world.add_child(player)
	npc_a = _npc(&"npc_test_a", Vector2(400, 200))
	npc_b = _npc(&"npc_test_b", Vector2(800, 300))
	root.add_child(world)
	detector = player.get_node("InteractionDetector") as InteractionDetector
	await ticks(3)
	_test_layers()
	_test_state_machine()
	await _test_focus_and_request()
	await _test_facing_and_hysteresis()
	await _test_greeting_comes_last()
	await _test_controls()
	await _test_custom_sprite_npc()
	world.queue_free()
	await ticks(1)


func _npc(id: StringName, at: Vector2) -> NPC:
	var definition := NPCDefinition.new()
	definition.npc_id = id
	definition.display_name = String(id)
	definition.tint = Color(0.8, 0.9, 1)
	var npc := NPC_SCENE.instantiate() as NPC
	npc.definition = definition
	npc.position = at
	world.add_child(npc)
	return npc


func _test_layers() -> void:
	var area := npc_a.interactable
	check_eq(area.collision_layer, Interactable.INTERACTION_LAYER, "Interactable on interaction layer")
	check(area.collision_mask == 0 and not area.monitoring and area.monitorable, "Interactable is passive")
	check(detector.collision_layer == 0 and detector.collision_mask == Interactable.INTERACTION_LAYER, "Detector scans interaction layer only")
	check(npc_a.collision_layer == 2 and npc_a.collision_mask == 0, "NPC body is world-solid (blocks player)")
	check_eq(npc_a.interactable.subject_id, &"npc_test_a", "Definition sets subject id")
	check_eq((npc_a.get_node("AnimatedSprite2D") as CanvasItem).modulate, Color(0.8, 0.9, 1), "Definition tint applied")


func _test_state_machine() -> void:
	var changes := record(npc_a.state_changed)
	var sprite := npc_a.get_node("AnimatedSprite2D") as AnimatedSprite2D
	var speaker := Node2D.new()
	world.add_child(speaker)
	speaker.global_position = npc_a.global_position + Vector2(-40, 0)
	check_eq(npc_a.mode, NPC.Mode.IDLE, "Starts idle")
	check_eq(sprite.animation, &"idle_down", "Default facing from definition")
	npc_a.interactable.interact(speaker)
	check_eq(npc_a.mode, NPC.Mode.TALKING, "interacted -> TALKING")
	check_eq(sprite.animation, &"idle_left", "Turns toward the speaker without walking")
	npc_a.interactable.interact(speaker)
	check_eq(changes.size(), 1, "No emission on self-transition")
	check_eq(changes[0], [NPC.Mode.IDLE, NPC.Mode.TALKING], "state_changed(from, to)")
	npc_a.interactable.finish_interaction()
	check_eq(npc_a.mode, NPC.Mode.IDLE, "interaction_finished -> IDLE")
	check_eq(changes.size(), 2, "Second transition emitted")
	check_eq(sprite.animation, &"idle_down", "Returns to its default facing")
	speaker.queue_free()


func _test_focus_and_request() -> void:
	var focus := record(detector.focus_changed)
	var requests := record(detector.interaction_requested)
	check(detector.focus == null, "Nothing in reach at start")
	await tap_action(&"interact")
	check(requests.is_empty(), "interact with nothing in reach does nothing")
	player.global_position = npc_a.global_position + Vector2(0, 26)
	await ticks(3)
	check(detector.focus == npc_a.interactable, "Nearest interactable focused")
	check(not focus.is_empty() and focus.back()[0] == npc_a.interactable, "focus_changed emitted")
	await tap_action(&"interact")
	check_eq(requests.size(), 1, "interact action requests once")
	check(requests.size() == 1 and requests[0][0] == npc_a.interactable, "Request targets the focused interactable")
	detector.enabled = false
	check(detector.focus == null and focus.back()[0] == null, "Disabling clears focus")
	await tap_action(&"interact")
	check_eq(requests.size(), 1, "Disabled detector ignores interact")
	detector.enabled = true
	await ticks(2)
	player.global_position = Vector2(600, 300)
	await ticks(3)
	check(detector.focus == null, "Focus cleared when walking away")


func _interactable(at: Vector2) -> Interactable:
	var area := Interactable.new()
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 8.0
	shape.shape = circle
	area.add_child(shape)
	area.position = at
	world.add_child(area)
	return area


## GF-06: two targets 24 px apart. Looking at A while 1 px nearer B keeps A; stepping 1 px back and forth does not
## flip the prompt; turning to B moves it.
func _test_facing_and_hysteresis() -> void:
	var a := _interactable(Vector2(1188, 300))
	var b := _interactable(Vector2(1212, 300))
	var doll := player.paperdoll()
	check(detector.paperdoll == doll, "The detector reads the player's facing")
	doll.set_facing(&"left")
	player.global_position = Vector2(1201, 300)
	await ticks(3)
	check(detector.focus == a, "1 px nearer B but looking at A: A is focused")
	doll.set_facing(&"down")
	var focus := record(detector.focus_changed)
	for i in 10:
		player.global_position = Vector2(1199 if i % 2 == 0 else 1201, 300)
		await ticks(1)
	check(focus.size() <= 1, "Stepping 1 px back and forth for 10 ticks changes the focus at most once (%d)" % focus.size())
	doll.set_facing(&"right")
	await ticks(2)
	check(detector.focus == b, "Turning to B moves the focus to B")
	player.face_toward(a.global_position)
	check_eq(doll.facing, &"left", "face_toward turns the player to look at a target")
	a.queue_free()
	b.queue_free()
	player.global_position = Vector2(600, 300)
	await ticks(3)


## PX-27: the offer to greet someone shows only with nothing else in reach; an NPC, a door or a table takes the prompt at once.
func _test_greeting_comes_last() -> void:
	var someone := {"peer": 7, "at": Vector2(610, 300), "top": 20.0, "prompt": "Chào An"}
	var offered: Array[Dictionary] = [{}]
	var offer := GreetOffer.new()
	offer.choose = func() -> Dictionary: return offered[0]
	offer.detector = detector
	player.add_child(offer)
	var greeted := record(offer.interacted)
	var requests := record(detector.interaction_requested)
	await ticks(2)
	check(detector.focus == null, "Nobody to greet: no prompt")
	offered[0] = someone
	await ticks(2)
	check(detector.focus == offer and offer.prompt == "Chào An" and offer.global_position == Vector2(610, 300), "With nothing else in reach the prompt offers to greet")
	await tap_action(&"interact")
	check(requests.size() == 1 and requests[0][0] == offer, "and E asks for it")
	offer.interact(player)
	check_eq(greeted.size(), 1, "The offer reports the press")
	# Right on the player, nearer than anything else could be, it still gives way.
	someone.at = player.global_position
	player.global_position = npc_a.global_position + Vector2(0, 26)
	someone.at = player.global_position
	await ticks(3)
	check(detector.focus == npc_a.interactable, "An NPC in reach goes first")
	player.global_position = Vector2(600, 300)
	await ticks(3)
	check(detector.focus == offer, "Away from it the greeting is back")
	var table := _interactable(Vector2(600, 310))
	await ticks(3)
	check(detector.focus == table, "A table or a door that comes in reach takes the prompt")
	table.queue_free()
	await ticks(3)
	offered[0] = {}
	await ticks(2)
	check(detector.focus == null and detector.fallback == null, "Nobody left to greet: the prompt goes")
	offer.queue_free()
	await ticks(1)


func _test_controls() -> void:
	player.global_position = Vector2(600, 300)
	player.set_controls_enabled(false)
	Input.action_press(&"move_right")
	await ticks(10)
	check(player.global_position.is_equal_approx(Vector2(600, 300)), "No movement while controls are disabled")
	# A key held while something else had the controls is forgotten when they come back (2026-11-28): its release may
	# have been swallowed (a Vietnamese IME in a text field), and it would walk the player on its own.
	player.set_controls_enabled(true)
	await ticks(10)
	check(player.global_position.is_equal_approx(Vector2(600, 300)), "A key held through the pause does not walk the player")
	Input.action_press(&"move_right")
	await ticks(10)
	Input.action_release(&"move_right")
	check(player.global_position.x > 610.0, "Movement resumes with a new press")


func _test_custom_sprite_npc() -> void:
	var dau := load("res://data/npcs/npc_dau_dau.tres") as NPCDefinition
	check(dau != null and dau.sprite_frames != null and dau.portrait_for(&"default") != null,
			"Đậu Đậu definition loads with custom SpriteFrames and portrait")
	if dau == null:
		return
	var npc := NPC_SCENE.instantiate() as NPC
	npc.definition = dau
	npc.position = Vector2(500, 300)
	world.add_child(npc)
	await ticks(1)
	var sprite := npc.get_node("AnimatedSprite2D") as AnimatedSprite2D
	check(sprite.sprite_frames == dau.sprite_frames and sprite.animation == &"idle_down",
			"NPC applies custom SpriteFrames and faces default direction")
	npc.queue_free()
	await ticks(1)
