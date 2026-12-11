class_name PlayerProxy
extends Node2D
## A room member drawn inside a shared interior (PD-050). The replicated RemotePlayer stays under the campus NetLobby,
## which is parked while the interior is active (PD-049); this local node follows it: same interpolated position
## (already in the interior's coordinates), look, name tag and chat bubbles. Presentation only; made and freed by
## LevelPresence. A member who plays the piano (RemotePlayer.playing_piano, G7) sits facing the piano with a note
## bobbing over its head and "Đang đàn" for a title (PD-094); a member seated in the classroom (RemotePlayer.seated,
## PD-067) sits facing the board.

const INK := Color("222034")
const NOTE := Color("e5ac69")
## Seconds per bob of the note.
const BOB_SECONDS := 0.4
## The name tag's height when standing (player_proxy.tscn); a seated member's tag rises with the seat lift.
const OVERHEAD_Y := -24.0
const PLAYING_TITLE := "Đang đàn"

var source: RemotePlayer
var _bob: float = 0.0
var _look_json: String = ""
var _hand: int = 0
var _walk := RemotePlayer.WalkHold.new()

@onready var _sprite: Paperdoll = $Paperdoll
@onready var _overhead: OverheadLabels = $OverheadLabels


func follow(player: RemotePlayer) -> void:
	source = player
	source.said.connect(_on_said)
	source.clapped.connect(_on_clapped)


func _ready() -> void:
	position = source.sample(RemotePlayer.now() - RemotePlayer.INTERP_DELAY)
	_overhead.set_display_name(source.display_name)
	_overhead.set_title(_title())
	_overhead.set_year(source.year)
	_apply_look()


func paperdoll() -> Paperdoll:
	return _sprite


func overhead() -> OverheadLabels:
	return _overhead


func _process(delta: float) -> void:
	if not is_instance_valid(source):
		return  # the member left while the level was stopped (PERF-02); LevelPresence frees this proxy
	var before := position
	position = source.sample(RemotePlayer.now() - RemotePlayer.INTERP_DELAY)
	var step := _walk.step(position - before, delta)
	var sits := source.playing_piano or source.seated
	if sits:
		_sprite.set_facing(&"up")
	else:
		_sprite.update_motion(step, step / maxf(delta, 0.001))
	if source.playing_piano:
		_bob += delta
		queue_redraw()
	if _sprite.sitting != sits:
		_sprite.sitting = sits
		_place_on_seat()
		queue_redraw()
	if source.avatar_json != _look_json:
		_apply_look()
	if _title() != _overhead.title():
		_overhead.set_title(_title())
	if source.year != _overhead.year():
		_overhead.set_year(source.year)
	if source.hand != _hand:
		_hand = source.hand
		_sprite.raising_hand = _hand > 0
		_place_on_seat()
		queue_redraw()


func _title() -> String:
	return PLAYING_TITLE if source.playing_piano else ""


## A seated member sits on the chair (lifted SIT_RAISE) and stands up beside it to raise a hand (the raise pose is a
## standing one); the name tag stays the same distance above the head.
func _place_on_seat() -> void:
	var lift := ClassroomPlaces.SIT_RAISE if source.seated and _hand <= 0 else 0
	_sprite.position.y = -lift
	_overhead.position.y = OVERHEAD_Y - lift


## A small eighth note beside the head while the member plays the piano; a raised hand in the classroom's round 2.
func _draw() -> void:
	if source != null and source.hand > 0:
		ClassroomCrowd.draw_hand(self, ClassroomCrowd.HAND_AT, source.hand == 2)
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


func _on_clapped() -> void:
	_overhead.clap()
	_sprite.clap(OverheadLabels.CLAP_SECONDS)
