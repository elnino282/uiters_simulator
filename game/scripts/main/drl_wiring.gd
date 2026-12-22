class_name DrlWiring
extends RefCounted
## Điểm rèn luyện in the shell (G12a, PD-075): keeps the last state the server sent (NetClient.drl_received) for the
## screens that show it, and says what was just gained and why in a notice ("+3 ĐRL · điểm danh"). The client never
## adds points itself.

## A new state arrived.
signal changed
## Items came with a milestone (G12b): {items: Array[String], badge (the new year's, 0 when no year starts),
## milestone (its ĐRL), graduated}.
signal reward_received(reward: Dictionary)

const GAINED_FORMAT := "+%d ĐRL · %s"
## The first ĐRL an account gets says what the letters stand for.
const FIRST_GAINED_FORMAT := "+%d điểm rèn luyện (ĐRL) · %s"
## Items given on entering a room (the Năm 1 gear, milestones passed while away) are told in a notice, not a box.
const QUIET_FORMAT := "Nhận %d món mới · xem trong Tủ đồ"
const MILESTONES: DrlMilestoneList = preload("res://data/progression/drl_milestones.tres")

## ServerDrl.state, or empty outside a room.
var state: Dictionary = {}
var _toast: Toast


func _init(net: NetClient, toast: Toast) -> void:
	_toast = toast
	net.drl_received.connect(_on_received)


func drl() -> int:
	return int(state.get("drl", 0))


## The year badge (1 to 4, 5 once graduated); 0 before the first state.
func badge() -> int:
	return int(state.get("badge", 0))


## Leaving the room.
func clear() -> void:
	state = {}
	changed.emit()


func _on_received(received: Dictionary) -> void:
	state = received
	var gained := int(received.get("gained", 0))
	if gained > 0:
		var first_ever := int(received.get("drl", 0)) == gained
		_toast.show_message((FIRST_GAINED_FORMAT if first_ever else GAINED_FORMAT)
				% [gained, DrlRules.reason_text(received.get("reasons", []))])
	var items: Array = received.get("items", [])
	if not items.is_empty() and bool(received.get("first", false)):
		_toast.show_message(QUIET_FORMAT % items.size())
	elif not items.is_empty():
		var reached := MILESTONES.reached(int(received.get("drl", 0)))
		var year_starts := bool(received.get("year_up", false)) or bool(received.get("just_graduated", false))
		reward_received.emit({"items": items, "badge": int(received.get("badge", 0)) if year_starts else 0,
				"milestone": reached.back().drl if not reached.is_empty() else 0,
				"graduated": bool(received.get("just_graduated", false))})
	changed.emit()
