class_name PlayerCardWiring
extends RefCounted
## The mini card over another player (G12c): the picker finds a member under the pointer, the server sends that
## member's card (NetClient.profile_received), the MiniCard shows it beside the member; "Kết bạn" sends a friend
## request by name (the friends channel of G10). Only in a room, while exploring.

const REQUEST_SENT := "Đã gửi lời mời kết bạn tới %s"

var _net: NetClient
var _picker: PlayerPicker
var _card: MiniCard
var _toast: Toast
var _near := Vector2.ZERO


func _init(net: NetClient, picker: PlayerPicker, card: MiniCard, toast: Toast) -> void:
	_net = net
	_picker = picker
	_card = card
	_toast = toast
	picker.picked.connect(func(peer_id: int, near: Vector2) -> void:
		_near = near
		net.request_profile(peer_id))
	picker.released.connect(card.hide)
	net.profile_received.connect(func(profile: Dictionary) -> void:
		if int(profile.get("peer", 0)) == _picker.current:
			_card.show_profile(profile, _near))
	card.friend_requested.connect(func(display_name: String) -> void:
		if net.friends != null and not display_name.is_empty():
			net.friends.send_request(display_name)
			toast.show_message(REQUEST_SENT % display_name))


## The members a pointer can pick in the level the player is in: [peer_id, world position] of each one drawn here.
static func members_here(net: NetClient, presence: LevelPresence) -> Array:
	var out: Array = []
	if net == null or net.room == null:
		return out
	for node in net.room.players.get_children():
		var member := node as RemotePlayer
		if member == null or member.peer_id == net.api.get_unique_id():
			continue
		if presence != null:
			var proxy := presence.proxy_of(member.peer_id)
			if proxy != null:
				out.append([member.peer_id, proxy.global_position])
		elif member.is_visible_in_tree():
			out.append([member.peer_id, member.global_position])
	return out
