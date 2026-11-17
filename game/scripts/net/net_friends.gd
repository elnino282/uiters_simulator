class_name NetFriends
extends Node
## The friends system on the wire (G10, PD-058): a child named "Friends" of the NetLobby, so its RPC paths are the
## same on the server and on every client. Client → server: ask for the list, send a request to a room member by
## name, answer a request, remove a friend or a request, invite a friend into the match lobby. Server → client: the
## whole list (friends with where they are, requests in both directions), a refusal, and a short event (someone
## asked, someone accepted, a friend invites to play). No rules here: ServerFriends decides, FriendsWiring shows.

## Server side.
signal list_requested(peer_id: int)
signal friend_requested(peer_id: int, display_name: String)
signal answered(peer_id: int, account_id: int, accept: bool)
signal removal_requested(peer_id: int, account_id: int)
signal invite_requested(peer_id: int, account_id: int)
## Client side: {friends: [{id, name, online, room, here, peer}], incoming: [{id, name}], outgoing: [{id, name}]};
## `here` is true and `peer` the friend's peer id when it is in the player's room.
signal friends_received(data: Dictionary)
signal refused(reason: int)
## "asked" (someone sent a request), "accepted" (someone accepted one) or "play" (a friend invites to play), with
## that player's name.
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


# --- server → client ---

func send_friends(peer_id: int, data: Dictionary) -> void:
	_friends.rpc_id(peer_id, JSON.stringify(data))


func send_refused(peer_id: int, reason: int) -> void:
	_refused.rpc_id(peer_id, reason)


func send_event(peer_id: int, kind: String, display_name: String) -> void:
	_event.rpc_id(peer_id, kind, display_name)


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
