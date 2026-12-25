class_name InteractionDetector
extends Area2D
## Player component: tracks overlapping Interactables, focuses the best one and requests an
## interaction when the `interact` action is pressed. It decides nothing about what happens next.
## The best one is the nearest, with a bonus for what the player looks at and a penalty for what is behind them; the
## focus only moves to a candidate that beats it by SWITCH_MARGIN, so a 1 px step between two targets keeps it (GF-06).

signal focus_changed(target: Interactable)
signal interaction_requested(target: Interactable)

## Pixels of score per unit of facing.dot(direction to the candidate): one in front gains 8 px, one behind loses 8 px.
const FACING_WEIGHT := 8.0
## A new candidate takes the focus only when its score is at least this many pixels better.
const SWITCH_MARGIN := 6.0

## The drawing whose facing counts; null scores by distance alone.
@export var paperdoll: Paperdoll

## False while the player is busy (dialogue, menus): no focus, no requests.
var enabled: bool = true:
	set(value):
		enabled = value
		_refresh_focus()
var focus: Interactable = null
## Offered only while nothing is in reach (a greeting, PX-27): whatever comes into reach takes the focus at once.
var fallback: Interactable = null
var _focus_prompt: String = ""
var _nearby: Array[Interactable] = []


func _ready() -> void:
	collision_layer = 0
	collision_mask = Interactable.INTERACTION_LAYER
	monitoring = true
	monitorable = false
	area_entered.connect(_on_area_entered)
	area_exited.connect(_on_area_exited)


func _physics_process(_delta: float) -> void:
	_refresh_focus()


func _unhandled_input(event: InputEvent) -> void:
	if focus == null or not enabled:
		return
	var action := focus.interact_action if not focus.interact_action.is_empty() else &"interact"
	if event.is_action_pressed(action) and request_interaction():
		get_viewport().set_input_as_handled()


## Emits interaction_requested for the focused target. Returns true when a request was made.
func request_interaction() -> bool:
	_refresh_focus()
	if not enabled or focus == null:
		return false
	interaction_requested.emit(focus)
	return true


func _on_area_entered(area: Area2D) -> void:
	if area is Interactable and not _nearby.has(area):
		_nearby.append(area as Interactable)


func _on_area_exited(area: Area2D) -> void:
	if area is Interactable:
		_nearby.erase(area as Interactable)


func _refresh_focus() -> void:
	var best: Interactable = null
	if enabled:
		var best_score := INF
		var focus_score := INF
		for candidate in _nearby:
			if not is_instance_valid(candidate) or not candidate.is_inside_tree():
				continue
			var candidate_score := score(candidate)
			if candidate == focus:
				focus_score = candidate_score
			if candidate_score < best_score:
				best_score = candidate_score
				best = candidate
		if best != null and focus_score < best_score + SWITCH_MARGIN:
			best = focus
		if best == null and is_instance_valid(fallback):
			best = fallback
	var next_prompt := best.prompt if best != null else ""
	if best != focus or next_prompt != _focus_prompt:
		focus = best
		_focus_prompt = next_prompt
		focus_changed.emit(focus)


## Lower is better: the distance in pixels, minus FACING_WEIGHT times how much the player faces the candidate.
func score(candidate: Interactable) -> float:
	var offset := candidate.interaction_point(global_position) - global_position
	var facing := paperdoll.facing_vector() if paperdoll != null else Vector2.ZERO
	return offset.length() - FACING_WEIGHT * facing.dot(offset.normalized())
