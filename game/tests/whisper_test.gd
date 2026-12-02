extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/whisper_test.gd
## Private messages between friends (chat audit P1-4): a real server and three clients: a message reaches an online
## friend in another room and comes back to its sender, filtered like room chat; nobody else gets it; a stranger, a
## blocked friend or an offline friend cannot be reached, and a too long message is refused with a reason. Then the
## chat box: writing to a friend, the tag over the field, the private lines and their unread count.

const CHAT_PANEL := "res://scenes/ui/chat_panel.tscn"
## The panel background (UI_STYLE §2).
const PAPER := Color("eee5cf")

var server: NetServer
var clients: Array = []


func run_tests() -> void:
	await _test_server()
	await _test_panel()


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
	var a_refused := record(net_a.friends.refused)

	net_a.friends.whisper(b, "  đi ăn   không vl ")
	check(await _wait(func() -> bool: return b_got.size() == 1 and a_got.size() == 1), "A writes to B, in another room")
	check_eq(b_got[0] if not b_got.is_empty() else [], [NetFriends.WHISPER_IN, "An", "đi ăn không ***"], "B gets it from A, cleaned and filtered")
	check_eq(a_got[0] if not a_got.is_empty() else [], [NetFriends.WHISPER_OUT, "Binh", "đi ăn không ***"], "A gets its own copy, to B")
	await ticks(10)
	check(c_got.is_empty(), "Nobody else gets it")
	net_a.friends.whisper(c, "chào")
	check(await _wait(func() -> bool: return a_refused.size() == 1), "A stranger cannot be written to")
	net_a.friends.whisper(b, "x".repeat(ChatRules.MAX_LENGTH + 1))
	check(await _wait(func() -> bool: return a_got.size() == 2), "A too long message is refused")
	check_eq(a_got[1] if a_got.size() > 1 else [], [NetFriends.WHISPER_REFUSED, "", ChatRules.refusal_text(ChatRules.Refusal.TOO_LONG)], "with the reason")
	server.accounts.block(b, a, 2)
	server.moderation.forget(a)
	server.moderation.forget(b)
	net_a.friends.whisper(b, "còn đó không")
	check(await _wait(func() -> bool: return a_refused.size() == 2), "A block ends it (it also ends the friendship)")
	server.accounts.unblock(b, a)
	server.moderation.forget(a)
	server.moderation.forget(b)
	server.accounts.add_friend_request(a, b, 3)
	server.accounts.accept_friend(a, b)
	net_b.disconnect_from_server()
	await _wait(func() -> bool: return server.login.peer_of(b) == 0)
	net_a.friends.whisper(b, "alo")
	check(await _wait(func() -> bool: return a_got.size() == 3), "A friend who went offline cannot be reached")
	check_eq(a_got[2][2] if a_got.size() > 2 else "", ServerFriends.WHISPER_OFFLINE, "and A is told so")
	NetTestSupport.cleanup(server, clients)
	clients.clear()


func _test_panel() -> void:
	var cell := Control.new()
	cell.size = Vector2(640, 360)
	root.add_child(cell)
	var panel := (load(CHAT_PANEL) as PackedScene).instantiate() as ChatPanel
	cell.add_child(panel)
	await ticks(1)
	var whispers := record(panel.whisper_submitted)
	var messages := record(panel.message_submitted)
	var tag := panel.get_node("%WhisperTag") as Label
	panel.start_whisper(12, "Binh")
	await ticks(1)
	check(panel.is_open() and tag.visible and tag.text.contains("Binh"), "Nhắn riêng opens the box with a tag naming the friend")
	var input := panel.get_node("%Input") as LineEdit
	input.text = "tối nay rảnh không"
	input.text_submitted.emit(input.text)
	check(whispers == [[12, "tối nay rảnh không"]] and messages.is_empty(), "Enter writes to the friend, not the room")
	panel.close()
	await ticks(1)
	check(panel.whisper_target() == 0 and not tag.visible, "Closing ends it")
	panel.open()
	input.text = "chào cả phòng"
	input.text_submitted.emit(input.text)
	check(messages == [["chào cả phòng"]], "and the box writes to the room again")
	# A click on the tag goes back to the room's chat and keeps the box open (UX audit 2026-12-02).
	panel.start_whisper(12, "Binh")
	await ticks(1)
	check_eq(tag.text, ChatPanel.WHISPER_TAG_FORMAT % "Binh", "The tag says a click goes back to the room")
	check(tag.get_line_count() <= 2 and panel.get_global_rect().end.x <= 640.0, "and wraps inside the open box (%d rows)" % tag.get_line_count())
	check(tag.mouse_filter == Control.MOUSE_FILTER_STOP and tag.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND, "and takes clicks")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	tag.gui_input.emit(click)
	await ticks(1)
	check(panel.is_open() and panel.whisper_target() == 0 and not tag.visible, "Clicking the tag ends the private message, the box stays open")
	input.text = "về phòng"
	input.text_submitted.emit(input.text)
	check_eq(messages.size(), 2, "and the next line goes to the room")
	panel.close()
	panel.add_whisper("Binh", "rảnh nè", false)
	panel.add_whisper("Binh", "ok", true)
	check(panel.log_text().ends_with("Binh (riêng): rảnh nè\nTới Binh: ok"), "Private lines read who to whom")
	check_eq(panel.unread(), 1, "A private message received counts as unread, the player's own does not")
	# Owner, 2026-12-02: #914b4b, the accent's shadow; body text needs 4.5:1 on the paper panel (UI_STYLE §8).
	var whisper := panel.get_theme_color(&"whisper_color", &"ChatLog")
	check_eq(whisper.to_html(false), "914b4b", "Private lines use the theme's whisper colour")
	check_eq(tag.get_theme_color(&"font_color").to_html(false), "914b4b", "and so does the tag")
	check(_contrast(whisper, PAPER) >= 4.5, "The whisper colour reads as body text on the paper panel (%.2f:1)" % _contrast(whisper, PAPER))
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
