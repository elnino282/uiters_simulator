extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/whisper_test.gd
## Private messages between friends (chat audit P1-4): a real server and three clients: a message reaches an online
## friend in another room and comes back to its sender, filtered like room chat; nobody else gets it; a stranger, a
## blocked friend or an offline friend cannot be reached, and a too long message is refused with a reason. Then the
## chat box (PD-097): the conversations, where a line goes, the drafts that never change conversation, the private lines
## and their own unread count; and the outbox: waiting, refused, unanswered, late and cut-off messages.

const CHAT_PANEL := "res://scenes/ui/chat_panel.tscn"
## The panel background (UI_STYLE §2).
const PAPER := Color("eee5cf")

var server: NetServer
var clients: Array = []


func run_tests() -> void:
	await _test_server()
	await _test_panel()
	_test_outbox()
	await _test_sending()


func _test_server() -> void:
	server = NetTestSupport.start_server(self)
	for branch in ["A", "B", "C"]:
		var client: Dictionary = NetTestSupport.make_client(self, "Client" + branch)
		clients.append(client)
		(client.net as NetClient).connect_to(NetTestSupport.url(server))
	check(await _wait(func() -> bool: return clients.all(func(c: Dictionary) -> bool: return (c.net as NetClient).is_online())), "Three clients connect")
	var names := ["An", "Binh", "Chi"]
	for i in clients.size():
		check(await NetTestSupport.login(self, clients[i], names[i]), "%s logs in" % names[i])
	var net_a := clients[0].net as NetClient
	var net_b := clients[1].net as NetClient
	var net_c := clients[2].net as NetClient
	# B sits in a private room: friends reach each other anywhere on the server.
	net_a.join("An", RoomRules.PUBLIC_CODE)
	net_c.join("Chi", RoomRules.PUBLIC_CODE)
	net_b.create_room("Binh", false)
	check(await _wait(func() -> bool: return net_a.room != null and net_b.room != null and net_c.room != null), "A and C in UIT, B in a room of its own")
	var a := server.login.account_of(net_a.api.get_unique_id())
	var b := server.login.account_of(net_b.api.get_unique_id())
	var c := server.login.account_of(net_c.api.get_unique_id())
	check(server.accounts.add_friend_request(a, b, 1) and server.accounts.accept_friend(a, b), "A and B are friends")
	var a_got := record(net_a.friends.whisper_received)
	var b_got := record(net_b.friends.whisper_received)
	var c_got := record(net_c.friends.whisper_received)

	net_a.friends.whisper(b, "  đi ăn   không vl ", 11)
	check(await _wait(func() -> bool: return b_got.size() == 1 and a_got.size() == 1), "A writes to B, in another room")
	check_eq(b_got[0] if not b_got.is_empty() else [], [NetFriends.WHISPER_IN, a, "An", "đi ăn không ***", 0], "B gets it from A, cleaned and filtered")
	check_eq(a_got[0] if not a_got.is_empty() else [], [NetFriends.WHISPER_OUT, b, "Binh", "đi ăn không ***", 11], "A gets its own copy, to B")
	await ticks(10)
	check(c_got.is_empty(), "Nobody else gets it")
	# The answer was lost and A sends it again (PD-097): confirmed again, delivered once.
	net_a.friends.whisper(b, "  đi ăn   không vl ", 11)
	check(await _wait(func() -> bool: return a_got.size() == 2), "The same number again is confirmed again")
	await ticks(10)
	check(a_got[1] == a_got[0] and b_got.size() == 1, "and B does not get it twice")
	a_got.clear()
	net_a.friends.whisper(c, "chào", 12)
	check(await _wait(func() -> bool: return a_got.size() == 1), "A stranger cannot be written to")
	check_eq(a_got[0] if not a_got.is_empty() else [], [NetFriends.WHISPER_REFUSED, c, "", ServerFriends.WHISPER_NOT_FRIENDS, 12], "and A is told why, for that message")
	net_a.friends.whisper(b, "x".repeat(ChatRules.MAX_LENGTH + 1), 13)
	check(await _wait(func() -> bool: return a_got.size() == 2), "A too long message is refused")
	check_eq(a_got[1] if a_got.size() > 1 else [], [NetFriends.WHISPER_REFUSED, b, "", ChatRules.refusal_text(ChatRules.Refusal.TOO_LONG), 13], "with the reason")
	server.accounts.block(b, a, 2)
	server.moderation.forget(a)
	server.moderation.forget(b)
	net_a.friends.whisper(b, "còn đó không", 14)
	check(await _wait(func() -> bool: return a_got.size() == 3), "A block ends it (it also ends the friendship)")
	server.accounts.unblock(b, a)
	server.moderation.forget(a)
	server.moderation.forget(b)
	server.accounts.add_friend_request(a, b, 3)
	server.accounts.accept_friend(a, b)
	net_b.disconnect_from_server()
	await _wait(func() -> bool: return server.login.peer_of(b) == 0)
	net_a.friends.whisper(b, "alo", 15)
	check(await _wait(func() -> bool: return a_got.size() == 4), "A friend who went offline cannot be reached")
	check_eq(a_got[3][3] if a_got.size() > 3 else "", ServerFriends.WHISPER_OFFLINE, "and A is told so")
	NetTestSupport.cleanup(server, clients)
	clients.clear()


func _test_panel() -> void:
	var cell := Control.new()
	cell.size = Vector2(640, 360)
	root.add_child(cell)
	var panel := (load(CHAT_PANEL) as PackedScene).instantiate() as ChatPanel
	cell.add_child(panel)
	panel.enabled = true
	panel.set_room_name("Phòng UIT")
	await ticks(1)
	var whispers := record(panel.whisper_submitted)
	var messages := record(panel.message_submitted)
	var input := panel.get_node("%Input") as LineEdit
	panel.start_whisper(12, "Binh")
	await ticks(1)
	check(panel.is_open() and panel.whisper_target() == 12, "Nhắn riêng opens the box on that friend")
	var prefix := panel.get_node("%Prefix") as Button
	check_eq(prefix.text, "Tới Binh:", "The prefix before the field names where the line goes")
	check_eq(input.placeholder_text, ChatPanel.PRIVATE_PLACEHOLDER, "and the empty field says Tab goes back to the room")
	check(panel.get_node_or_null("%TargetBar") == null and panel.get_node_or_null("%Find") == null, "There is no row of buttons to choose it (owner, 2026-12-08)")
	input.text = "tối nay rảnh không"
	input.text_submitted.emit(input.text)
	check(whispers == [[12, "tối nay rảnh không"]] and messages.is_empty(), "Enter writes to the friend, not the room")
	check_eq(input.text, "", "and the next line is still for that friend")

	# The drafts (PD-097): room → A, A → B, A → room. What is being written never changes conversation.
	prefix.pressed.emit()
	check(panel.is_open() and panel.whisper_target() == ChatPanel.ROOM and input.has_focus(), "A press on the prefix goes back to the room, the box open and the field ready")
	check(prefix.text == "Phòng UIT:" and input.placeholder_text == ChatPanel.ROOM_PLACEHOLDER, "which the prefix and the empty field say")
	input.text = "nháp cho phòng"
	panel.select(12)
	check_eq(input.text, "", "Room → A: the room's draft does not come along")
	input.text = "nháp cho Binh"
	panel.start_whisper(13, "Chi")
	check(panel.whisper_target() == 13 and input.text == "", "A → B: nor does A's")
	input.text = "nháp cho Chi"
	panel.select(12)
	check_eq(input.text, "nháp cho Binh", "Back at A, A's draft is there")
	prefix.pressed.emit()
	check_eq(input.text, "nháp cho phòng", "A → room: the room's own draft")
	check(whispers.size() == 1 and messages.is_empty(), "and nothing was sent on the way")
	input.text_submitted.emit(input.text)
	check_eq(messages, [["nháp cho phòng"]], "The room's draft goes to the room")
	panel.select(13)
	panel.close()
	await ticks(1)
	check(panel.whisper_target() == ChatPanel.ROOM and input.text == "", "Closing goes back to the room")
	panel.open()
	check(panel.whisper_target() == ChatPanel.ROOM and prefix.text == "Phòng UIT:", "Enter always opens on the room")
	panel.select(13)
	check_eq(input.text, "nháp cho Chi", "The friend's draft waited through it")
	panel.close()

	# One log (owner, 2026-12-08): open, the room's lines and the private ones together, in the order they came; never
	# a private one on the closed box. Unread counts apart.
	var told := record(panel.private_unread_changed)
	panel.add_message("Minh Anh", "ra sân không", true, "", 7)
	panel.add_whisper(12, "Binh", "rảnh nè", false)
	panel.add_whisper(12, "Binh", "ok", true)
	await ticks(1)
	check_eq(panel.log_text(), "Minh Anh: ra sân không", "The closed box shows the room's lines only")
	var private := panel.get_node("%PrivateUnread") as Button
	check(private.visible and private.text == "1 tin riêng", "and that a private message waits, not what it says")
	check(panel.unread() == 1 and panel.private_unread() == 1 and told == [[1]], "The room's and the private count are apart; the player's own line is not counted")
	panel.open()
	await ticks(1)
	check(panel.unread() == 0 and panel.private_unread() == 0 and told.back() == [0], "The open box shows every line, so both counts clear")
	check_eq(panel.log_text(), "Minh Anh: ra sân không\n(Riêng) Binh: rảnh nè\n(Riêng) Tới Binh: ok", "The open log holds the room's and the private lines in the order they came")
	check_eq(panel.whisper_target(), ChatPanel.ROOM, "and the field still writes to the room")
	(panel.get_node("%Log") as RichTextLabel).meta_clicked.emit({"account": 12})
	check(panel.whisper_target() == 12 and prefix.text == "Tới Binh:", "The friend's name in a private line makes the field write to that friend")
	panel.add_message("Lan", "đông vui ghê", true)
	check(panel.unread() == 0 and panel.log_text().ends_with("Lan: đông vui ghê"), "A room line meanwhile shows in the same log, read")
	panel.close()
	await ticks(1)
	check_eq(panel.log_text(), "Minh Anh: ra sân không\nLan: đông vui ghê", "Closed again, only the room's lines are left on the box")
	panel.add_whisper(12, "Binh", "còn đó không", false)
	check(private.visible and panel.private_unread() == 1 and not panel.log_text().contains("còn đó"), "A private line that comes then only counts")
	private.pressed.emit()
	await ticks(1)
	check(panel.is_open() and panel.whisper_target() == 12 and panel.private_unread() == 0, "The count opens the box on that friend and clears")
	check(panel.log_text().ends_with("(Riêng) Binh: còn đó không"), "with the line in the log")
	panel.clear_log()
	check_eq(panel.log_text(), "(Riêng) Binh: rảnh nè\n(Riêng) Tới Binh: ok\n(Riêng) Binh: còn đó không", "Another room drops the room's lines, not the friends'")

	# Who can be written to: a friend who is online.
	var status := panel.get_node("%Status") as Label
	panel.set_friends({12: false})
	check(status.visible and status.text == "Binh đang ngoại tuyến, chưa gửi được", "The box says when the friend is offline")
	input.text = "alo"
	input.text_submitted.emit(input.text)
	check(input.text == "alo" and whispers.size() == 1, "and keeps the line instead of sending it")
	panel.set_friends({12: true})
	input.text_submitted.emit(input.text)
	check(not status.visible and whispers.back() == [12, "alo"] and input.text == "", "until the friend is back")
	panel.set_friends({})
	check(status.visible and status.text == ChatPanel.NOT_FRIENDS, "Someone who is no longer a friend cannot be written to")
	# Owner, 2026-12-02: #914b4b, the accent's shadow; body text needs 4.5:1 on the paper panel (UI_STYLE §8).
	var whisper := panel.get_theme_color(&"whisper_color", &"ChatLog")
	check_eq(whisper.to_html(false), "914b4b", "Private lines use the theme's whisper colour")
	check(_contrast(whisper, PAPER) >= 4.5, "The whisper colour reads as body text on the paper panel (%.2f:1)" % _contrast(whisper, PAPER))

	# Keyboard (PD-097): open, the focus goes round the box's own controls (the arrows, Shift+Tab; Tab alone in the field
	# finds a friend, chat_panel_test); closed, none of them takes the focus.
	panel.select(ChatPanel.ROOM)
	await ticks(1)
	var seen: Array[Control] = []
	var at: Control = input
	while at != null and not seen.has(at) and seen.size() < 20:
		seen.append(at)
		at = at.find_next_valid_focus()
	check(at == input and seen.size() == 4, "The focus goes field → emoji → Nói nhanh → the prefix → field (%d)" % seen.size())
	check(seen.all(func(c: Control) -> bool: return panel.is_ancestor_of(c)), "and never leaves the box")
	panel.close()
	check(panel.find_children("*", "Button", true, false).all(func(b: Button) -> bool: return b.focus_mode == Control.FOCUS_NONE), "Closed, no button can take Enter or Space from the game")
	# Touch: the box hangs from the top edge; buttons are finger-sized and leave the focus (the keyboard) to the field.
	panel.set_touch_enabled(true)
	panel.add_whisper(12, "Binh", "tới đâu rồi", false)
	await ticks(1)
	check(private.visible and private.size.y >= 44.0 and private.size.x >= 44.0,
			"The private count is a finger-sized touch target")
	check_eq(panel.get_global_rect().end.y, cell.get_global_rect().end.y - 98.0,
			"Folded private messages leave eight pixels above the 90 px thumbstick area")
	panel.open()
	await ticks(2)
	check(panel.get_global_rect().position.y == ChatPanel.TOUCH_TOP and panel.get_global_rect().end.y <= 172.0, "The open box hangs from the top edge (%s)" % panel.get_global_rect())
	check(prefix.is_visible_in_tree() and (panel.get_node("%Send") as Button).is_visible_in_tree(), "with where the line goes and Gửi in view")
	check(prefix.size.y >= ChatPanel.TOUCH_TARGET and not prefix.flat and prefix.focus_mode == Control.FOCUS_NONE, "the prefix a finger-sized button there, as no key changes where a line goes")
	check_eq(input.placeholder_text, ChatPanel.TOUCH_PLACEHOLDER, "and the empty field does not speak of Tab")
	cell.free()


func _test_outbox() -> void:
	var box := ChatOutbox.new()
	var id := box.add(ChatOutbox.ROOM, "UIT", "chào")
	var other := box.add(12, "", "riêng nè")
	check(id > 0 and other > 0 and id != other, "Each message has its own number")
	check(box.entries(ChatOutbox.ROOM).size() == 1 and box.entries(12).size() == 1, "and waits in its own conversation")
	box.expire(id, 1)
	check(box.entry(id).state == ChatOutbox.State.FAILED and box.entry(id).text == "chào", "Unanswered, it is kept as not sent")
	check_eq(box.retry(id).get("id"), id, "Sent again, it keeps its number")
	box.expire(id, 1)
	check_eq(box.entry(id).state, ChatOutbox.State.SENDING, "The first try's timer does not end the second")
	box.expire(id, 2)
	check(box.confirm(id) and box.entry(id).is_empty(), "A late confirmation clears it all the same")
	check(not box.confirm(id) and box.retry(id).is_empty(), "A second confirmation is nothing new, and there is nothing left to send")
	box.fail_all(ChatOutbox.LOST)
	check_eq(box.entry(other).get("reason"), ChatOutbox.LOST, "A lost connection keeps what was being sent")
	var room := box.add(ChatOutbox.ROOM, "UIT", "cho phòng UIT")
	box.enter_room("UIT")
	check(not box.entry(room).is_empty(), "The same room again keeps its messages")
	box.enter_room("ABC234")
	check(box.entry(room).is_empty() and not box.entry(other).is_empty(), "Another room never gets them; a friend's stay")
	box.drop(other)
	check(box.entries(12).is_empty(), "Bỏ drops a message")


## The box and its wiring, without a server: nothing is lost when a line cannot be sent.
func _test_sending() -> void:
	var cell := Control.new()
	cell.size = Vector2(640, 360)
	root.add_child(cell)
	var panel := (load(CHAT_PANEL) as PackedScene).instantiate() as ChatPanel
	var net := NetClient.new()
	for node in [panel, net]:
		cell.add_child(node)
	await ticks(1)
	var chat := ChatWiring.new(net, panel, null, func() -> Player: return null, func() -> LevelPresence: return null)
	var input := panel.get_node("%Input") as LineEdit
	var failed := panel.get_node("%Failed") as Control
	panel.open()
	input.text = "có ai không"
	input.text_submitted.emit(input.text)
	await ticks(1)
	check(failed.is_visible_in_tree() and panel.log_text() == "Chưa gửi: có ai không", "Offline, the line stays on the box as not sent")
	check((panel.get_node("%FailedLabel") as Label).text.contains(ChatOutbox.LOST), "with the reason")
	var id := int(chat.outbox.entries(ChatOutbox.ROOM)[0].id)
	chat.outbox.retry(id)
	await ticks(1)
	check(not failed.visible and panel.log_text() == "Đang gửi: có ai không", "Sent again, it waits")
	net.chat_confirmed.emit(id)
	net.chat_received.emit(1, "An", "có ai không")
	check_eq(panel.log_text(), "An: có ai không", "Confirmed, only the line itself is left")
	net.chat_refused.emit(id, "Gửi chậm lại: mỗi giây một tin")
	check_eq(panel.log_text(), "An: có ai không", "A refusal after that changes nothing")
	panel.start_whisper(12, "Binh")
	input.text = "riêng nè"
	input.text_submitted.emit(input.text)
	check(panel.log_text() == "An: có ai không\nChưa gửi: (Riêng) Tới Binh: riêng nè" and failed.visible, "A private line waits under the log, named with the friend it is for")
	panel.select(ChatPanel.ROOM)
	check(panel.log_text().ends_with("Chưa gửi: (Riêng) Tới Binh: riêng nè") and failed.visible, "and stays in view when the field writes to the room again")
	(panel.get_node("%Drop") as Button).pressed.emit()
	check(panel.log_text() == "An: có ai không" and not failed.visible, "Bỏ drops it")
	check_eq(ChatWiring.room_name("UIT"), "Phòng UIT", "The shared room's name")
	check_eq(ChatWiring.room_name("UIT2"), "Phòng UIT 2", "an overflow room's")
	check_eq(ChatWiring.room_name("ABC234"), "Phòng riêng", "a private room's, without its code")
	cell.free()


## WCAG contrast ratio of two opaque colours.
static func _contrast(a: Color, b: Color) -> float:
	var la := _luminance(a)
	var lb := _luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


static func _luminance(c: Color) -> float:
	var lin := c.srgb_to_linear()
	return 0.2126 * lin.r + 0.7152 * lin.g + 0.0722 * lin.b


func _wait(condition: Callable) -> bool:
	return await NetTestSupport.wait_until(self, condition)
