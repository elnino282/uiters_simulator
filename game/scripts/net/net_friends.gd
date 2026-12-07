class_name NetFriends
extends Node
## The friends system on the wire (G10, PD-058): a child named "Friends" of the NetLobby, so its RPC paths are the
## same on the server and on every client. Client → server: ask for the list, send a request to a room member by
## name, answer a request, remove a friend or a request, invite a friend into the match lobby. Server → client: the
## whole list (friends with where they are, requests in both directions), a refusal, and a short event (someone
## asked, someone accepted, a friend invites to play). Moderation (PD-084) rides the same channel: block or report a
## member of the room (by peer), lift a block (by account); the list carries the blocked players and the events confirm.
## So do the piano's melodies between friends (PD-096): send one, list those received, mark one heard.
## No rules here: ServerFriends, ServerModeration and ServerPianoMail decide, FriendsWiring and PianoMailWiring show.

## Server side.
signal list_requested(peer_id: int)
signal friend_requested(peer_id: int, display_name: String)
signal answered(peer_id: int, account_id: int, accept: bool)
signal removal_requested(peer_id: int, account_id: int)
signal invite_requested(peer_id: int, account_id: int)
signal block_requested(peer_id: int, target: int)
signal unblock_requested(peer_id: int, account_id: int)
signal report_requested(peer_id: int, target: int, reason: int)
## Meeting invitations (PD-085): a player asks a room member to come to a place (MeetRules), the member answers.
signal meet_requested(peer_id: int, target: int, spot: String)
signal meet_replied(peer_id: int, inviter: int, accept: bool)
## Client side: `inviter` (a peer) asks the player to come to `spot`.
signal meet_received(inviter: int, display_name: String, spot: String)
## Melodies between friends (PD-096): `notes` as in PianoLetter, `reply_to` a letter's id or 0.
signal letter_requested(peer_id: int, account_id: int, notes: PackedInt32Array, reply_to: int)
signal letters_requested(peer_id: int)
signal letter_heard(peer_id: int, letter_id: int)
## Client side: the letters received, [{id, from, name, notes, reply, age, heard}] newest first; the answer to one sent.
signal letters_received(letters: Array)
signal letter_answered(reason: int)
## Private messages between friends (chat audit P1-4).
## `id` is the sender's own number for the message (PD-097).
signal whisper_requested(peer_id: int, account_id: int, text: String, id: int)
## Client side: `kind` is WHISPER_IN (from the friend `account_id`), WHISPER_OUT (the player's own message `id`, taken by
## the server for that friend) or WHISPER_REFUSED (message `id` was not taken; `text` says why). `display_name` is the
## friend's name ("" on a refusal).
signal whisper_received(kind: int, account_id: int, display_name: String, text: String, id: int)

const WHISPER_IN := 0
const WHISPER_OUT := 1
const WHISPER_REFUSED := 2
## Client side: {friends: [{id, name, online, room, here, peer}], incoming: [{id, name}], outgoing: [{id, name}],
## blocked: [{id, name}]}; `here` is true and `peer` the friend's peer id when it is in the player's room.
signal friends_received(data: Dictionary)
signal refused(reason: int)
## "asked" (someone sent a request), "accepted" (someone accepted one), "play" (a friend invites to play), "blocked"
## (the player's block is saved), "reported" (its report is saved), "coming" or "busy" (the answer to the player's
## meeting invitation), "letter" (a melody waits, PD-096), with that player's name; "letters" has their number instead.
signal event_received(kind: String, display_name: String)


func request_list() -> void:
	_list.rpc_id(1)


func send_request(display_name: String) -> void:
	_request.rpc_id(1, display_name)


func answer(account_id: int, accept: bool) -> void:
	_answer.rpc_id(1, account_id, accept)


func remove(account_id: int) -> void:
	_remove.rpc_id(1, account_id)


func invite(account_id: int) -> void:
	_invite.rpc_id(1, account_id)


## Blocks the room member `peer` (PD-084).
func block(peer: int) -> void:
	_block.rpc_id(1, peer)


func unblock(account_id: int) -> void:
	_unblock.rpc_id(1, account_id)


## Reports the room member `peer` for `reason` (ModerationRules.Reason).
func report(peer: int, reason: int) -> void:
	_report.rpc_id(1, peer, reason)


## Asks the room member `peer` to come to `spot` (MeetRules.SPOTS).
func meet(peer: int, spot: String) -> void:
	_meet.rpc_id(1, peer, spot)


## Answers the meeting invitation of `inviter`.
func meet_reply(inviter: int, accept: bool) -> void:
	_meet_reply.rpc_id(1, inviter, accept)


## Sends `text` to the friend `account_id` (online, anywhere on the server).
func whisper(account_id: int, text: String, id: int) -> void:
	_whisper.rpc_id(1, account_id, text, id)


## Sends the melody `notes` to the friend `account_id`.
func send_letter(account_id: int, notes: PackedInt32Array, reply_to: int) -> void:
	_letter.rpc_id(1, account_id, notes, reply_to)


func request_letters() -> void:
	_letters.rpc_id(1)


func mark_letter_heard(letter_id: int) -> void:
	_letter_heard.rpc_id(1, letter_id)


@rpc("any_peer", "call_remote", "reliable")
func _letter(account_id: int, notes: PackedInt32Array, reply_to: int) -> void:
	if multiplayer.is_server():
		letter_requested.emit(multiplayer.get_remote_sender_id(), account_id, notes, reply_to)


@rpc("any_peer", "call_remote", "reliable")
func _letters() -> void:
	if multiplayer.is_server():
		letters_requested.emit(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _letter_heard(letter_id: int) -> void:
	if multiplayer.is_server():
		letter_heard.emit(multiplayer.get_remote_sender_id(), letter_id)


@rpc("any_peer", "call_remote", "reliable")
func _list() -> void:
	if multiplayer.is_server():
		list_requested.emit(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _request(display_name: String) -> void:
	if multiplayer.is_server():
		friend_requested.emit(multiplayer.get_remote_sender_id(), display_name)


@rpc("any_peer", "call_remote", "reliable")
func _answer(account_id: int, accept: bool) -> void:
	if multiplayer.is_server():
		answered.emit(multiplayer.get_remote_sender_id(), account_id, accept)


@rpc("any_peer", "call_remote", "reliable")
func _remove(account_id: int) -> void:
	if multiplayer.is_server():
		removal_requested.emit(multiplayer.get_remote_sender_id(), account_id)


@rpc("any_peer", "call_remote", "reliable")
func _invite(account_id: int) -> void:
	if multiplayer.is_server():
		invite_requested.emit(multiplayer.get_remote_sender_id(), account_id)


@rpc("any_peer", "call_remote", "reliable")
func _block(peer: int) -> void:
	if multiplayer.is_server():
		block_requested.emit(multiplayer.get_remote_sender_id(), peer)


@rpc("any_peer", "call_remote", "reliable")
func _unblock(account_id: int) -> void:
	if multiplayer.is_server():
		unblock_requested.emit(multiplayer.get_remote_sender_id(), account_id)


@rpc("any_peer", "call_remote", "reliable")
func _report(peer: int, reason: int) -> void:
	if multiplayer.is_server():
		report_requested.emit(multiplayer.get_remote_sender_id(), peer, reason)


@rpc("any_peer", "call_remote", "reliable")
func _meet(peer: int, spot: String) -> void:
	if multiplayer.is_server():
		meet_requested.emit(multiplayer.get_remote_sender_id(), peer, spot)


@rpc("any_peer", "call_remote", "reliable")
func _meet_reply(inviter: int, accept: bool) -> void:
	if multiplayer.is_server():
		meet_replied.emit(multiplayer.get_remote_sender_id(), inviter, accept)


@rpc("any_peer", "call_remote", "reliable")
func _whisper(account_id: int, text: String, id: int) -> void:
	if multiplayer.is_server():
		whisper_requested.emit(multiplayer.get_remote_sender_id(), account_id, text, id)


# --- server → client ---

func send_friends(peer_id: int, data: Dictionary) -> void:
	_friends.rpc_id(peer_id, JSON.stringify(data))


func send_refused(peer_id: int, reason: int) -> void:
	_refused.rpc_id(peer_id, reason)


func send_event(peer_id: int, kind: String, display_name: String) -> void:
	_event.rpc_id(peer_id, kind, display_name)


func send_meet(peer_id: int, inviter: int, display_name: String, spot: String) -> void:
	_meet_offer.rpc_id(peer_id, inviter, display_name, spot)


func send_whisper(peer_id: int, kind: int, account_id: int, display_name: String, text: String, id: int) -> void:
	_whisper_msg.rpc_id(peer_id, kind, account_id, display_name, text, id)


func send_letters(peer_id: int, letters: Array[Dictionary]) -> void:
	_letters_list.rpc_id(peer_id, JSON.stringify(letters))


func send_letter_result(peer_id: int, reason: int) -> void:
	_letter_result.rpc_id(peer_id, reason)


@rpc("authority", "call_remote", "reliable")
func _letters_list(letters_json: String) -> void:
	var letters: Variant = JSON.parse_string(letters_json)
	if letters is Array:
		letters_received.emit(letters)


@rpc("authority", "call_remote", "reliable")
func _letter_result(reason: int) -> void:
	letter_answered.emit(reason)


@rpc("authority", "call_remote", "reliable")
func _friends(data_json: String) -> void:
	var data: Variant = JSON.parse_string(data_json)
	if data is Dictionary:
		friends_received.emit(data)


@rpc("authority", "call_remote", "reliable")
func _refused(reason: int) -> void:
	refused.emit(reason)


@rpc("authority", "call_remote", "reliable")
func _event(kind: String, display_name: String) -> void:
	event_received.emit(kind, display_name)


@rpc("authority", "call_remote", "reliable")
func _meet_offer(inviter: int, display_name: String, spot: String) -> void:
	meet_received.emit(inviter, display_name, spot)


@rpc("authority", "call_remote", "reliable")
func _whisper_msg(kind: int, account_id: int, display_name: String, text: String, id: int) -> void:
	whisper_received.emit(kind, account_id, display_name, text, id)
