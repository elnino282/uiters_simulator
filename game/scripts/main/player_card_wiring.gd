class_name PlayerCardWiring
extends RefCounted
## The mini card over another player (G12c): the picker finds a member under the pointer, the server sends that
## member's card (NetClient.profile_received), the MiniCard shows it beside the member; "Kết bạn" sends a friend
## request by name (ask_friend) and is offered again when the server refuses it. Only in a room, while exploring. Safety (PD-084): Ẩn tin hides
## the member's chat here (ChatWiring); Chặn and Báo cáo go to the server, and hide the member's chat at once too.
## A speaker's name in the chat opens the same card (PD-097), and the card of a friend offers Nhắn riêng;
## the Bạn bè tab's Rủ gặp opens it at the places to meet (PD-098). Chào goes to the GreetWiring (PX-27).

## The card's Nhắn riêng: the shell opens the chat to that friend.
signal whisper_requested(account_id: int, display_name: String)

const GONE_FORMAT := "%s không còn trong phòng"
const REQUEST_SENT := "Đã gửi lời mời kết bạn tới %s"
const HIDDEN_FORMAT := "Đã ẩn tin nhắn của %s"
const SHOWN_FORMAT := "Đã hiện lại tin nhắn của %s"
const DISCORD_COPIED := "Đã chép tên Discord %s"

var _net: NetClient
var _picker: PlayerPicker
var _card: MiniCard
var _toast: Toast
var _near := Vector2.ZERO
## The member whose card was asked for and has not come (0: none): the GreetWiring asks for profiles too.
var _wanted: int = 0
## The member whose card opens at the places to meet (0: none).
var _meet_peer: int = 0
var _chat: ChatWiring
## Peer → the account of that friend, 0 for anyone else (FriendsWiring; the shell sets it).
var friend_account: Callable = func(_peer: int) -> int: return 0
## Sends a friend request: name, notice once it is saved, what to call with the answer (FriendsWiring.request; the shell
## sets it).
var ask_friend: Callable = func(_name: String, _sent_text: String, _answered: Callable) -> void: pass


func _init(net: NetClient, picker: PlayerPicker, card: MiniCard, toast: Toast, chat: ChatWiring = null, greet: GreetWiring = null) -> void:
	_chat = chat
	_net = net
	_picker = picker
	_card = card
	_toast = toast
	picker.picked.connect(func(peer_id: int, near: Vector2) -> void:
		_near = near
		_wanted = peer_id
		net.request_profile(peer_id))
	picker.released.connect(card.hide)
	card.dismissed.connect(picker.hold)
	if greet != null:
		card.greet_requested.connect(greet.greet)
		greet.changed.connect(func(peer_id: int, greeting: ChatRules.Greeting) -> void:
			if card.visible and card.peer() == peer_id:
				card.show_greeting(greeting))
	net.profile_received.connect(func(profile: Dictionary) -> void:
		if int(profile.get("peer", 0)) == _picker.current and _wanted == _picker.current:
			_wanted = 0
			var shown := profile.duplicate()
			shown["hidden"] = _chat != null and _chat.is_hidden(int(profile.get("peer", 0)))
			_card.show_profile(shown, _near)
			if _meet_peer == _picker.current:
				_card.open_meet()
			_meet_peer = 0)
	card.discord_copied.connect(func(discord_name: String) -> void: toast.show_message(DISCORD_COPIED % discord_name))
	card.friend_requested.connect(func(display_name: String) -> void:
		var asked := card.peer()
		ask_friend.call(display_name, REQUEST_SENT % display_name, func(refusal: int) -> void:
			if refusal not in [FriendRules.Refusal.NONE, FriendRules.Refusal.ALREADY_ASKED] and card.peer() == asked:
				card.show_friend("none")))
	card.whisper_requested.connect(func(peer_id: int, display_name: String) -> void:
		var account: int = friend_account.call(peer_id)
		picker.clear()
		if account != 0:
			whisper_requested.emit(account, display_name)
		else:
			toast.show_message(ChatPanel.NOT_FRIENDS))
	card.hide_toggled.connect(func(peer_id: int, hidden: bool) -> void:
		if _chat != null:
			_chat.set_hidden(peer_id, hidden)
			toast.show_message((HIDDEN_FORMAT if hidden else SHOWN_FORMAT) % str(card.profile.get("name", ""))))
	card.block_requested.connect(func(peer_id: int, _display_name: String) -> void:
		if net.friends != null:
			net.friends.block(peer_id)
		if _chat != null:
			_chat.set_hidden(peer_id, true))
	card.report_requested.connect(func(peer_id: int, _display_name: String, reason: int) -> void:
		if net.friends != null:
			net.friends.report(peer_id, reason)
		if _chat != null:
			_chat.set_hidden(peer_id, true))


## The card of a member chosen by name (in the chat, or in the Bạn bè tab with `meet`), beside `near`.
func show_member(peer_id: int, display_name: String, near: Vector2, meet: bool = false) -> void:
	_meet_peer = peer_id if meet else 0
	if _net.room != null and _net.room.player_node(peer_id) != null:
		_picker.pick(peer_id, near)
	else:
		_toast.show_message(GONE_FORMAT % display_name)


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
