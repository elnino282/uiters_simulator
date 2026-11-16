class_name ModeController
extends RefCounted
## One gameplay mode at a time (PD-033). Overlays ask for a mode before they take the controls and give it back
## when they close; only EXPLORE lets the player move and interact. Pause stays outside: it pauses the tree
## over any mode. Owned by GameplayRoot, which applies each change to the player, detector, map and HUD.

## MINIGAME (PD-044, G6): a minigame screen holds the controls; the player stands still on the campus.
enum Mode { EXPLORE, DIALOGUE, MAP, PHOTO, MENU, MINIGAME }

signal mode_changed(mode: Mode)

var _mode: Mode = Mode.EXPLORE


func current() -> Mode:
	return _mode


func is_exploring() -> bool:
	return _mode == Mode.EXPLORE


## Enters `mode` from EXPLORE. Returns true if `mode` is now current (asking twice is fine), false if another
## overlay holds the controls.
func request(mode: Mode) -> bool:
	if mode == _mode:
		return true
	if _mode != Mode.EXPLORE or mode == Mode.EXPLORE:
		return false
	_mode = mode
	mode_changed.emit(_mode)
	return true


## Returns to EXPLORE if `mode` is current; a stale release from another overlay is ignored.
func release(mode: Mode) -> void:
	if mode != _mode or mode == Mode.EXPLORE:
		return
	_mode = Mode.EXPLORE
	mode_changed.emit(_mode)
