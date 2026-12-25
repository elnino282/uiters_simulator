class_name MatchCoach
extends PanelContainer
## The hints of a player's first match (PX-09): one short line at a time over the match, gone as soon as the player did
## what it says. It reads nothing but the steps it is given and takes no input.

## Every step was done.
signal learned

## The line stands this far above the bottom edge.
const BOTTOM := 40.0
## Below the players' feet in a side-view game (`low`), where the key strip gives way to it.
const BOTTOM_LOW := 2.0
## A step done at once still stays this long, to be read.
const LEAST_SECONDS := 1.2
## In a side-view game a line not acted on goes after this long (its screen stops the clock while paused); the hints then
## come again in the next match.
const MOST_SECONDS := 8.0

## In a side-view game, whose players stand where the line would be: it goes under their feet. Set before begin().
var low: bool = false

var _steps: Array = []
var _touch: bool = false
var _shown_for: float = 0.0
var _done: bool = false
## A line went without its step done.
var _missed: bool = false
var _label := Label.new()


func _init() -> void:
	name = "Coach"
	theme_type_variation = &"OnlinePanel"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)


## `steps`: [the line, the line on a touch screen, () -> bool: the player did it] each, in order.
func begin(steps: Array, touch: bool) -> void:
	_steps = steps.duplicate()
	_touch = touch
	_missed = false
	_show_step()


## The line on show, "" when all are done.
func line() -> String:
	return _label.text if visible else ""


func _physics_process(delta: float) -> void:
	if _steps.is_empty():
		return
	_shown_for += delta
	_done = _done or (_steps[0][2] as Callable).call()
	var late := low and not _done and _shown_for >= MOST_SECONDS
	if late or (_done and _shown_for >= LEAST_SECONDS):
		_missed = _missed or late
		_steps.pop_front()
		_show_step()
		if _steps.is_empty() and not _missed:
			learned.emit()


func _show_step() -> void:
	visible = not _steps.is_empty()
	_shown_for = 0.0
	_done = false
	if visible:
		_label.text = _steps[0][1 if _touch else 0]
		reset_size()
		var area := get_parent_area_size()
		position = Vector2((area.x - size.x) / 2.0, area.y - (BOTTOM_LOW if low else BOTTOM) - size.y).round()


## A step done by pressing one of these InputMap actions (the touch buttons press them too).
static func pressed(actions: Array[StringName]) -> Callable:
	return func() -> bool: return actions.any(func(action: StringName) -> bool: return Input.is_action_pressed(action))
