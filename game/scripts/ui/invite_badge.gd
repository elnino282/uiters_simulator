class_name InviteBadge
extends PanelContainer
## How many invitations wait, over whatever the player is busy with (PD-098): playing the piano, in a match, in a dialogue.
## It takes no input; the invitations are in the menu's Bạn bè tab, and on the card once the player walks again.

const FORMAT := "%d lời mời"

var count: int = 0:
	set(value):
		count = maxi(value, 0)
		($Text as Label).text = FORMAT % count
		_refresh()
## The player is busy: the HUD and the menu, which have their own badges, are out of sight.
var busy: bool = false:
	set(value):
		busy = value
		_refresh()


func _refresh() -> void:
	visible = busy and count > 0
