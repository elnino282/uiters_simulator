class_name MeetWiring
extends RefCounted
## Meeting invitations on the client (PD-085, PD-098), split from the shell. The MiniCard's Rủ gặp offers the level's
## places (MeetRules ids among its play spots, the player's own spot first) and sends the invitation; the server says
## what became of it, to both players (_on_state). Invitations wait in the MeetInbox, with the basketball ones
## (receive_match): the InviteCard shows them one after another while the player is exploring, the Bạn bè tab lists
## them all, and a badge on the menu, or over whatever else the player is busy with, says so (waiting_changed).
## Once the server took the player's yes, the quest pointer turns to the place (GuidanceWiring.set_meet_target) and the
## card says where it leads, until the player gets there, cancels, GUIDE_SECONDS pass or the inviter leaves. The place
## is worked out again every CHECK_SECONDS and on every level load (place_of): while it is in another level the pointer
## shows the door or stair that leads there. At the place the card says what the two can do there.

## How many invitations wait for an answer.
signal waiting_changed(count: int)
## Đồng ý on a private sports invitation, including one from a different campus room.
signal private_match_requested(code: String)
signal private_match_declined(code: String)
## Đồng ý on a basketball invitation, or Vào trận at the court.
signal versus_requested(court: StringName, mode: StringName)

const SENT_FORMAT := "Đã rủ %s · %s"
const GUIDE_TEXT := "Đi theo mũi tên"
const SEARCHING_TEXT := "Đang cập nhật đường…"
const ARRIVED_TEXT := "Đã tới chỗ hẹn"
const TIMEOUT_TEXT := "Đã dừng chỉ đường"
const LISTEN_FORMAT := "Đã tới · Nghe %s đàn nhé"
const WAIT_FORMAT := "Đã tới · %s chưa có ở đây"
const PLAY_TEXT := "Đã tới sân bóng rổ"
const PLAY := "Vào trận"
const PLAY_MODE := &"friend_1v1"
const GONE_TEXT := "Lời rủ này không còn hiệu lực"
## What the inviter reads, and the invited player, when an invitation's state changes.
const SENT_STATES := {
	MeetRules.State.ACCEPTED: "%s đang tới chỗ hẹn",
	MeetRules.State.DECLINED: "%s chưa rảnh lúc này",
	MeetRules.State.EXPIRED: "%s chưa trả lời · lời rủ hết hạn",
	MeetRules.State.LEFT: "%s đã rời phòng · lời rủ đã hủy",
	MeetRules.State.STOPPED: "%s không tới nữa",
	MeetRules.State.ARRIVED: "%s đã tới chỗ hẹn",
}
const RECEIVED_STATES := {
	MeetRules.State.EXPIRED: "Lời rủ của %s đã hết hạn",
	MeetRules.State.LEFT: "%s đã rời phòng · lời rủ đã hủy",
}
## The status of a sent invitation in the list.
const STATUS_SENDING := "Đang gửi…"
const STATUS_WAITING := "Đã gửi · chờ trả lời"
const STATUS_COMING := "Đang tới"
## How often the guided player's distance, and the invitations' time, are checked.
const CHECK_SECONDS := 0.5

## A level's name ("" is the campus), set by the shell (as ChatWiring.level_name).
var level_name: Callable = func(_level: StringName) -> String: return ""
## Closes the menu, for an answer given in the Bạn bè tab (the shell sets it).
var close_menu: Callable = func() -> void: pass
var inbox := MeetInbox.new()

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
var _page: FriendsPage
## The meeting being guided to: its id (0 for none), the inviter and the place. A newer one replaces it.
var _guide_id: int = 0
var _inviter: int = 0
var _inviter_name: String = ""
var _spot: String = ""
var _guide_left: float = 0.0
## The place is not known at the moment (the inviter just changed floor).
var _searching: bool = false
## What the card says at the place ("" for nothing) and the court Vào trận opens (&"" for none).
var _arrived_text: String = ""
var _arrived_court: StringName = &""
var _checking: bool = false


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
			inbox.send(peer_id, display_name, spot)
			_net.friends.meet(peer_id, spot))
	invite.answered.connect(answer)
	invite.folded.connect(inbox.fold)
	invite.guide_cancelled.connect(cancel_guide)
	invite.arrival_closed.connect(_on_arrival_closed)
	inbox.changed.connect(_on_inbox_changed)
	net.room_joined.connect(func(_code: String) -> void:
		_reset()
		_bind())
	net.disconnected.connect(_reset)


## The Bạn bè tab lists the invitations and answers them.
func bind_page(page: FriendsPage) -> void:
	_page = page
	page.invite_answered.connect(func(id: int, accept: bool) -> void:
		if accept:
			close_menu.call()
		answer.call_deferred(id, accept))


## The places the MiniCard offers in this level: the player's own spot, then each play spot that is one of MeetRules'
## places (or stands for one inside its building).
static func spots_of(facade: LevelFacade) -> Array:
	var out: Array = [[MeetRules.HERE, MeetRules.label(MeetRules.HERE)]]
	if facade == null:
		return out
	for node in facade.play_spots:
		var spot := MeetRules.spot_of(String(node.subject_id)) if node != null else ""
		if not spot.is_empty():
			out.append([spot, MeetRules.label(spot)])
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
		if node != null and MeetRules.spot_of(String(node.subject_id)) == spot:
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


## Whether `node` (from place_of) is the meeting place itself rather than a door on the way there. A place inside a
## building is in there, not at the building's door; a place that is a whole level (MeetRules.LEVEL) has no such node.
static func is_destination(spot: String, node: Node2D) -> bool:
	if node == null or MeetRules.level_of(spot) != &"":
		return false
	if spot == MeetRules.HERE:
		return not node is LevelExit
	return node is Interactable and String((node as Interactable).subject_id) == str(MeetRules.INSIDE.get(spot, spot))


## A new level: the card offers that level's places, and a guided meeting points on from here.
func level_loaded(facade: LevelFacade) -> void:
	_card.set_meet_spots(spots_of(facade))
	if is_guiding():
		guide_step()


func is_guiding() -> bool:
	return _guide_id != 0


## Shows on the card what comes first: an invitation, what to do at the place reached, where the player is led; nothing
## while the player is busy (the shell calls this whenever that changes).
func refresh() -> void:
	var next := inbox.next_card()
	if not bool(_exploring.call()):
		_invite.dismiss()
	elif next != null:
		_invite.show_invite(next.id, text_of(next))
	elif not _arrived_text.is_empty():
		_invite.show_arrived(_arrived_text, PLAY if not _arrived_court.is_empty() else "")
	elif is_guiding():
		_invite.show_guide(_place_text(_inviter, _inviter_name, _spot), SEARCHING_TEXT if _searching else GUIDE_TEXT)
	else:
		_invite.dismiss()


## An invitation's lines: who asks, and where.
func text_of(invite: MeetInbox.Invite) -> String:
	if invite.is_match():
		return invite.text
	return MeetRules.INVITE_FORMAT % [invite.name, _place_text(invite.peer, invite.name, invite.spot)]


## The rows of the Bạn bè tab's Lời mời đang chờ: those to answer, then those sent with their status.
func rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for invite in inbox.waiting():
		out.append({"id": invite.id, "text": text_of(invite), "status": ""})
	for invite in inbox.sent():
		out.append({"id": invite.id, "text": SENT_FORMAT % [invite.name, MeetRules.label(invite.spot)],
				"status": STATUS_SENDING if invite.sending else (STATUS_COMING if invite.accepted else STATUS_WAITING)})
	return out


## An invitation into a basketball lobby (PD-083).
func receive_match(from: int, text: String, court: StringName, mode: StringName) -> void:
	inbox.receive_match(from, text, court, mode, MeetRules.WAIT_SECONDS)


## The player answers invitation `id`.
func answer(id: int, accept: bool) -> void:
	var invite := inbox.take(id)
	if invite == null:
		_toast.show_message(GONE_TEXT)
	elif not invite.match_code.is_empty():
		if accept:
			private_match_requested.emit(invite.match_code)
		else:
			private_match_declined.emit(invite.match_code)
	elif invite.is_match():
		if accept:
			versus_requested.emit(invite.court, invite.mode)
	elif _net.friends != null:
		_net.friends.meet_answer(id, MeetRules.Answer.YES if accept else MeetRules.Answer.NO)


## Hủy chỉ đường: the inviter is told the player is not coming.
func cancel_guide() -> void:
	_tell_server(MeetRules.Answer.STOP)
	_stop()


## One check of the guided meeting: points the guidance at the place as seen from the level the player is in now, and
## ends the guidance once the player stands at it. False when no meeting is guided (any more).
func guide_step() -> bool:
	if not is_guiding():
		return false
	var guidance := _guidance.call() as GuidanceWiring
	var facade := _facade.call() as LevelFacade
	var inside := facade != null and facade.level_id != &"" and facade.level_id == MeetRules.level_of(_spot)
	var place: Node2D = null if inside else place_of(_spot, _member(_inviter), facade)
	if guidance != null and guidance.meet_target() != place:
		guidance.set_meet_target(place)
	_searching = place == null
	var player := _player.call() as Node2D
	if inside or is_destination(_spot, place) and player != null \
			and player.global_position.distance_to(place.global_position) <= MeetRules.ARRIVED_DISTANCE:
		_arrive(place)
		return false
	refresh()
	return true


func _bind() -> void:
	if _net.friends == null or _net.friends == _channel:
		return
	_channel = _net.friends
	_channel.meet_changed.connect(_on_state)


## The server's word on an invitation.
func _on_state(data: Dictionary) -> void:
	var id := int(data.get("id", 0))
	var mine := bool(data.get("mine", false))
	var peer := int(data.get("peer", 0))
	var display_name := str(data.get("name", ""))
	var spot := str(data.get("spot", ""))
	var left := float(data.get("left", 0.0))
	var state := int(data.get("state", -1))
	match state:
		MeetRules.State.WAITING:
			if mine:
				inbox.confirm(id, peer, display_name, spot, left)
				_toast.show_message(SENT_FORMAT % [display_name, MeetRules.label(spot)])
			elif MeetRules.is_spot(spot):
				inbox.receive(id, peer, display_name, spot, left)
			return
		MeetRules.State.REFUSED:
			inbox.refuse(peer, spot)
			_toast.show_message(FriendRules.refusal_text(int(data.get("reason", 0))))
			return
		MeetRules.State.GONE:
			inbox.take(id)
			_toast.show_message(GONE_TEXT)
			return
		MeetRules.State.ACCEPTED:
			if mine:
				inbox.accept_sent(id, left)
			else:
				inbox.take(id)
				_start_guide(id, peer, display_name, spot)
		_:
			inbox.take(id)
			if state == MeetRules.State.REVOKED and id == 0:
				inbox.revoke_match(peer)
			elif not mine and id == _guide_id:
				_stop()
				if state == MeetRules.State.REVOKED:
					_toast.show_message(GONE_TEXT)
	var format: String = (SENT_STATES if mine else RECEIVED_STATES).get(state, "")
	if not format.is_empty():
		_toast.show_message(format % display_name)


func _on_inbox_changed() -> void:
	waiting_changed.emit(inbox.waiting().size())
	if _page != null:
		_page.show_invites(rows())
	refresh()
	_check_later()


func _start_guide(id: int, inviter: int, display_name: String, spot: String) -> void:
	_guide_id = id
	_inviter = inviter
	_inviter_name = display_name
	_spot = spot
	_guide_left = MeetRules.GUIDE_SECONDS
	_arrived_text = ""
	_arrived_court = &""
	if guide_step():
		_check_later()


## The player stands at the place: the inviter is told, and the card says what the two can do there.
func _arrive(place: Node2D) -> void:
	_tell_server(MeetRules.Answer.ARRIVED)
	var inviter := _member(_inviter)
	match _spot:
		MeetRules.PIANO:
			var here := inviter != null and inviter.level_id == _net.level_id
			_arrived_text = (LISTEN_FORMAT if here else WAIT_FORMAT) % _inviter_name
		MeetRules.BASKETBALL:
			_arrived_text = PLAY_TEXT
			_arrived_court = (place as MinigameEntry).court_id if place is MinigameEntry else &""
		_:
			_toast.show_message(ARRIVED_TEXT)
	_stop()


func _on_arrival_closed(act: bool) -> void:
	var court := _arrived_court
	_arrived_text = ""
	_arrived_court = &""
	if act and not court.is_empty():
		versus_requested.emit(court, PLAY_MODE)
	refresh()


## Checks the invitations' time and the guided player again later, while there is either.
func _check_later() -> void:
	if _checking or (inbox.is_empty() and not is_guiding()) or not _net.is_inside_tree():
		return
	_checking = true
	_net.get_tree().create_timer(CHECK_SECONDS).timeout.connect(_check)


func _check() -> void:
	_checking = false
	inbox.tick()
	if guide_step():
		_guide_left -= CHECK_SECONDS
		if _guide_left <= 0.0:
			_toast.show_message(TIMEOUT_TEXT)
			cancel_guide()
	_check_later()


func _tell_server(how: MeetRules.Answer) -> void:
	if is_guiding() and _net.friends != null:
		_net.friends.meet_answer(_guide_id, how)


func _stop() -> void:
	_guide_id = 0
	_inviter = 0
	_spot = ""
	_searching = false
	var guidance := _guidance.call() as GuidanceWiring
	if guidance != null:
		guidance.set_meet_target(null)
	refresh()


## Another room, or none: nothing of the one before still stands.
func _reset() -> void:
	_arrived_text = ""
	_arrived_court = &""
	inbox.clear()
	_stop()


## The room member `peer_id` as this client sees them, or null.
func _member(peer_id: int) -> RemotePlayer:
	return _net.room.players.get_node_or_null(str(peer_id)) as RemotePlayer if _net.room != null else null


func _place_text(peer_id: int, display_name: String, spot: String) -> String:
	var member := _member(peer_id)
	var elsewhere := member != null and member.level_id != _net.level_id
	return MeetRules.place_text(spot, display_name, str(level_name.call(member.level_id)) if elsewhere else "")
