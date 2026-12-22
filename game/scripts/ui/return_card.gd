class_name ReturnCard
extends InviteCard
## The card a returning player finds once a day (PX-46, ReturnWiring): what they played last, today's challenges, the
## event running; Chơi tiếp leads back to that game. Like the InviteCard it is not modal: it goes by itself after
## SHOW_SECONDS, or with any key once there was time to see it (the first key is often the walk to the gate).

const SHOW_SECONDS := 6.0
const KEY_SECONDS := 1.0


func _init() -> void:
	seconds = SHOW_SECONDS


## A card that waits for its answer (a friend's link came too late, PX-26): as long as an invitation, whatever key is
## pressed.
func show_waiting(message: String, action: String) -> void:
	dismiss()
	seconds = SECONDS
	show_arrived(message, action)


func dismiss() -> void:
	super()
	seconds = SHOW_SECONDS


func _input(event: InputEvent) -> void:
	if visible and seconds == SHOW_SECONDS and event is InputEventKey and event.is_pressed() and not event.is_echo() \
			and (1.0 - time_left()) * seconds >= KEY_SECONDS:
		dismiss()
