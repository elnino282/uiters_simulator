class_name PingpongPointer
extends Control
## The pointer of the table-tennis screen (PD-104): the paddle is where the mouse is, with no button held, or where
## a finger is while it is down (it stays there when the finger lifts). `at` is that place on the canvas; `fresh`
## says the pointer came in or came down since it was last read, so the paddle's jump to it is not a swing.
## Emulated events (a mouse made from a touch and the other way round) are left out, as PoolPointer does.
## Mobile Web can also send unmarked mouse motion alongside every drag. While a finger holds the paddle, mouse
## events must not switch the input source or mark the swing fresh, which would reset its velocity every tick.

signal moved(at: Vector2)

const NONE := -1

## Where the paddle's pointer is (canvas pixels of this control), and whether there has been one at all.
var at := Vector2.ZERO
var known: bool = false
## The finger that holds the paddle, or NONE (a mouse needs no hold).
var finger: int = NONE
## Whether the pointer is a finger (the paddle is then drawn above it).
var touch: bool = false
## Canvas pixels the paddle sits above a finger.
var touch_lift: float = 0.0
var _fresh: bool = true
var _inside: bool = false


func _ready() -> void:
	mouse_entered.connect(func() -> void:
		_inside = true
		if finger == NONE:
			_fresh = true)
	mouse_exited.connect(func() -> void: _inside = false)


## Whether the mouse is over the area (the screen hides the arrow then).
func is_inside() -> bool:
	return _inside


## True once after the pointer came in or came down.
func take_fresh() -> bool:
	var was := _fresh
	_fresh = false
	return was


func release_finger() -> void:
	finger = NONE
	_fresh = true


func _gui_input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch:
		var press := event as InputEventScreenTouch
		if press.canceled or not press.pressed:
			if press.index == finger:
				finger = NONE
		elif finger == NONE:
			finger = press.index
			_fresh = true
			_place(press.position, true)
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == finger:
			_place(drag.position, true)
	elif event is InputEventMouseMotion and finger == NONE:
		_inside = true
		_place((event as InputEventMouseMotion).position, false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		release_finger()


func _place(point: Vector2, by_finger: bool) -> void:
	if by_finger != touch:
		_fresh = true
	touch = by_finger
	at = point - Vector2(0.0, touch_lift) if by_finger else point
	known = true
	moved.emit(at)
