class_name MeetWiring
extends RefCounted
## Meeting invitations on the client (PD-085), split from the shell. The MiniCard's Rủ chơi offers the level's places
## (MeetRules ids among its play spots, the player's own spot first) and sends the invitation; an invitation that
## arrives shows on the InviteCard while the player is exploring (a notice otherwise, which cannot be answered), with
## the inviter's level when it is not the player's ("· Tòa C tầng 2"). Đồng ý answers the inviter and turns the quest
## pointer to the place (GuidanceWiring.set_meet_target) until the player gets there or GUIDE_SECONDS pass; the inviter
## reads "… đang tới" or "… chưa rảnh" (FriendsWiring's events). The place is worked out again every CHECK_SECONDS and
## on every level load (place_of): while it is in another level the pointer shows the door or stair that leads there,
## so it follows the player through doors and floors to the inviter.

const SENT_FORMAT := "Đã rủ %s · %s"
const GUIDE_TEXT := "Đi theo mũi tên tới chỗ hẹn"
const ARRIVED_TEXT := "Đã tới chỗ hẹn"
## How often the guided player's distance is checked.
const CHECK_SECONDS := 0.5

## A level's name for the invitation line ("" is the campus), set by the shell (as ChatWiring.level_name).
var level_name: Callable = func(_level: StringName) -> String: return ""

var _net: NetClient
var _card: MiniCard
var _invite: InviteCard
var _toast: Toast
## Returns the level's LevelFacade; the GameplayRoot's GuidanceWiring; whether the player is exploring in a room.
var _facade: Callable
var _guidance: Callable
var _exploring: Callable
var _player: Callable
var _channel: NetFriends
## The meeting being guided to: the inviter's peer id (0 for none) and the place. A newer one replaces it.
var _inviter: int = 0
var _spot: String = ""
var _guide_left: float = 0.0
## Counts the meetings guided to, so the checks of a replaced one stop.
var _guide_id: int = 0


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


## The node a meeting at `spot` leads to from `facade`'s level. HERE: the `inviter` when on the campus with them, their
## stand-in when in the same interior (LevelPresence), else the door towards their level. Another place: its play spot
## here (or the one standing for it inside its building, MeetRules.INSIDE), else the door out towards the campus, where
## every place is. Null when there is none yet: the inviter left, or their stand-in is not drawn yet.
static func place_of(spot: String, inviter: RemotePlayer, facade: LevelFacade) -> Node2D:
	if spot == MeetRules.HERE:
		if inviter == null or facade == null:
			return inviter
		var level := QuestObjective.CAMPUS if inviter.level_id == &"" else inviter.level_id
		if level != facade.level_id:
			return door_to(facade, level)
		if facade.presence != null:
			return facade.presence.proxy_of(inviter.peer_id)
		return inviter if facade.net_lobby != null else null
	if facade == null:
		return null
	for node in facade.play_spots:
		if node != null and _stands_for(spot, String(node.subject_id)):
			return node
	return null if facade.level_id == QuestObjective.CAMPUS else door_to(facade, QuestObjective.CAMPUS)


## The door of `facade`'s level towards `level` (LevelFacade.exit_to). On the campus only a door that leads there: an
## interior's first door is its way out, but the campus's first door is just a door.
static func door_to(facade: LevelFacade, level: StringName) -> LevelExit:
	var door := facade.exit_to(level)
	if door != null and facade.level_id == QuestObjective.CAMPUS and door.target_level != level \
			and not door.leads_to.has(level):
		return null
	return door


## Whether `node` (from place_of) is the meeting place itself rather than a door on the way there.
static func is_destination(spot: String, node: Node2D) -> bool:
	if node == null:
		return false
	if spot == MeetRules.HERE:
		return not node is LevelExit
	return node is Interactable and _stands_for(spot, String((node as Interactable).subject_id))


static func _stands_for(spot: String, subject: String) -> bool:
	return subject == spot or subject == str(MeetRules.INSIDE.get(spot, ""))


## A new level: the card offers that level's places, and a guided meeting points on from here.
func level_loaded(facade: LevelFacade) -> void:
	_card.set_meet_spots(spots_of(facade))
	if _inviter != 0:
		guide_step()


## One check of the guided meeting: points the guidance at the place as seen from the level the player is in now, and
## ends the guidance once the player stands at it. False when no meeting is guided (any more).
func guide_step() -> bool:
	if _inviter == 0:
		return false
	var guidance := _guidance.call() as GuidanceWiring
	var place := place_of(_spot, _member(_inviter), _facade.call() as LevelFacade)
	if guidance != null and guidance.meet_target() != place:
		guidance.set_meet_target(place)
	var player := _player.call() as Node2D
	if is_destination(_spot, place) and player != null \
			and player.global_position.distance_to(place.global_position) <= MeetRules.ARRIVED_DISTANCE:
		_toast.show_message(ARRIVED_TEXT)
		_stop()
		return false
	return true


func _bind() -> void:
	if _net.friends == null or _net.friends == _channel:
		return
	_channel = _net.friends
	_channel.meet_received.connect(_on_received)


func _on_received(inviter: int, display_name: String, spot: String) -> void:
	var text := MeetRules.invite_text(display_name, spot, _level_name_of(inviter) if spot == MeetRules.HERE else "")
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
	if _guidance.call() == null or place_of(spot, _member(inviter), _facade.call() as LevelFacade) == null:
		return
	_inviter = inviter
	_spot = spot
	_guide_left = MeetRules.GUIDE_SECONDS
	_guide_id += 1
	_toast.show_message(GUIDE_TEXT)
	if guide_step():
		_check_later(_guide_id)


## Until the player stands at the place (or the time is up, or a newer meeting replaced this one), check again later.
func _check(id: int) -> void:
	if id != _guide_id or not guide_step():
		return
	_guide_left -= CHECK_SECONDS
	if _guide_left <= 0.0:
		_stop()
		return
	_check_later(id)


func _check_later(id: int) -> void:
	if _net.is_inside_tree():
		_net.get_tree().create_timer(CHECK_SECONDS).timeout.connect(_check.bind(id))


func _stop() -> void:
	_inviter = 0
	_spot = ""
	var guidance := _guidance.call() as GuidanceWiring
	if guidance != null:
		guidance.set_meet_target(null)


## The room member `peer_id` as this client sees them, or null.
func _member(peer_id: int) -> RemotePlayer:
	return _net.room.players.get_node_or_null(str(peer_id)) as RemotePlayer if _net.room != null else null


## The name of the level the member `peer_id` is in when it is not this player's level, else "".
func _level_name_of(peer_id: int) -> String:
	var member := _member(peer_id)
	if member == null or member.level_id == _net.level_id:
		return ""
	return str(level_name.call(member.level_id))
