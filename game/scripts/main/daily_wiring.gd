class_name DailyWiring
extends RefCounted
## The daily challenges in the shell (PD-070): the server's list (NetClient.daily_received) goes to the quest card,
## which shows it once the quests are done; finishing the last one says so in a notice; `title` is what the player's
## own name tag carries (the shell sets it, as the room sees it on the player's node).

## The title or the list changed.
signal changed

const DONE_FORMAT := "Xong thử thách hôm nay · danh hiệu %s"

var title: String = ""
## The seasonal event the server runs today ("" for none, G12e): the level shows its decor.
var event: StringName = &""
## That event's name and last day ("31/12"), "" for none.
var event_name: String = ""
var event_until: String = ""
## The Vietnam day of the list; 0 before the first one of a room.
var day: int = 0
## The player's last game when the list was sent ({game, score}; ServerDaily), {} for none.
var last: Dictionary = {}
## Today's challenges as the server sent them ({text, progress, target, done}); empty outside a room.
var challenges: Array = []
var _card: QuestHud
var _toast: Toast
## How many challenges were done at the last list; -1 before the first list of a room.
var _done: int = -1


func _init(net: NetClient, card: QuestHud, toast: Toast) -> void:
	_card = card
	_toast = toast
	net.daily_received.connect(_on_received)


## Leaving the room: no list and no title until the next room sends them.
func clear() -> void:
	title = ""
	event = &""
	event_name = ""
	event_until = ""
	day = 0
	last = {}
	challenges = []
	_done = -1
	_card.show_daily([])
	changed.emit()


func _on_received(state: Dictionary) -> void:
	var done := int(state.get("done", 0))
	var total := int(state.get("total", 0))
	title = str(state.get("title", ""))
	event = StringName(str(state.get("event", "")))
	event_name = str(state.get("event_name", ""))
	event_until = str(state.get("event_until", ""))
	day = int(state.get("day", 0))
	last = state.get("last", {})
	challenges = state.get("challenges", [])
	_card.show_daily(challenges)
	if _done >= 0 and _done < total and done == total and total > 0:
		_toast.show_message(DONE_FORMAT % title)
	_done = done
	changed.emit()
