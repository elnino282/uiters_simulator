class_name TipWiring
extends RefCounted
## Tips at the moment they are of use (PX-10), split from the shell: the card of another player who has stood near for a
## few seconds, Đi nhanh on a long walk, and the room chat when someone comes in. Sitting, greeting and tables need none:
## the [E] prompt says it there. Each shows at most once on this device (LocalSettings), never when the player already
## did it by themselves, at most one a minute, only while exploring with the student card, and none with Cài đặt › Gợi ý off.

const CARD := &"card"
const TRAVEL := &"travel"
const CHAT := &"chat"
const SECTION := "tips"
## Tip → [its line, the line on a touch screen] (%s: the other player's name).
const LINES := {
	CARD: ["Bấm vào %s để xem thẻ", "Chạm vào %s để xem thẻ"],
	TRAVEL: ["Đi xa? Nhấn M rồi Đi nhanh", "Đi xa? Menu › Bản đồ có Đi nhanh"],
	CHAT: ["Có người vào phòng: nhấn T để chào", "Có người vào phòng: mở khung chat để chào"],
}
const GAP_SECONDS := 60.0
const NEAR := 48.0
const NEAR_SECONDS := 3.0
const WALK_SECONDS := 15.0
## Standing still this long ends a walk.
const REST_SECONDS := 1.5

var _settings_path: String
var _toast: Toast
## () → [peer, world position] of the members here (PlayerPicker.candidates).
var _members: Callable
var _player: Callable
## () → bool: the player explores and has the student card.
var _free: Callable
## () → bool: the map has Đi nhanh rows and this level is large enough to walk far in.
var _can_travel: Callable
var _name_of: Callable
var _known: Dictionary[StringName, bool] = {}
var _since_tip: float = GAP_SECONDS
var _near_peer: int = 0
var _near_for: float = 0.0
var _walked: float = 0.0
var _rested: float = 0.0
var _count: int = 0


## `asks`: members, player, free, can_travel, name_of (the callables above).
func _init(settings_path: String, toast: Toast, asks: Dictionary) -> void:
	_settings_path = settings_path
	_toast = toast
	_members = asks.members
	_player = asks.player
	_free = asks.free
	_can_travel = asks.can_travel
	_name_of = asks.name_of
	var settings := LocalSettings.new(settings_path)
	for tip: StringName in LINES:
		_known[tip] = bool(settings.value(SECTION, String(tip), false))


## The player did what the tip would say: it is never needed.
func learned(tip: StringName) -> void:
	if not _known[tip]:
		_known[tip] = true
		LocalSettings.new(_settings_path).set_value(SECTION, String(tip), true)


func is_known(tip: StringName) -> bool:
	return _known[tip]


## The room's member count changed: more than before means someone came in (the count sent with the join does not).
func count_changed(count: int) -> void:
	var came := _count > 0 and count > _count
	_count = count
	if came:
		_offer(CHAT)


func left_room() -> void:
	_count = 0


func advance(delta: float) -> void:
	_since_tip += delta
	var player := _player.call() as Player
	if player == null or not _free.call():
		_near_for = 0.0
		_walked = 0.0
		return
	if not _known[CARD]:
		_watch_near(player, delta)
	if not _known[TRAVEL]:
		_watch_walk(player, delta)


func _watch_near(player: Player, delta: float) -> void:
	var nearest := 0
	var best := NEAR
	for entry: Array in _members.call():
		var distance := (entry[1] as Vector2).distance_to(player.global_position)
		if distance <= best:
			best = distance
			nearest = int(entry[0])
	_near_for = _near_for + delta if nearest != 0 and nearest == _near_peer else 0.0
	_near_peer = nearest
	if _near_for >= NEAR_SECONDS:
		_offer(CARD, _name_of.call(nearest))


func _watch_walk(player: Player, delta: float) -> void:
	if player.velocity.is_zero_approx():
		_rested += delta
		if _rested >= REST_SECONDS:
			_walked = 0.0
		return
	_rested = 0.0
	_walked += delta
	if _walked >= WALK_SECONDS and _can_travel.call():
		_offer(TRAVEL)


func _offer(tip: StringName, about: String = "") -> void:
	if _known[tip] or _since_tip < GAP_SECONDS or not _free.call():
		return
	var settings := LocalSettings.new(_settings_path)
	if not SettingsPage.shows_tips(settings):
		return
	var line: String = LINES[tip][1 if TouchSettings.is_enabled(settings) else 0]
	_toast.show_message(line % about if line.contains("%s") else line)
	_since_tip = 0.0
	learned(tip)
