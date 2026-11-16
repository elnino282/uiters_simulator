class_name PlayerProxy
extends Node2D
## A room member drawn inside a shared interior (PD-050). The replicated RemotePlayer stays under the campus NetLobby,
## which is parked while the interior is active (PD-049); this local node follows it: same interpolated position
## (already in the interior's coordinates), look, name tag and chat bubbles. Presentation only; made and freed by
## LevelPresence.

var source: RemotePlayer
var _look_json: String = ""

@onready var _sprite: Paperdoll = $Paperdoll
@onready var _overhead: OverheadLabels = $OverheadLabels


func follow(player: RemotePlayer) -> void:
	source = player
	source.said.connect(_on_said)


func _ready() -> void:
	position = source.sample(RemotePlayer.now() - RemotePlayer.INTERP_DELAY)
	_overhead.set_display_name(source.display_name)
	_apply_look()


func paperdoll() -> Paperdoll:
	return _sprite


func overhead() -> OverheadLabels:
	return _overhead


func _process(_delta: float) -> void:
	var before := position
	position = source.sample(RemotePlayer.now() - RemotePlayer.INTERP_DELAY)
	var moved := position - before
	_sprite.update_motion(moved, moved)
	if source.avatar_json != _look_json:
		_apply_look()


func _apply_look() -> void:
	_look_json = source.avatar_json
	_sprite.apply(AvatarLook.from_json(_look_json, _sprite.catalog))


func _on_said(text: String) -> void:
	_overhead.say(text)
