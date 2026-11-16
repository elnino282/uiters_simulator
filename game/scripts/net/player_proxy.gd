class_name PlayerProxy
extends Node2D
## A room member drawn inside a shared interior (PD-050). The replicated RemotePlayer stays under the campus NetLobby,
## which is parked while the interior is active (PD-049); this local node follows it: same interpolated position
## (already in the interior's coordinates), look, name tag and chat bubbles. Presentation only; made and freed by
## LevelPresence. A member who plays the piano (RemotePlayer.playing_piano, G7) sits facing the piano with a note
## bobbing over its head.

const INK := Color("222034")
const NOTE := Color("e5ac69")
## Seconds per bob of the note.
const BOB_SECONDS := 0.4

var source: RemotePlayer
var _bob: float = 0.0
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


func _process(delta: float) -> void:
	var before := position
	position = source.sample(RemotePlayer.now() - RemotePlayer.INTERP_DELAY)
	var moved := position - before
	if source.playing_piano:
		_sprite.set_facing(&"up")
		_bob += delta
		queue_redraw()
	else:
		_sprite.update_motion(moved, moved)
	if _sprite.sitting != source.playing_piano:
		_sprite.sitting = source.playing_piano
		queue_redraw()
	if source.avatar_json != _look_json:
		_apply_look()


## A small eighth note beside the head while the member plays.
func _draw() -> void:
	if source == null or not source.playing_piano:
		return
	var at := Vector2(8, -30 - (2 if fmod(_bob, BOB_SECONDS * 2.0) < BOB_SECONDS else 0))
	for block: Array in [[Rect2(2, 0, 2, 7), INK], [Rect2(4, 0, 3, 2), INK], [Rect2(0, 5, 4, 3), INK], [Rect2(1, 6, 2, 1), NOTE]]:
		draw_rect(Rect2(at + (block[0] as Rect2).position, (block[0] as Rect2).size), block[1])


func _apply_look() -> void:
	_look_json = source.avatar_json
	_sprite.apply(AvatarLook.from_json(_look_json, _sprite.catalog))


func _on_said(text: String) -> void:
	_overhead.say(text)
