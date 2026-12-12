class_name FriendsWiring
extends RefCounted
## Friends on the client (G10, PD-058), split from the shell: the menu's Bạn bè page sends what the player asks to
## the server (NetFriends) and shows the list the server sends back. The same list gives the map column its
## "friends in the room" and the versus lobby the friends among the people it can invite. Refusals and events
## (someone asked, someone accepted) show as notices. Nothing is kept on the client:
## offline, or before a room is joined, the page is empty and sends nothing.

## The page's Nhắn riêng (P1-4): the shell closes the menu and opens the chat to that friend.
signal whisper_requested(account_id: int, display_name: String)
## The page's Rủ gặp: the shell closes the menu and opens that player's card at the places to meet.
signal meet_requested(peer_id: int, display_name: String)

const ASKED_FORMAT := "%s muốn kết bạn · mở tab Bạn bè"
const ACCEPTED_FORMAT := "%s đã nhận lời kết bạn"
## PD-084: the server saved the player's block or report.
const BLOCKED_FORMAT := "Đã chặn %s · bỏ chặn ở tab Bạn bè"
const REPORTED_FORMAT := "Đã gửi báo cáo về %s. Cảm ơn bạn!"
## PD-096: melodies wait at the piano (a name, or how many).
const LETTER_FORMAT := "%s gửi bạn một giai điệu, tới đàn Tòa A để nghe"
const LETTERS_FORMAT := "Bạn có %s giai điệu chưa nghe, tới đàn Tòa A để nghe"
const SENT := "Đã gửi lời mời kết bạn"

var net: NetClient
var page: FriendsPage
var pages: MenuPages
var toast: Toast
var versus: VersusWiring
## The menu's first screen, whose tab bar shows the same dot (the shell sets it).
var wardrobe: WardrobeScreen
## The server's last list.
var data: Dictionary = {}
## Invitations waiting (MeetWiring): the tab's red dot stands for them too.
var invites_waiting: int = 0:
	set(value):
		invites_waiting = value
		_refresh_dot()
var _channel: NetFriends


func _init(net_client: NetClient, friends_page: FriendsPage, menu_pages: MenuPages, hud_toast: Toast,
		versus_wiring: VersusWiring) -> void:
	net = net_client
	page = friends_page
	pages = menu_pages
	toast = hud_toast
	versus = versus_wiring
	net.room_joined.connect(func(_code: String) -> void:
		_bind()
		_channel.request_list())
	net.disconnected.connect(func() -> void: _on_list({}))
	page.request_submitted.connect(func(display_name: String) -> void:
		if _ready_to_send():
			_channel.send_request(display_name)
			toast.show_message(SENT))
	page.answered.connect(func(account_id: int, accept: bool) -> void:
		if _ready_to_send():
			_channel.answer(account_id, accept))
	page.removed.connect(func(account_id: int) -> void:
		if _ready_to_send():
			_channel.remove(account_id))
	page.whisper_requested.connect(whisper_requested.emit)
	page.unblocked.connect(func(account_id: int) -> void:
		if _ready_to_send():
			_channel.unblock(account_id))
	page.meet_requested.connect(meet_requested.emit)
	page.report_requested.connect(func(account_id: int, _display_name: String, reason: int) -> void:
		if _ready_to_send():
			_channel.report_whispers(account_id, reason))


## The Bạn bè tab opens: show what is known and ask the server for the list again.
func open() -> void:
	page.show_list(data, _ready_to_send())
	page.focus_default()
	if _ready_to_send():
		_channel.request_list()


## The account of the friend who is peer `peer_id` in this room; 0 for anyone else.
func account_of_peer(peer_id: int) -> int:
	for row: Dictionary in data.get("friends", []):
		if peer_id != 0 and int(row.get("peer", 0)) == peer_id:
			return int(row.id)
	return 0


func _ready_to_send() -> bool:
	return _channel != null and net.is_online() and net.room != null


func _bind() -> void:
	var channel := net.friends
	if channel == _channel:
		return
	_channel = channel
	_channel.friends_received.connect(_on_list)
	_channel.refused.connect(func(reason: int) -> void: toast.show_message(FriendRules.refusal_text(reason)))
	_channel.event_received.connect(func(kind: String, display_name: String) -> void:
		var format: String = {"asked": ASKED_FORMAT, "accepted": ACCEPTED_FORMAT,
				"blocked": BLOCKED_FORMAT, "reported": REPORTED_FORMAT, "letter": LETTER_FORMAT, "letters": LETTERS_FORMAT}.get(kind, "")
		if not format.is_empty():
			toast.show_message(format % display_name))


func _on_list(list: Dictionary) -> void:
	data = list
	var here := PackedStringArray()
	var peers: Array[int] = []
	for row: Dictionary in list.get("friends", []):
		if bool(row.get("here", false)):
			here.append(str(row.name))
			peers.append(int(row.get("peer", 0)))
	pages.friends_in_room = here
	_refresh_dot()
	versus.friend_peers = peers
	page.show_list(data, _ready_to_send())


## A red dot on the Bạn bè tab while friend requests (P1-6) or invitations wait for an answer.
func _refresh_dot() -> void:
	var on := invites_waiting > 0 or not (data.get("incoming", []) as Array).is_empty()
	if pages.menu != null:
		pages.menu.set_tab_dot(GameMenu.Tab.FRIENDS, on)
	if wardrobe != null:
		wardrobe.set_tab_dot(GameMenu.Tab.FRIENDS, on)
