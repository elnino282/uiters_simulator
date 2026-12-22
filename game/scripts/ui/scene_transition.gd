class_name SceneTransition
extends Control
## Opaque `#222034` stepped pixel shutter curtain for level transitions (PD-091, UI_STYLE.md §1: no extra alpha).

signal midpoint_reached
signal transition_finished

enum Phase { IDLE, CLOSING, HOLDING, OPENING }

const STEPS := 5
const STEP_SECONDS := 0.036

var _phase: Phase = Phase.IDLE
var _elapsed: float = 0.0
var _step: int = 0
var _on_midpoint: Callable = Callable()
var _on_done: Callable = Callable()

@onready var _top: ColorRect = $TopCurtain
@onready var _bottom: ColorRect = $BottomCurtain


func _ready() -> void:
	hide()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_set_coverage(0)


func is_playing() -> bool:
	return _phase != Phase.IDLE


## How much of the screen the shutters cover now: 0 (open) to STEPS (closed).
func coverage_step() -> int:
	return _step


## Closes the shutters in STEPS discrete increments, invokes `on_midpoint`, stays closed until the new level has been
## drawn once, then opens back out. Returns false when a transition is already active.
func play(on_midpoint: Callable, on_done: Callable = Callable()) -> bool:
	if _phase != Phase.IDLE:
		return false
	_on_midpoint = on_midpoint
	_on_done = on_done
	_phase = Phase.CLOSING
	_elapsed = 0.0
	_step = 1
	mouse_filter = Control.MOUSE_FILTER_STOP
	show()
	_set_coverage(_step)
	return true


func _process(delta: float) -> void:
	advance(delta)


## One drawn frame of the transition. It moves by one step at most, however long the frame took: loading a level can
## take several hundred milliseconds, and counting them would open the shutters in one jump.
func advance(delta: float) -> void:
	delta = minf(delta, STEP_SECONDS)
	match _phase:
		Phase.IDLE:
			return
		Phase.HOLDING:
			_phase = Phase.OPENING
			_elapsed = 0.0
			_step = STEPS - 1
			_set_coverage(_step)
			return
		Phase.CLOSING:
			_elapsed += delta
			if _elapsed < STEP_SECONDS:
				return
			_elapsed -= STEP_SECONDS
			_step += 1
			if _step < STEPS:
				_set_coverage(_step)
				return
			_set_coverage(_step)
			_phase = Phase.HOLDING
			if _on_midpoint.is_valid():
				_on_midpoint.call()
			midpoint_reached.emit()
		Phase.OPENING:
			_elapsed += delta
			if _elapsed < STEP_SECONDS:
				return
			_elapsed -= STEP_SECONDS
			_step -= 1
			if _step > 0:
				_set_coverage(_step)
				return
			_finish()


func _finish() -> void:
	_phase = Phase.IDLE
	_step = 0
	_set_coverage(_step)
	hide()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var done := _on_done
	_on_midpoint = Callable()
	_on_done = Callable()
	if done.is_valid():
		done.call()
	transition_finished.emit()


func _set_coverage(step: int) -> void:
	if _top == null or _bottom == null:
		return
	var area := size if size != Vector2.ZERO else Vector2(640.0, 360.0)
	var half := ceili(area.y * 0.5)
	var h := int(round(float(half) * float(step) / float(STEPS)))
	if step >= STEPS:
		h = half
	_top.position = Vector2.ZERO
	_top.size = Vector2(area.x, h)
	_bottom.position = Vector2(0.0, area.y - h)
	_bottom.size = Vector2(area.x, h)
