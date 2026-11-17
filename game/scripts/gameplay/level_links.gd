class_name LevelLinks
extends RefCounted
## The signal connections GameplayRoot makes to the nodes of the bound level (PD-002: split from the mediator to keep
## it small). They are undone together when another level is bound, so the cached campus can be bound again without
## doubling a connection.

## [Signal, Callable] pairs.
var _links: Array[Array] = []


func link(sig: Signal, callable: Callable) -> void:
	sig.connect(callable)
	_links.append([sig, callable])


## Disconnects everything linked so far.
func clear() -> void:
	for entry in _links:
		var sig: Signal = entry[0]
		if is_instance_valid(sig.get_object()) and sig.is_connected(entry[1]):
			sig.disconnect(entry[1])
	_links.clear()


## An overlay that opens itself (the map) holds `mode` while visible, and closes again if another overlay already
## holds the controls.
func bind_overlay(view: CanvasItem, mode: ModeController.Mode, modes: ModeController) -> void:
	link(view.visibility_changed, func() -> void:
		if not view.visible:
			modes.release(mode)
		elif not modes.request(mode):
			view.hide())


## A view that says when it opens and closes (the sign viewer) holds `mode` in between.
static func hold_while_open(opened: Signal, closed: Signal, mode: ModeController.Mode, modes: ModeController) -> void:
	opened.connect(func() -> void: modes.request(mode))
	closed.connect(modes.release.bind(mode))
