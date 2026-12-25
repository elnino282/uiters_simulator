extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/gate_checkpoint_test.gd
## GameState item flags, the GateCheckpoint card-check rule and signals, and GateBarrier physics on an
## isolated fixture (a real Player walking into the barrier).

const PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")
const CHECKPOINT_SCENE: PackedScene = preload("res://scenes/interaction/gate_checkpoint.tscn")
const BARRIER_SCENE: PackedScene = preload("res://scenes/world/gate_barrier.tscn")
const NO_CARD: DialogueData = preload("res://data/dialogue/gate_no_card.tres")
const REFUSED: DialogueData = preload("res://data/dialogue/gate_refused.tres")

var world: Node2D
var player: Player
var checkpoint: GateCheckpoint
var barrier: GateBarrier
var state: GameState


func run_tests() -> void:
	_test_flags()
	world = Node2D.new()
	player = PLAYER_SCENE.instantiate() as Player
	player.position = Vector2(0, 40)
	world.add_child(player)
	barrier = BARRIER_SCENE.instantiate() as GateBarrier
	world.add_child(barrier)
	checkpoint = CHECKPOINT_SCENE.instantiate() as GateCheckpoint
	checkpoint.position = Vector2(400, 0)
	checkpoint.no_card_dialogue = NO_CARD
	checkpoint.refused_dialogue = REFUSED
	world.add_child(checkpoint)
	root.add_child(world)
	await ticks(3)
	_test_scene_setup()
	_test_unconfigured()
	state = GameState.new()
	checkpoint.configure(state)
	_test_outcomes()
	_test_signals()
	await _test_barrier()
	_test_open_gate()
	world.queue_free()
	await ticks(1)


func _test_flags() -> void:
	var fresh := GameState.new()
	check(fresh.has_admission_letter, "A new game starts with the admission letter")
	check(not fresh.has_student_card, "A new game starts without a student card")
	check(fresh.has_flag(&"has_admission_letter") and not fresh.has_flag(&"has_student_card"), "has_flag reads the item flags")
	fresh.has_student_card = true
	check(fresh.has_flag(&"has_student_card"), "has_flag follows the current value")
	check_eq(GameState.ITEM_FLAGS, [&"has_admission_letter", &"has_student_card"] as Array[StringName], "Known item flags")
	expect_error("unknown flag 'has_no_such_flag'")
	check(not fresh.has_flag(&"has_no_such_flag"), "Unknown flag reads as false")


func _test_scene_setup() -> void:
	check_eq(checkpoint.collision_layer, Interactable.INTERACTION_LAYER, "Checkpoint is on the interaction layer")
	check(checkpoint.collision_mask == 0 and not checkpoint.monitoring, "Checkpoint is passive")
	check_eq(checkpoint.subject_id, &"npc_gate_guard", "Checkpoint subject is the gate guard")
	check(not checkpoint.prompt.is_empty(), "Checkpoint has a prompt")
	check(barrier.collision_layer == GateBarrier.WORLD_LAYER and barrier.collision_mask == 0, "Barrier is world-solid")
	check(not barrier.is_open(), "Barrier starts closed")
	check((barrier.get_node("ClosedArt") as Node2D).visible, "Closed barrier shows its leaves")


func _test_unconfigured() -> void:
	# Expected to print one "has no GameState" warning per call.
	check_eq(checkpoint.outcome(), GateCheckpoint.Outcome.REFUSED, "Without a GameState the gate refuses")


func _test_outcomes() -> void:
	_set_papers(true, false)
	check_eq(checkpoint.outcome(), GateCheckpoint.Outcome.GUIDED, "Letter only: guided in")
	check_eq(checkpoint.current_dialogue(), NO_CARD, "Letter only: gate_no_card")
	_set_papers(false, true)
	check_eq(checkpoint.outcome(), GateCheckpoint.Outcome.PASS, "Card: pass")
	check(checkpoint.current_dialogue() == null, "Card: no dialogue")
	_set_papers(true, true)
	check_eq(checkpoint.outcome(), GateCheckpoint.Outcome.PASS, "Card and letter: the card wins")
	_set_papers(false, false)
	check_eq(checkpoint.outcome(), GateCheckpoint.Outcome.REFUSED, "No papers: refused")
	check_eq(checkpoint.current_dialogue(), REFUSED, "No papers: gate_refused")
	check_eq(String(NO_CARD.dialogue_id), "gate_no_card", "gate_no_card id")
	check_eq(String(REFUSED.dialogue_id), "gate_refused", "gate_refused id")


func _test_signals() -> void:
	var shown := record(checkpoint.card_shown)
	var granted := record(checkpoint.passage_granted)
	var refused := record(checkpoint.passage_refused)
	var interacted := record(checkpoint.interacted)
	var finished := record(checkpoint.interaction_finished)

	_set_papers(false, true)
	checkpoint.interact(player)
	check(shown.size() == 1 and granted.size() == 1, "Card: card_shown and passage_granted at once")
	checkpoint.finish_interaction()
	check_eq(granted.size(), 1, "Card: finishing does not grant twice")

	_set_papers(true, false)
	checkpoint.interact(player)
	check_eq(granted.size(), 1, "Letter: nothing granted while the guard talks")
	checkpoint.finish_interaction()
	check_eq(granted.size(), 2, "Letter: passage granted after the dialogue")
	check_eq(shown.size(), 1, "Letter: no card shown")

	_set_papers(false, false)
	checkpoint.interact(player)
	checkpoint.finish_interaction()
	check_eq(refused.size(), 1, "No papers: passage_refused after the dialogue")
	check_eq(granted.size(), 2, "No papers: nothing granted")

	checkpoint.finish_interaction()
	check(refused.size() == 1 and granted.size() == 2, "A stray finish emits no gate signal")
	check(interacted.size() == 3 and finished.size() == 4, "Base Interactable signals still fire")
	check_eq(interacted[0][0], player, "interacted carries the actor")

	# The outcome is fixed when the interaction starts, not when it ends.
	_set_papers(true, false)
	checkpoint.interact(player)
	_set_papers(false, false)
	checkpoint.finish_interaction()
	check(granted.size() == 3 and refused.size() == 1, "Outcome decided at interact()")


func _test_barrier() -> void:
	var opened := record(barrier.opened)
	var closed := record(barrier.closed)
	checkpoint.passage_granted.connect(barrier.open)
	await _walk_up(40)
	check(player.global_position.y > 0.0, "Closed barrier blocks the player (y = %.1f)" % player.global_position.y)

	_set_papers(false, true)
	checkpoint.interact(player)
	checkpoint.finish_interaction()
	check(barrier.is_open() and opened.size() == 1, "passage_granted opens the barrier")
	await _test_leaves()
	barrier.open()
	check_eq(opened.size(), 1, "open() is idempotent")
	await _walk_up(40)
	check(player.global_position.y < -20.0, "Open barrier lets the player through (y = %.1f)" % player.global_position.y)

	barrier.close()
	barrier.close()
	check(not barrier.is_open() and closed.size() == 1, "close() closes once")
	check((barrier.get_node("ClosedArt") as Node2D).visible, "Closed again: the leaves are back")
	player.global_position = Vector2(0, 40)
	await ticks(2)
	await _walk_up(40)
	check(player.global_position.y > 0.0, "Closed again: blocks the player")

	_set_papers(false, false)
	checkpoint.interact(player)
	checkpoint.finish_interaction()
	await ticks(2)
	check(not barrier.is_open(), "Refusal leaves the barrier closed")


## The card counts at a gate that is open already (opened with the letter, or on an earlier day); it opens nothing.
func _test_open_gate() -> void:
	checkpoint.barrier = barrier
	barrier.open()
	var presented := record(checkpoint.card_presented)
	var shown := record(checkpoint.card_shown)
	var granted := record(checkpoint.passage_granted)
	_set_papers(true, false)
	check(not checkpoint.swipe() and presented.is_empty(), "Open gate, letter only: no card to present")
	_set_papers(false, true)
	check(not checkpoint.swipe() and presented.size() == 1, "Open gate: the card is presented")
	check(shown.is_empty() and granted.is_empty(), "and neither greeted nor let through again")
	barrier.close()
	check(checkpoint.swipe() and presented.size() == 2 and shown.size() == 1 and granted.size() == 1,
			"Closed gate: the card is presented once and opens it")


## The leaves slide to their pillars on whole pixels and give way to the folded stacks; slide() sets the pace.
func _test_leaves() -> void:
	var closed_art := barrier.get_node("ClosedArt") as Node2D
	var left := barrier.get_node("ClosedArt/LeafLeft") as Sprite2D
	var right := barrier.get_node("ClosedArt/LeafRight") as Sprite2D
	for seconds: float in [GateBarrier.QUICK_SECONDS, 0.8]:
		if seconds != GateBarrier.QUICK_SECONDS:
			barrier.slide(seconds)
		var frames := 0
		var whole := true
		var last := -1.0
		while closed_art.visible and frames < 120:
			var shift := right.position.x
			whole = whole and shift == roundf(shift) and shift >= last and left.region_rect.position.x == shift \
					and left.region_rect.size.x == 96.0 - shift and right.region_rect.size.x == 96.0 - shift
			last = shift
			frames += 1
			await ticks(1)
		check(absf(frames / 60.0 - seconds) < 0.07, "The leaves slide aside in %.2f s (%.2f)" % [seconds, frames / 60.0])
		check(whole, "both alike, on whole pixels")
		check((barrier.get_node("OpenArt") as Node2D).visible, "Open barrier hides its leaves and shows the folded stacks")


func _walk_up(frames: int) -> void:
	Input.action_press(&"move_up")
	await ticks(frames)
	Input.action_release(&"move_up")
	await ticks(1)


func _set_papers(letter: bool, card: bool) -> void:
	state.has_admission_letter = letter
	state.has_student_card = card
