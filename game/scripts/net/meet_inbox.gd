class_name MeetInbox
extends RefCounted
## The invitations of this session (PD-098): those waiting for the player's answer (to meet somewhere, or into a
## basketball match) and those the player sent. They wait side by side until they are answered or lapse, whatever the
## player is doing; nothing is saved. Pure state: MeetWiring fills it from the server and shows it.

signal changed

## An invitation the server has not confirmed or ended stays this long past its own end.
const SLACK := 2.0


class Invite:
	## The server's id of a meeting; this client's own (negative) for a match or a meeting being sent.
	var id: int
	## The player sent it.
	var mine: bool = false
	## The other player's peer and name.
	var peer: int = 0
	var name: String = ""
	## A meeting's place (MeetRules); "" for a match invitation, which has its line, court and mode instead.
	var spot: String = ""
	var text: String = ""
	var court: StringName
	var mode: StringName
	var match_code: String = ""
	## Sent and not yet confirmed by the server; or accepted (a sent one whose player is on the way).
	var sending: bool = false
	var accepted: bool = false
	## The card has had its time: it waits in the list only.
	var folded: bool = false
	var until: float = 0.0

	func is_match() -> bool:
		return spot.is_empty()


## Seconds (tests replace it).
var clock: Callable = RemotePlayer.now
var _all: Array[Invite] = []
var _next_local: int = -1


func find(id: int) -> Invite:
	for invite in _all:
		if invite.id == id:
			return invite
	return null


## Those waiting for the player's answer, oldest first.
func waiting() -> Array[Invite]:
	return _all.filter(func(invite: Invite) -> bool: return not invite.mine)


## Those the player sent, oldest first.
func sent() -> Array[Invite]:
	return _all.filter(func(invite: Invite) -> bool: return invite.mine)


## The one to show on the card: the oldest waiting one whose card has not had its time.
func next_card() -> Invite:
	for invite in waiting():
		if not invite.folded:
			return invite
	return null


## An invitation that reached the player.
func receive(id: int, peer: int, display_name: String, spot: String, left: float) -> void:
	var invite := _new(id, peer, display_name, left)
	invite.spot = spot
	_add(invite)


func receive_private_match(data: Dictionary) -> void:
	revoke_private_match(data.code)
	var invite := _new(_local_id(), data.from, data.name, data.seconds)
	invite.text = "%s mời bạn chơi %s" % [data.name, str(NetMatchLobby.NAMES[data.game]).to_lower()]
	invite.match_code = data.code
	_add(invite)


func revoke_private_match(code: String) -> void:
	for invite in waiting():
		if invite.match_code == code:
			take(invite.id)


## A basketball invitation; the same one again only waits longer.
func receive_match(from: int, text: String, court: StringName, mode: StringName, left: float) -> void:
	for invite in waiting():
		if invite.is_match() and invite.peer == from and invite.court == court:
			invite.until = float(clock.call()) + left
			invite.folded = false
			changed.emit()
			return
	var invite := _new(_local_id(), from, "", left)
	invite.text = text
	invite.court = court
	invite.mode = mode
	_add(invite)


## The player asks `peer` to `spot`: it shows as being sent until the server answers.
func send(peer: int, display_name: String, spot: String) -> void:
	var invite := _new(_local_id(), peer, display_name, MeetRules.WAIT_SECONDS)
	invite.mine = true
	invite.spot = spot
	invite.sending = true
	_add(invite)


## The server took the invitation being sent to `peer` at `spot`, as `id`.
func confirm(id: int, peer: int, display_name: String, spot: String, left: float) -> void:
	_drop_sending(peer, spot)
	var invite := _new(id, peer, display_name, left)
	invite.mine = true
	invite.spot = spot
	_add(invite)


## The server refused the invitation being sent to `peer` at `spot`; its player's name ("" when there is none).
func refuse(peer: int, spot: String) -> String:
	var refused := _drop_sending(peer, spot)
	changed.emit()
	return refused


## The player sent `id` is on the way, for `left` seconds at most.
func accept_sent(id: int, left: float) -> void:
	var invite := find(id)
	if invite != null:
		invite.accepted = true
		invite.until = float(clock.call()) + left
		changed.emit()


func fold(id: int) -> void:
	var invite := find(id)
	if invite != null:
		invite.folded = true
		changed.emit()


## Takes invitation `id` out; null when it is not there (any more).
func take(id: int) -> Invite:
	var invite := find(id)
	if invite != null:
		_all.erase(invite)
		changed.emit()
	return invite


## Drops the match invitations of `peer` (the server took them back).
func revoke_match(peer: int) -> void:
	for invite in waiting():
		if invite.is_match() and invite.peer == peer:
			take(invite.id)


## Drops what lapsed (a match invitation; a meeting whose end the server has not told).
func tick() -> void:
	var now := float(clock.call())
	var kept: Array[Invite] = _all.filter(func(invite: Invite) -> bool:
		return now < invite.until + (0.0 if invite.is_match() else SLACK))
	if kept.size() != _all.size():
		_all = kept
		changed.emit()


func clear() -> void:
	if not _all.is_empty():
		_all.clear()
		changed.emit()


func is_empty() -> bool:
	return _all.is_empty()


func _drop_sending(peer: int, spot: String) -> String:
	for invite in _all:
		if invite.sending and invite.peer == peer and invite.spot == spot:
			_all.erase(invite)
			return invite.name
	return ""


func _new(id: int, peer: int, display_name: String, left: float) -> Invite:
	var invite := Invite.new()
	invite.id = id
	invite.peer = peer
	invite.name = display_name
	invite.until = float(clock.call()) + left
	return invite


func _add(invite: Invite) -> void:
	_all.append(invite)
	changed.emit()


func _local_id() -> int:
	_next_local -= 1
	return _next_local
