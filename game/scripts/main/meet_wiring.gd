class_name MeetWiring
extends RefCounted
## Meeting invitations on the client (PD-085), split from the shell. The MiniCard's Rủ chơi offers the level's places
## (MeetRules ids among its play spots, the player's own spot first) and sends the invitation; an invitation that
## arrives shows on the InviteCard while the player is exploring (a notice otherwise, which cannot be answered). Đồng ý
## answers the inviter and turns the quest pointer to the place (GuidanceWiring.set_meet_target) until the player
## gets there or GUIDE_SECONDS pass; the inviter reads "… đang tới" or "… chưa rảnh" (FriendsWiring's events).

const SENT_FORMAT := "Đã rủ %s · %s"
const GUIDE_TEXT := "Đi theo mũi tên tới chỗ hẹn"
const ARRIVED_TEXT := "Đã tới chỗ hẹn"
## How often the guided player's distance is checked.
const CHECK_SECONDS := 0.5

var _net: NetClient
var _card: MiniCard
var _invite: InviteCard
var _toast: Toast
## Returns the level's LevelFacade; the GameplayRoot's GuidanceWiring; whether the player is exploring in a room.
var _facade: Callable
var _guidance: Callable
var _exploring: Callable
var _player: Callable
var _guide_left: float = 0.0
var _channel: NetFriends


func _init(net: NetClient, card: MiniCard, invite: InviteCard, toast: Toast, facade: Callable, guidance: Callable,
		exploring: Callable, player: Callable) -> void:
	_net = net
	_card = card
	_invite = invite
	_toast = toast
	_facade = facade
	_guidance = guidance
	_exploring = exploring
	_player = player
	card.meet_requested.connect(func(peer_id: int, display_name: String, spot: String) -> void:
		if _net.friends != null:
			_net.friends.meet(peer_id, spot)
			_toast.show_message(SENT_FORMAT % [display_name, MeetRules.label(spot)]))
	invite.meet_answered.connect(_on_answered)
	net.room_joined.connect(func(_code: String) -> void: _bind())


## The places the MiniCard offers in this level: the player's own spot, then each play spot MeetRules knows.
static func spots_of(facade: LevelFacade) -> Array:
	var out: Array = [[MeetRules.HERE, MeetRules.label(MeetRules.HERE)]]
	if facade == null:
		return out
	for spot in facade.play_spots:
		if spot != null and MeetRules.is_spot(String(spot.subject_id)):
			out.append([String(spot.subject_id), MeetRules.label(String(spot.subject_id))])
	return out


## The node a meeting at `spot` leads to: the inviter's player for HERE, else the play spot with that id.
static func place_of(spot: String, inviter: int, facade: LevelFacade, net: NetClient) -> Node2D:
	if spot == MeetRules.HERE:
		return net.room.players.get_node_or_null(str(inviter)) as Node2D if net != null and net.room != null else null
	if facade != null:
		for node in facade.play_spots:
			if node != null and String(node.subject_id) == spot:
				return node
	return null


## A new level: the card offers that level's places.
func level_loaded(facade: LevelFacade) -> void:
	_card.set_meet_spots(spots_of(facade))


func _bind() -> void:
	if _net.friends == null or _net.friends == _channel:
		return
	_channel = _net.friends
	_channel.meet_received.connect(_on_received)


func _on_received(inviter: int, display_name: String, spot: String) -> void:
	var text := MeetRules.invite_text(display_name, spot)
	if text.is_empty():
		return
	if bool(_exploring.call()):
		_invite.offer_meet(text, inviter, spot)
	else:
		_toast.show_message(text)


func _on_answered(inviter: int, spot: String, accept: bool) -> void:
	if _net.friends != null:
		_net.friends.meet_reply(inviter, accept)
	if not accept:
		return
	var guidance := _guidance.call() as GuidanceWiring
	var place := place_of(spot, inviter, _facade.call() as LevelFacade, _net)
	if guidance == null or place == null:
		return
	guidance.set_meet_target(place)
	_toast.show_message(GUIDE_TEXT)
	_guide_left = MeetRules.GUIDE_SECONDS
	_check.call_deferred(guidance)


## Until the player stands at the place (or the time is up, or the guidance moved on), check again later.
func _check(guidance: GuidanceWiring) -> void:
	var place := guidance.meet_target()
	if place == null:
		return
	var player := _player.call() as Node2D
	if player != null and player.global_position.distance_to(place.global_position) <= MeetRules.ARRIVED_DISTANCE:
		guidance.set_meet_target(null)
		_toast.show_message(ARRIVED_TEXT)
		return
	_guide_left -= CHECK_SECONDS
	if _guide_left <= 0.0:
		guidance.set_meet_target(null)
		return
	_net.get_tree().create_timer(CHECK_SECONDS).timeout.connect(_check.bind(guidance))
