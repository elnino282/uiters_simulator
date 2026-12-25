extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/friends_page_test.gd
## G10, PD-058: the menu's Bạn bè tab (Figma 100:140). The page alone: the counters, a row per friend with its dot
## and status, the picked friend's buttons (Rủ chơi for a friend in the room, Nhắn riêng first for
## one elsewhere, a line for one offline), the invitations waiting, the requests with their
## buttons, Thêm bạn, the empty and the offline state, fifty friends inside the panel, and every notice short enough
## for the toast. The versus lobby lists friends first. In the shell against a real server: the tab opens, a request
## goes out by name and shows under Đã gửi, the other accepts and the friend shows with its room, in the map column
## and to the lobby; refusals and events show as notices; Rủ chơi opens the friend's card at the places, the
## friend's own invitation waits in the tab while the menu is open and leads the way once taken; Xóa bạn and Từ chối work.

const MENU_SCENE := "res://scenes/ui/game_menu.tscn"
const LOBBY_SCENE := "res://scenes/minigames/basketball/versus_lobby.tscn"
const GAME_SCENE := "res://scenes/main/game.tscn"
const TEST_SETTINGS := "user://test_friends_page_settings.cfg"
const PANEL_RECT := Rect2(25, 52, 590, 300)
## The sample of the Figma frame.
const SAMPLE := {
	"friends": [
		{"id": 11, "name": "Minh Anh", "online": true, "room": "Phòng UIT", "here": true, "peer": 501},
		{"id": 12, "name": "Gia Huy", "online": true, "room": "Phòng UIT", "here": true, "peer": 502},
		{"id": 13, "name": "Thu Trang", "online": true, "room": "Phòng riêng", "here": false, "peer": 0},
		{"id": 14, "name": "Khánh Linh", "online": true, "room": "", "here": false, "peer": 0},
		{"id": 15, "name": "Quốc Bảo", "online": false, "room": "", "here": false, "peer": 0},
		{"id": 16, "name": "Lan Chi", "online": false, "room": "", "here": false, "peer": 0}],
	"incoming": [{"id": 21, "name": "Bảo Ngọc"}, {"id": 22, "name": "Đức Trí"}],
	"outgoing": [{"id": 31, "name": "Thu Hà"}, {"id": 32, "name": "Quốc Huy"}],
}

var server: NetServer
var clients: Array = []


func run_tests() -> void:
	await _test_page()
	await _test_focus()
	await _test_lobby_lists_friends_first()
	_test_copy()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	await _test_shell()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


func _text(node: Node, path: String) -> String:
	return str(node.get_node(path).get(&"text"))


func _friend_list(page: FriendsPage) -> VBoxContainer:
	return page.get_node("%FriendList") as VBoxContainer


## The head button of friend row `index`.
func _head(page: FriendsPage, index: int) -> Button:
	return _friend_list(page).get_child(index).get_child(0).get_child(0) as Button


## The labels of friend row `index`: [name, status], and the dot's colour.
func _row(page: FriendsPage, index: int) -> Array:
	var line := _head(page, index).get_child(0)
	return [str(line.get_child(1).get(&"text")), str(line.get_child(3).get(&"text")), (line.get_child(2) as ColorRect).color]


func _buttons(box: Node) -> Array:
	return box.find_children("*", "Button", true, false)


## The server sends the list again whenever a friend comes or goes: the focus stays on the same button of the same
## friend, so Enter still does what it was about to do.
func _test_focus() -> void:
	var menu := (load(MENU_SCENE) as PackedScene).instantiate() as GameMenu
	root.add_child(menu)
	menu.open(GameMenu.Tab.FRIENDS)
	await ticks(2)
	var page := menu.page(GameMenu.Tab.FRIENDS) as FriendsPage
	var meetings := record(page.meet_requested)
	page.show_list(SAMPLE, true)
	page.selected = 12
	page.show_list(SAMPLE, true)
	await ticks(2)
	var meet := _friend_list(page).get_child(1).find_child("Meet", true, false) as Button
	meet.grab_focus()
	check(meet.has_focus(), "Rủ chơi of the second friend has the focus")
	var friends: Array = (SAMPLE.friends as Array).duplicate(true)
	friends.push_front({"id": 17, "name": "An", "online": true, "room": "Phòng UIT", "here": true, "peer": 503})
	page.show_list({"friends": friends, "incoming": [], "outgoing": []}, true)
	await ticks(2)
	var again := _friend_list(page).get_child(2).find_child("Meet", true, false) as Button
	check(again != null and again != meet and again.has_focus(), "The list sent again, with a friend more above: the focus is on that friend's Rủ chơi")
	await tap_action(&"ui_accept")
	check_eq(meetings, [[502, "Gia Huy"]], "and Enter asks that friend")
	friends[2].here = false
	friends[2].room = "Phòng riêng"
	page.show_list({"friends": friends, "incoming": [], "outgoing": []}, true)
	await ticks(2)
	check(_head(page, 2).has_focus() and page.selected == 12, "The friend left the room: no Rủ chơi any more, the focus goes to the friend's row")
	friends.remove_at(2)
	page.show_list({"friends": friends, "incoming": [], "outgoing": []}, true)
	await ticks(2)
	check(not _buttons(_friend_list(page)).any(func(button: Button) -> bool: return button.has_focus()), "The friend gone: no other friend takes the focus")
	var invites: Array[Dictionary] = [{"id": 4, "text": "Lan rủ bạn", "status": ""}, {"id": 5, "text": "Huy rủ bạn", "status": ""}]
	page.show_invites(invites)
	await ticks(2)
	var box := page.get_node("%Invites") as Control
	(box.get_child(1).find_child("Accept", true, false) as Button).grab_focus()
	invites.push_front({"id": 6, "text": "Chi rủ bạn", "status": ""})
	page.show_invites(invites)
	await ticks(2)
	check((box.get_child(2).find_child("Accept", true, false) as Button).has_focus(), "The invitations keep the focus the same way")
	menu.free()


func _test_page() -> void:
	var menu := (load(MENU_SCENE) as PackedScene).instantiate() as GameMenu
	root.add_child(menu)
	menu.open(GameMenu.Tab.FRIENDS)
	await ticks(2)
	var page := menu.page(GameMenu.Tab.FRIENDS) as FriendsPage
	check(page != null and page.visible, "Bạn bè has its page")
	check_eq(page.get_global_rect(), PANEL_RECT, "in the menu's panel")
	# Offline: nothing to show and nothing to send.
	check_eq([_text(page, "%FriendsCount"), _text(page, "%IncomingCount")], ["Bạn bè (0/50)", "Lời mời (0/10)"], "The counters start at zero")
	check((page.get_node("%FriendsEmpty") as Label).visible and _text(page, "%FriendsEmpty") == FriendsPage.OFFLINE_NOTE, "Offline the page says a room is needed")
	check((page.get_node("%SendRequest") as Button).disabled and not (page.get_node("%FriendName") as LineEdit).editable, "and nothing can be sent")
	check_eq((page.get_node("%FriendName") as LineEdit).placeholder_text, "Tên người chơi trong phòng", "The field's hint")
	check_eq([_text(page, "%SendRequest"), _text(page, "%IncomingCount/../OutgoingTitle"), _text(page, "%FriendName/../../AddTitle")], ["Gửi lời mời", "Đã gửi", "Thêm bạn"], "The fixed copy")
	page.show_list({}, true)
	check_eq(_text(page, "%FriendsEmpty"), "Chưa có bạn nào. Gửi lời mời cho người cùng phòng nhé.", "In a room, without friends, the empty state invites to add one")

	var requests := record(page.request_submitted)
	var answers := record(page.answered)
	var removals := record(page.removed)
	var meetings := record(page.meet_requested)
	page.show_list(SAMPLE, true)
	await ticks(2)
	check_eq([_text(page, "%FriendsCount"), _text(page, "%IncomingCount")], ["Bạn bè (6/50)", "Lời mời (2/10)"], "The counters follow the list")
	check(not (page.get_node("%FriendsEmpty") as Label).visible and _friend_list(page).get_child_count() == 6, "One row per friend")
	check_eq(_row(page, 0), ["Minh Anh", "Phòng UIT", FriendsPage.DOT_ONLINE], "A friend in the shared room")
	check_eq(_row(page, 2), ["Thu Trang", "Phòng riêng", FriendsPage.DOT_ONLINE], "A friend in a private room")
	check_eq(_row(page, 3), ["Khánh Linh", "Trực tuyến", FriendsPage.DOT_ONLINE], "A friend online in no room")
	check_eq(_row(page, 5), ["Lan Chi", "Ngoại tuyến", FriendsPage.DOT_OFFLINE], "A friend offline")
	check(_buttons(_friend_list(page)).size() == 6, "No friend's buttons show before one is picked")

	_head(page, 0).pressed.emit()
	await ticks(2)
	check_eq(page.selected, 11, "Picking a friend selects it")
	var open := _friend_list(page).get_child(0)
	for button: Button in _buttons(open).slice(1):
		check(button.get_global_rect().end.x <= open.get_global_rect().end.x + 0.5, "%s fits the row" % button.text)
	check_eq(_buttons(open).map(func(button: Button) -> String: return button.text), ["", "Rủ chơi", "Nhắn riêng", "Xóa bạn", "Báo cáo"], "and opens its buttons, Rủ chơi first for a friend in the room")
	var whispers := record(page.whisper_requested)
	(open.find_child("Whisper", true, false) as Button).pressed.emit()
	check_eq(whispers, [[11, "Minh Anh"]], "Nhắn riêng reports the friend")
	(open.find_child("Meet", true, false) as Button).pressed.emit()
	(open.find_child("Remove", true, false) as Button).pressed.emit()
	check(removals.is_empty(), "Xóa bạn asks once more (P1-6)")
	var confirm := _friend_list(page).get_child(0).find_child("Remove", true, false) as Button
	check_eq(confirm.text, FriendsPage.REMOVE_CONFIRM, "with Bấm lần nữa để xóa")
	confirm.pressed.emit()
	check_eq([meetings, removals], [[[501, "Minh Anh"]], [[11]]], "The buttons report the friend")
	(_friend_list(page).get_child(0).find_child("Remove", true, false) as Button).pressed.emit()
	_head(page, 4).pressed.emit()
	await ticks(2)
	check(page.selected == 15 and _buttons(_friend_list(page)).size() == 8, "Picking another friend moves the buttons")
	check_eq((_friend_list(page).get_child(4).find_child("Remove", true, false) as Button).text, FriendsPage.REMOVE,
			"and forgets a Xóa bạn pressed once for the friend before")
	var offline := _friend_list(page).get_child(4)
	check_eq(_buttons(offline).map(func(button: Button) -> String: return button.text), ["", "Xóa bạn", "Báo cáo"], "An offline friend has no button that would do nothing")
	check_eq(str(offline.find_child("Unreachable", true, false).get(&"text")), FriendsPage.UNREACHABLE, "but a line saying nothing can be sent")
	_head(page, 2).pressed.emit()
	await ticks(2)
	var away := _friend_list(page).get_child(2)
	check_eq(_buttons(away).map(func(button: Button) -> String: return button.text), ["", "Nhắn riêng", "Xóa bạn", "Báo cáo"], "A friend in another room: Nhắn riêng first, no Rủ chơi")
	check_eq((away.find_child("Whisper", true, false) as Button).theme_type_variation, &"OnlinePrimary", "as the main button")
	# SEC-L7: Báo cáo shows the three reasons inside the row; one reports the friend's private messages.
	var reports := record(page.report_requested)
	(away.find_child("Report", true, false) as Button).pressed.emit()
	await ticks(2)
	away = _friend_list(page).get_child(2)
	check_eq(_buttons(away).map(func(button: Button) -> String: return button.text), ["", "Quấy rối", "Thô tục", "Spam", "Hủy"],
			"Báo cáo asks why, in the row")
	for button: Button in _buttons(away).slice(1):
		check(button.get_global_rect().end.x <= away.get_global_rect().end.x + 0.5, "%s fits the row" % button.text)
	(_buttons(away)[1] as Button).pressed.emit()
	await ticks(2)
	check_eq(reports, [[13, "Thu Trang", ModerationRules.Reason.HARASSMENT]], "and a reason reports the friend")
	check(_friend_list(page).get_child(2).find_child("Report", true, false) != null, "then the buttons come back")
	_head(page, 4).pressed.emit()
	await ticks(2)
	_head(page, 4).pressed.emit()
	await ticks(2)
	check(page.selected == 0 and _buttons(_friend_list(page)).size() == 6, "Picking it again closes them")
	_head(page, 1).pressed.emit()
	page.show_list({"friends": SAMPLE.friends.slice(2), "incoming": [], "outgoing": []}, true)
	await ticks(2)
	check_eq(page.selected, 0, "A picked friend who left the list is no longer picked")
	check_eq([str(page.get_node("%Incoming").get_child(0).get(&"text")), str(page.get_node("%Outgoing").get_child(0).get(&"text")),
			page.get_node("%Incoming").get_child_count(), page.get_node("%Outgoing").get_child_count()], ["—", "—", 1, 1], "Empty request lists show a dash")
	page.show_list(SAMPLE, true)
	await ticks(2)

	var incoming := page.get_node("%Incoming") as Control
	check_eq(incoming.get_child_count(), 2, "One row per request received")
	check_eq(str(incoming.get_child(0).get_child(0).get(&"text")), "Bảo Ngọc", "with the asker's name")
	check_eq(_buttons(incoming.get_child(0)).map(func(button: Button) -> String: return button.text), ["Chấp nhận", "Từ chối"], "and its two answers")
	(_buttons(incoming.get_child(0))[0] as Button).pressed.emit()
	(_buttons(incoming.get_child(1))[1] as Button).pressed.emit()
	check_eq(answers, [[21, true], [22, false]], "The answers report the asker")
	var outgoing := page.get_node("%Outgoing") as Control
	check_eq(_buttons(outgoing).map(func(button: Button) -> String: return button.text), ["Hủy", "Hủy"], "A request sent can be taken back")
	(_buttons(outgoing)[1] as Button).pressed.emit()
	check_eq(removals[-1], [32], "Hủy reports whom it was sent to")

	var field := page.get_node("%FriendName") as LineEdit
	var send := page.get_node("%SendRequest") as Button
	check(field.editable and send.disabled, "In a room the field is open and the button waits for a name")
	field.text = "   "
	field.text_changed.emit(field.text)
	send.pressed.emit()
	check(send.disabled and requests.is_empty(), "Spaces are not a name")
	field.text = "  Thu Trang "
	field.text_changed.emit(field.text)
	check(not send.disabled, "A name lights the button up")
	send.pressed.emit()
	check_eq(requests, [["Thu Trang"]], "Gửi lời mời reports the trimmed name")
	check(field.text == "  Thu Trang " and send.disabled, "The name stays until the server answers, and is not sent twice")
	field.text_submitted.emit(field.text)
	check_eq(requests.size(), 1, "not with Enter either")
	page.request_answered(false)
	check(field.text == "  Thu Trang " and not send.disabled, "Refused: the name is still there to correct and send again")
	send.pressed.emit()
	page.request_answered(true)
	check(field.text.is_empty() and send.disabled, "Taken: the field empties")
	field.text = "Lan Chi"
	field.text_submitted.emit(field.text)
	check_eq(requests[-1], ["Lan Chi"], "Enter sends too")

	# Fifty friends and ten requests stay inside the panel (the lists scroll).
	var many := {"friends": [], "incoming": [], "outgoing": []}
	for index in FriendRules.MAX_FRIENDS:
		many.friends.append({"id": 100 + index, "name": "Nguyen Thi Minh %02d" % index, "online": index % 2 == 0, "room": "Phòng riêng", "here": false, "peer": 0})
	for index in FriendRules.MAX_PENDING:
		many.incoming.append({"id": 200 + index, "name": "Nguyen Thi Minh %02d" % index})
		many.outgoing.append({"id": 300 + index, "name": "Nguyen Thi Minh %02d" % index})
	page.show_list(many, true)
	page.selected = 100
	page.show_list(many, true)
	await ticks(3)
	check_eq([_text(page, "%FriendsCount"), _text(page, "%IncomingCount")], ["Bạn bè (50/50)", "Lời mời (10/10)"], "The counters at the limits")
	check_eq(page.get_global_rect(), PANEL_RECT, "The full lists do not stretch the panel")
	check(PANEL_RECT.encloses((page.get_node("%SendRequest") as Control).get_global_rect()), "Thêm bạn stays inside it")
	var widest := 0.0
	for child in page.get_node("%Incoming").get_children():
		widest = maxf(widest, (child as Control).get_global_rect().end.x)
	check(widest <= PANEL_RECT.end.x, "and so do the request rows with the longest names")
	menu.queue_free()
	await ticks(1)


func _test_lobby_lists_friends_first() -> void:
	var lobby := (load(LOBBY_SCENE) as PackedScene).instantiate() as VersusLobby
	root.add_child(lobby)
	lobby.my_peer = 1
	lobby.friend_peers = [7]
	lobby.show_state({"mode": "friend_1v1", "host": 1, "can_start": false, "rated": false,
			"seats": [{"team": 0, "npc": false, "name": "Minh Khoa", "ready": false, "peer_id": 1, "seat": 0, "elo": 1200},
				{"team": 1, "npc": true, "name": "", "ready": true, "peer_id": 0, "seat": 1}],
			"candidates": [{"peer_id": 5, "name": "Gia Huy"}, {"peer_id": 7, "name": "Bao Ngoc"}]})
	await ticks(2)
	var people := lobby.get_node("%People") as VBoxContainer
	var texts: Array = []
	for row in people.get_children():
		texts.append(row.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text))
	check_eq(texts, [["Bao Ngoc", "Bạn bè · đang rảnh"], ["Gia Huy", "Đang rảnh"]], "The lobby lists the friends in the room first, marked")
	lobby.queue_free()
	await ticks(1)


func _test_copy() -> void:
	var longest := "Nguyen Minh Khoa"  # 16 characters, the longest name
	for reason: int in FriendRules.TEXT:
		check(text_width(FriendRules.TEXT[reason]) <= Toast.MAX_TEXT_WIDTH, "Refusal %d fits the toast" % reason)
	for format: String in [FriendsWiring.ASKED_FORMAT, FriendsWiring.ACCEPTED_FORMAT] + MeetWiring.SENT_STATES.values() + MeetWiring.RECEIVED_STATES.values():
		check(text_width(format % longest) <= Toast.MAX_TEXT_WIDTH, "\"%s\" fits the toast with the longest name" % format)
	for text: String in [FriendsWiring.SENT, MeetWiring.GONE_TEXT, MeetWiring.SENT_FORMAT % [longest, "Cầu lông"]]:
		check(text_width(text) <= Toast.MAX_TEXT_WIDTH, "\"%s\" fits the toast" % text)


func _test_shell() -> void:
	server = NetTestSupport.start_server(self)
	var other: Dictionary = NetTestSupport.make_client(self, "Other")
	clients.append(other)
	var other_net := other.net as NetClient
	other_net.connect_to(NetTestSupport.url(server))
	await _wait(func() -> bool: return other_net.is_online())
	check(await NetTestSupport.login(self, other, "Minh Khoa"), "Another player logs in")
	other_net.join("Minh Khoa", RoomRules.PUBLIC_CODE)
	check(await _wait(func() -> bool: return other_net.room != null), "and is in UIT")
	var other_events := record(other_net.friends.event_received)
	var other_account := server.login.account_of(other_net.api.get_unique_id())

	var game := (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	game.net.server_url = NetTestSupport.url(server)
	root.add_child(game)
	check(await NetTestSupport.login_shell(self, game, "Thanh Tam"), "The shell logs in")
	(game.room_screen.get_node("%JoinPublic") as Button).pressed.emit()
	check(await _wait(func() -> bool: return game.chat_panel.visible), "and joins UIT")
	var me := server.login.account_of(game.net.api.get_unique_id())
	var page := game.game_menu.page(GameMenu.Tab.FRIENDS) as FriendsPage
	check(game.menu.open(GameMenu.Tab.FRIENDS), "The Bạn bè tab opens")
	check(page.is_visible_in_tree() and game.gameplay.modes.current() == ModeController.Mode.MENU, "holding the controls")
	check((page.get_node("%FriendName") as LineEdit).editable and _text(page, "%FriendsEmpty") == FriendsPage.EMPTY, "In a room the page is live and empty")

	# A request the server refuses: only the refusal shows, and the name stays in the field.
	var notices: Array[String] = []
	game.toast.message_shown.connect(func() -> void: notices.append(game.toast.current()))
	var field := page.get_node("%FriendName") as LineEdit
	field.text = "Khong Co Ai"
	field.text_changed.emit(field.text)
	(page.get_node("%SendRequest") as Button).pressed.emit()
	check(await _wait(func() -> bool: return notices.has(FriendRules.refusal_text(FriendRules.Refusal.UNKNOWN_PLAYER))), "A name nobody has is refused")
	check(not notices.has(FriendsWiring.SENT), "without a word that the request was sent")
	check(field.text == "Khong Co Ai" and not (page.get_node("%SendRequest") as Button).disabled, "and the name waits to be corrected")
	# The same from the player's card: it offers Kết bạn again.
	game.menu.close()
	server.friends.banned = func(_peer: int) -> bool: return true
	await _show_card(game, other_net, "Minh Khoa")
	var add := game.mini_card.find_child("AddFriend", true, false) as Button
	add.pressed.emit()
	check(not add.visible, "Kết bạn on the card waits for the answer")
	check(await _wait(func() -> bool: return notices.has(FriendRules.refusal_text(FriendRules.Refusal.BLOCKED))), "The server refuses it")
	check(add.visible, "and the card offers Kết bạn again")
	check(not notices.has(PlayerCardWiring.REQUEST_SENT % "Minh Khoa"), "without a word that the request was sent")
	server.friends.banned = func(_peer: int) -> bool: return false
	game.menu.open(GameMenu.Tab.FRIENDS)

	# A request by name: saved by the server, shown under Đã gửi, with a notice on both sides.
	field.text = "Minh Khoa"
	field.text_changed.emit(field.text)
	(page.get_node("%SendRequest") as Button).pressed.emit()
	check(await _wait(func() -> bool: return server.accounts.friendship(me, other_account).get("status") == AccountStore.FRIEND_PENDING), "Gửi lời mời reaches the server")
	check(await _wait(func() -> bool: return _buttons(page.get_node("%Outgoing")).size() == 1), "The request shows under Đã gửi")
	check(await _toast(game, FriendsWiring.SENT), "with a notice")
	check(field.text.is_empty(), "and the field empties")
	check(await _wait(func() -> bool: return other_events.size() == 1) and other_events[0] == ["asked", "Thanh Tam"], "The other player is told")
	# The same name again: the server's refusal shows as a notice.
	field.text = "Minh Khoa"
	field.text_changed.emit(field.text)
	(page.get_node("%SendRequest") as Button).pressed.emit()
	check(await _toast(game, FriendRules.refusal_text(FriendRules.Refusal.ALREADY_ASKED)), "A refusal shows as a notice")

	other_net.friends.answer(me, true)
	check(await _wait(func() -> bool: return _friend_list(page).get_child_count() == 1), "Accepted: the friend shows in the list")
	check_eq(_row(page, 0), ["Minh Khoa", "Phòng UIT", FriendsPage.DOT_ONLINE], "online in the shared room")
	check_eq(_text(page, "%FriendsCount"), "Bạn bè (1/50)", "and counted")
	check(await _toast(game, FriendsWiring.ACCEPTED_FORMAT % "Minh Khoa"), "with a notice")
	check_eq(game.menu_pages.friends_in_room, PackedStringArray(["Minh Khoa"]), "The map column gets the friends in the room")
	check_eq(game.minigames.basketball.versus.friend_peers, [other_net.api.get_unique_id()] as Array[int], "and the versus lobby their peers")
	game.menu_pages.fill(GameMenu.Tab.MAP)
	check_eq(str(game.game_menu.get_node("%FriendsInRoom").get_child(0).get_child(0).get(&"text")), "Minh Khoa", "The map column lists the friend")

	# Rủ chơi opens the friend's card at the places to meet; the server's word comes back as a notice and in the list.
	_head(page, 0).pressed.emit()
	await ticks(2)
	var other_meets := record(other_net.friends.meet_changed)
	(_friend_list(page).get_child(0).find_child("Meet", true, false) as Button).pressed.emit()
	var row := game.mini_card.find_child("MeetRow", true, false) as Control
	check(await _wait(func() -> bool: return row.is_visible_in_tree()), "Rủ chơi closes the menu and opens the friend's card at the places")
	(row.find_child("Spot_" + MeetRules.PIANO, true, false) as Button).pressed.emit()
	check(await _wait(func() -> bool: return other_meets.size() == 1) and str(other_meets[0][0].spot) == MeetRules.PIANO, "The invitation reaches the friend")
	check(await _toast(game, MeetWiring.SENT_FORMAT % ["Minh Khoa", "Piano"]), "and the player reads that it was sent")
	game.menu.open(GameMenu.Tab.FRIENDS)
	await ticks(2)
	check(_text(page, "%InvitesTitle") == "Lời mời đang chờ (1)" and _buttons(page.get_node("%Invites")).is_empty(), "It waits in the tab, with nothing to answer")
	# The friend's invitation while the menu is open: no card, a badge, the list; taken from there it leads the way.
	other_net.friends.meet(game.net.api.get_unique_id(), MeetRules.PIANO)
	check(await _wait(func() -> bool: return _buttons(page.get_node("%Invites")).size() == 2), "The friend's invitation shows in the open tab, to answer")
	check(not game.invite_card.visible and (game.game_menu.get_node("%Tabs") as TabBar).get_tab_icon(GameMenu.Tab.FRIENDS) != null, "without a card: only the tab's red dot")
	check(not game.invite_badge.visible, "which is the badge while the menu is open")
	check_eq(str(page.get_node("%Invites").get_child(0).get_child(0).get(&"text")), "Minh Khoa rủ bạn\nPiano · Sảnh Tòa A", "with who, what and where")
	(_buttons(page.get_node("%Invites"))[0] as Button).pressed.emit()
	check(await _wait(func() -> bool: return game.meet.is_guiding()), "Đồng ý in the tab starts the walk")
	check(game.gameplay.modes.is_exploring() and game.invite_card.mode == InviteCard.Mode.GUIDE, "with the menu closed and the card showing where to")
	var pointed := game.gameplay.guidance.meet_target() as LevelExit
	check(pointed != null and pointed.subject_id == &"door_toa_a", "The arrow points at the Tòa A door")
	(game.invite_card.get_node("%Decline") as Button).pressed.emit()
	check(not game.meet.is_guiding() and game.gameplay.guidance.meet_target() == null, "Hủy chỉ đường takes the arrow away")
	check(await _wait(func() -> bool: return other_meets.any(func(entry: Array) -> bool: return int(entry[0].state) == MeetRules.State.STOPPED)), "and the friend is told")
	# An invitation left alone while walking comes back after a menu.
	other_net.friends.meet(game.net.api.get_unique_id(), MeetRules.HERE)
	check(await _wait(func() -> bool: return game.invite_card.mode == InviteCard.Mode.INVITE), "While walking, an invitation is a card")
	game.menu.open(GameMenu.Tab.FRIENDS)
	await ticks(2)
	check(not game.invite_card.visible, "Opening the menu hides it")
	game.menu.close()
	await ticks(2)
	check(game.invite_card.visible and game.invite_card.mode == InviteCard.Mode.INVITE, "and closing it brings it back")
	game.menu.open(GameMenu.Tab.FRIENDS)
	await ticks(2)

	# The friend leaves: the list says so while the tab is open.
	other_net.disconnect_from_server()
	check(await _wait(func() -> bool: return _friend_list(page).get_child_count() == 1 and _row(page, 0)[1] == "Ngoại tuyến"), "A friend going offline updates the open tab")
	check(game.menu_pages.friends_in_room.is_empty() and game.minigames.basketball.versus.friend_peers.is_empty(), "and the room's friends")
	check(page.selected == other_account and _friend_list(page).get_child(0).find_child("Meet", true, false) == null,
			"The picked friend stays picked, and can no longer be asked to meet")
	check(await _wait(func() -> bool: return not (page.get_node("%Invites") as Control).visible), "and the invitations between the two are gone")
	(_friend_list(page).get_child(0).find_child("Remove", true, false) as Button).pressed.emit()
	(_friend_list(page).get_child(0).find_child("Remove", true, false) as Button).pressed.emit()
	check(await _wait(func() -> bool: return server.accounts.friendship(me, other_account).is_empty()), "Xóa bạn removes the friendship on the server")
	check(await _wait(func() -> bool: return _friend_list(page).get_child_count() == 0 and (page.get_node("%FriendsEmpty") as Label).visible), "and the list is empty again")

	# A request received while the tab is open: Từ chối removes it.
	var third: Dictionary = NetTestSupport.make_client(self, "Third")
	clients.append(third)
	var third_net := third.net as NetClient
	third_net.connect_to(NetTestSupport.url(server))
	await _wait(func() -> bool: return third_net.is_online())
	check(await NetTestSupport.login(self, third, "Gia Huy"), "Gia Huy logs in")
	third_net.join("Gia Huy", RoomRules.PUBLIC_CODE)
	await _wait(func() -> bool: return third_net.room != null)
	var third_account := server.login.account_of(third_net.api.get_unique_id())
	third_net.friends.send_request("Thanh Tam")
	check(await _wait(func() -> bool: return _buttons(page.get_node("%Incoming")).size() == 2), "A request received shows under Lời mời")
	check_eq(_text(page, "%IncomingCount"), "Lời mời (1/10)", "and is counted")
	var tabs := game.game_menu.get_node("%Tabs") as TabBar
	check(tabs.get_tab_icon(GameMenu.Tab.FRIENDS) != null, "The Bạn bè tab shows a dot while a request waits (P1-6)")
	check(await _toast(game, FriendsWiring.ASKED_FORMAT % "Gia Huy"), "with a notice")
	(_buttons(page.get_node("%Incoming"))[1] as Button).pressed.emit()
	check(await _wait(func() -> bool: return server.accounts.friendship(me, third_account).is_empty()), "Từ chối removes it on the server")
	check(await _wait(func() -> bool: return _buttons(page.get_node("%Incoming")).is_empty()), "and from the page")
	check(tabs.get_tab_icon(GameMenu.Tab.FRIENDS) == null, "and the dot goes")
	await tap_action(&"pause")
	check(not page.is_visible_in_tree() and game.gameplay.modes.is_exploring(), "Esc closes the tab")
	# Kết bạn on that player's card, with the page's request still on its way: each gets its own answer, and the card's
	# notice comes with the server's list.
	await _show_card(game, third_net, "Gia Huy")
	field.text = "Khong Co Ai"
	field.text_changed.emit(field.text)
	(page.get_node("%SendRequest") as Button).pressed.emit()
	add.pressed.emit()
	check(not notices.has(PlayerCardWiring.REQUEST_SENT % "Gia Huy"), "Kết bạn on a card says nothing before the server's answer")
	check(await _toast(game, PlayerCardWiring.REQUEST_SENT % "Gia Huy"), "then that the request was sent")
	check(not add.visible and not server.accounts.friendship(me, third_account).is_empty(), "with the request saved and the card showing it")
	check(field.text == "Khong Co Ai" and not (page.get_node("%SendRequest") as Button).disabled, "The page's refused request leaves its button ready")
	# The connection is lost with a request on its way: the page does not wait for its answer for ever.
	(page.get_node("%SendRequest") as Button).pressed.emit()
	game.net.disconnected.emit()
	check(field.text == "Khong Co Ai" and game.menu_pages.friends._asked.is_empty() and page._sent_name.is_empty(), "A lost connection ends the wait and keeps the name")

	game.net.disconnect_from_server()
	game.queue_free()
	NetTestSupport.cleanup(server, clients)
	await ticks(2)


## Opens the card of the room member `net` in the shell, as a click on it does.
func _show_card(game: GameShell, net: NetClient, display_name: String) -> void:
	game.player_card.show_member(net.api.get_unique_id(), display_name, Vector2(320, 180))
	check(await _wait(func() -> bool: return game.mini_card.visible), "The card of %s opens" % display_name)


func _wait(condition: Callable) -> bool:
	return await NetTestSupport.wait_until(self, condition)


## True once the shell's toast shows `text` (notices queue, each shows in turn).
func _toast(game: GameShell, text: String) -> bool:
	return await _wait(func() -> bool: return game.toast.current() == text)
