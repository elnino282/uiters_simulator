extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/moderation_test.gd
## Blocking and reporting (PD-084): the store (blocks, reports, mutes, bans, the schema 5 → 6 migration), the
## moderation CLI, then a real server and three clients: a block keeps two players' chat and friend requests apart
## until it is lifted; a report is saved with the room's chat; a muted player is told until when; a banned account
## cannot log in. Last the client: the mini card's Ẩn tin, Chặn and Báo cáo, hidden chat, and the Đã chặn list.

const MIGRATION_DB := "user://test_moderation_v5.db"
const MINI_CARD := "res://scenes/ui/mini_card.tscn"
const GAME_MENU := "res://scenes/ui/game_menu.tscn"
const CHAT_PANEL := "res://scenes/ui/chat_panel.tscn"

var server: NetServer
var clients: Array = []


func run_tests() -> void:
	_test_store()
	_test_migration()
	_test_cli()
	await _test_server()
	await _test_client()


func _test_store() -> void:
	var store := AccountStore.new()
	check(store.open(AccountStore.MEMORY), "A store in memory opens")
	var a := int(store.find_or_create("t:a", "An").id)
	var b := int(store.find_or_create("t:b", "Binh").id)
	var c := int(store.find_or_create("t:c", "Chi").id)
	check(store.add_friend_request(a, b, 1) and store.accept_friend(a, b), "A and B are friends")
	check(store.block(a, b, 10), "A blocks B")
	check(store.friendship(a, b).is_empty(), "which ends their friendship")
	check(not store.block(a, b, 11) and not store.block(a, a, 11), "A block is not saved twice, nor on oneself")
	check(store.blocks(a, b) and not store.blocks(b, a), "The block has a direction")
	check(store.block_ties(a) == [b] and store.block_ties(b) == [a] and store.block_ties(c).is_empty(), "but ties both")
	check_eq(store.blocked_by(a), [{"player_id": b, "name": "Binh"}] as Array[Dictionary], "A's list names B")
	check(not store.unblock(b, a) and store.unblock(a, b) and store.block_ties(a).is_empty(), "Only the blocker lifts it")
	var context := JSON.stringify([{"at": 100, "name": "Chi", "text": "spam spam"}])
	var id := store.add_report(a, c, ModerationRules.Reason.SPAM, "UIT", context, 120)
	check(id > 0, "A report is saved")
	var rows := store.reports()
	check(rows.size() == 1 and str(rows[0].reporter_name) == "An" and str(rows[0].target_name) == "Chi"
			and int(rows[0].reason) == ModerationRules.Reason.SPAM and str(rows[0].context_json) == context,
			"with both names, the reason and the room's chat")
	check(store.set_report_handled(id) and store.reports().is_empty() and store.reports(true).size() == 1,
			"A handled report leaves the open list, not the full one")
	check(not store.set_report_handled(999), "An unknown report is not handled")
	check(store.set_chat_muted_until(c, 500) and int(store.player(c).chat_muted_until) == 500, "A mute is saved")
	check(store.set_banned_until(c, 900) and int(store.player(c).banned_until) == 900, "and a ban")
	check(not store.set_banned_until(999, 1), "not for an account that does not exist")
	check_eq(store.find_players("bin").map(func(row: Dictionary) -> int: return int(row.id)), [b], "Accounts are found by part of the name")
	# Deleting an account (PD-100) does not lift a mute or a ban, nor hide who was reported.
	store.block(a, c, 20)
	check(store.delete_account(c, 800), "A banned account is deleted")
	check_eq(int(store.find_or_create("t:c", "Chi").id), c, "but its Google account stays tied to the ban")
	check(int(store.player(c).banned_until) == 900 and store.blocks(a, c), "which goes on, like the blocks against it")
	check(store.delete_account(c, 1000) and store.is_deleted(c), "Once the ban is over it is let go")
	check(int(store.find_or_create("t:c", "Chi").id) != c, "and the next login is a new account")
	check_eq(str(store.reports(true)[0].target_name), AccountStore.DELETED_NAME, "The report still reads")
	check(not store.delete_account(999, 1), "An unknown account is not deleted")
	store.close()


## A schema 5 file (before PD-084) opens with the new tables and columns, its accounts kept.
func _test_migration() -> void:
	var path := ProjectSettings.globalize_path(MIGRATION_DB)
	DirAccess.remove_absolute(path)
	var store := AccountStore.new()
	check(store.open(MIGRATION_DB), "A file database opens")
	var a := int(store.find_or_create("t:a", "An").id)
	store._exec("DROP TABLE blocks")
	store._exec("DROP TABLE reports")
	store._exec("ALTER TABLE players DROP COLUMN chat_muted_until")
	store._exec("ALTER TABLE players DROP COLUMN banned_until")
	store._exec("UPDATE meta SET value = '5' WHERE key = 'schema_version'")
	store.close()
	check(store.open(MIGRATION_DB), "The schema 5 file opens again")
	check_eq(store.schema_version(), AccountStore.SCHEMA_VERSION, "and is migrated to the current schema")
	check(str(store.player(a).name) == "An" and int(store.player(a).banned_until) == 0, "keeping its accounts, with the new columns")
	check(store.block(a, int(store.find_or_create("t:b", "Binh").id), 1) and store.add_report(a, a, 0, "UIT", "[]", 1) > 0,
			"and the new tables")
	store.close()
	DirAccess.remove_absolute(path)


func _test_cli() -> void:
	var store := AccountStore.new()
	store.open(AccountStore.MEMORY)
	var a := int(store.find_or_create("t:a", "An").id)
	var c := int(store.find_or_create("t:c", "Chi").id)
	var now := 1_800_000_000
	check_eq(ModerationCli.run(store, PackedStringArray(["reports"]), now), [0, "Không có báo cáo nào."], "No reports at first")
	store.add_report(a, c, ModerationRules.Reason.HARASSMENT, "UIT", JSON.stringify([{"at": now - 60, "name": "Chi", "text": "đồ ngốc"}]), now)
	var listed: Array = ModerationCli.run(store, PackedStringArray(["reports"]), now)
	check(listed[0] == 0 and str(listed[1]).contains("An (%d) báo cáo Chi (%d)" % [a, c]) and str(listed[1]).contains("Quấy rối")
			and str(listed[1]).contains("Chi: đồ ngốc"), "reports lists who, whom, why and the chat (%s)" % listed[1])
	var mute: Array = ModerationCli.run(store, PackedStringArray(["mute", str(c), "2"]), now)
	check(mute[0] == 0 and int(store.player(c).chat_muted_until) == now + 7200, "mute 2 mutes for two hours")
	check(ModerationCli.run(store, PackedStringArray(["unmute", str(c)]), now)[0] == 0 and int(store.player(c).chat_muted_until) == 0, "unmute lifts it")
	check(ModerationCli.run(store, PackedStringArray(["ban", str(c), "3"]), now)[0] == 0 and int(store.player(c).banned_until) == now + 3 * 86400, "ban 3 bans for three days")
	check(ModerationCli.run(store, PackedStringArray(["unban", str(c)]), now)[0] == 0 and int(store.player(c).banned_until) == 0, "unban lifts it")
	check(str(ModerationCli.run(store, PackedStringArray(["find", "chi"]), now)[1]).begins_with("%d  Chi" % c), "find gives the account id")
	check(ModerationCli.run(store, PackedStringArray(["done", "1"]), now)[0] == 0 and store.reports().is_empty(), "done closes a report")
	var rude := int(store.find_or_create("t:r", "Lan vcl").id)
	check_eq(ModerationCli.run(store, PackedStringArray(["rename", str(rude)]), now), [0, "Đổi tên tài khoản %d thành Sinh viên %d" % [rude, rude]], "rename gives the default name")
	check(str(store.player(rude).name) == "Sinh viên %d" % rude and RoomRules.is_valid_name(str(store.player(rude).name))
			and RoomRules.is_allowed_name(str(store.player(rude).name), ChatRules.load_words()), "which is saved and a name the server accepts")
	check(ModerationCli.run(store, PackedStringArray(["rename", "999"]), now)[0] == 1 and ModerationCli.run(store, PackedStringArray(["rename"]), now)[0] == 2,
			"rename of an unknown account is an error, without one it shows the usage")
	check(ModerationCli.run(store, PackedStringArray(["mute", "999", "1"]), now)[0] == 1, "An unknown account is an error")
	check(ModerationCli.run(store, PackedStringArray(["mute", str(c)]), now) == [2, ModerationCli.USAGE], "A command without its number shows the usage")
	check(ModerationCli.run(store, PackedStringArray(), now)[0] == 2, "and so does no command")
	check_eq(ModerationCli._command(PackedStringArray(["--db", "/data/uiters.db", "ban", "4", "1"])), PackedStringArray(["ban", "4", "1"]), "--db and its file are not part of the command")
	check_eq(ModerationCli._command(PackedStringArray(["--db", "/data/uiters.db", "--mod", "reports"])), PackedStringArray(["reports"]), "nor is --mod")
	store.close()
	_test_server_binary()


## The server binary runs a command with `-- --mod` and quits before listening (an exported build ignores --script,
## so this is the path deploy/ctl.sh uses): run the real server scene in a child process.
func _test_server_binary() -> void:
	var path := ProjectSettings.globalize_path(MIGRATION_DB.replace("v5", "cli"))
	DirAccess.remove_absolute(path)
	var store := AccountStore.new()
	store.open(path)
	var a := int(store.find_or_create("t:a", "An").id)
	var c := int(store.find_or_create("t:c", "Chi").id)
	store.add_report(a, c, ModerationRules.Reason.SPAM, "UIT", "[]", 1_800_000_000)
	store.close()
	var output: Array = []
	var started := Time.get_ticks_msec()
	var code := OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"),
			"res://scenes/net/server_main.tscn", "--", "--port", "0", "--db", path, "--mod", "reports"], output, true)
	var text := "\n".join(PackedStringArray(output))
	check(code == 0 and text.contains("An (%d) báo cáo Chi (%d)" % [a, c]), "The server scene with --mod prints the reports and exits 0 (code %d)" % code)
	check(not text.contains("listening on port") and Time.get_ticks_msec() - started < 20000, "without starting a server")
	code = OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"),
			"res://scenes/net/server_main.tscn", "--", "--db", path, "--mod", "nonsense"], output, true)
	check_eq(code, 2, "An unknown command exits with the usage code")
	DirAccess.remove_absolute(path)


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
		(clients[i].net as NetClient).join(names[i], RoomRules.PUBLIC_CODE)
	check(await _wait(func() -> bool: return clients.all(func(c: Dictionary) -> bool: return (c.net as NetClient).room_code == RoomRules.PUBLIC_CODE)), "and joins the shared room")
	var net_a := clients[0].net as NetClient
	var net_b := clients[1].net as NetClient
	var net_c := clients[2].net as NetClient
	var peer_b := net_b.api.get_unique_id()
	var peer_c := net_c.api.get_unique_id()
	var a_chat := record(net_a.chat_received)
	var b_chat := record(net_b.chat_received)
	var c_chat := record(net_c.chat_received)
	var a_events := record(net_a.friends.event_received)
	var a_lists := record(net_a.friends.friends_received)
	var b_refusals := record(net_b.friends.refused)

	# The database cannot write the block: A is told so, and nothing between the two changes.
	var a_refusals := record(net_a.friends.refused)
	var account_a := server.login.account_of(net_a.api.get_unique_id())
	var account_b := server.login.account_of(peer_b)
	server.accounts.add_friend_request(account_a, account_b, 1)
	server.accounts._exec("CREATE TRIGGER no_blocks BEFORE INSERT ON blocks BEGIN SELECT RAISE(ABORT, 'test'); END")
	net_a.friends.block(peer_b)
	check(await _wait(func() -> bool: return not a_refusals.is_empty()), "A block that cannot be saved is refused")
	check_eq(a_refusals[0][0] if not a_refusals.is_empty() else -1, FriendRules.Refusal.NOT_SAVED, "with the reason")
	check(not a_events.any(func(e: Array) -> bool: return e[0] == "blocked") and not server.moderation.accounts_blocked(account_a, account_b), "A is not told that B is blocked")
	check(not server.accounts.friendship(account_a, account_b).is_empty(), "and what was between them stays")
	server.accounts._exec("DROP TRIGGER no_blocks")

	net_a.friends.block(peer_b)
	check(await _wait(func() -> bool: return a_events.any(func(e: Array) -> bool: return e == ["blocked", "Binh"])), "A blocks B and is told")
	check(await _wait(func() -> bool: return a_lists.any(func(e: Array) -> bool:
			return (e[0].get("blocked", []) as Array).any(func(row: Dictionary) -> bool: return str(row.name) == "Binh"))),
			"A's list names B under blocked")
	net_b.send_chat("Chào cả nhà")
	check(await _wait(func() -> bool: return c_chat.size() == 1 and b_chat.size() == 1), "B's message reaches C and B")
	await ticks(10)
	check(a_chat.is_empty(), "but not A")
	net_a.send_chat("Có ai không")
	check(await _wait(func() -> bool: return c_chat.size() == 2 and a_chat.size() == 1), "A's message reaches C and A")
	await ticks(10)
	check_eq(b_chat.size(), 1, "but not B")
	net_b.friends.send_request("An")
	check(await _wait(func() -> bool: return not b_refusals.is_empty()), "B cannot ask A to be friends")
	check_eq(b_refusals[0][0] if not b_refusals.is_empty() else -1, FriendRules.Refusal.BLOCKED, "refused as blocked")
	var b_account := server.login.account_of(peer_b)
	net_a.friends.unblock(b_account)
	check(await _wait(func() -> bool: return a_lists.size() >= 2 and (a_lists[-1][0].get("blocked", []) as Array).is_empty()), "A lifts the block")
	net_b.send_chat("Lại là mình")
	check(await _wait(func() -> bool: return a_chat.size() == 2), "and hears B again")

	net_c.send_chat("mua acc giá rẻ")
	check(await _wait(func() -> bool: return a_chat.size() == 3), "C says something")
	net_a.friends.report(peer_c, ModerationRules.Reason.SPAM)
	check(await _wait(func() -> bool: return a_events.any(func(e: Array) -> bool: return e == ["reported", "Chi"])), "A reports C and is thanked")
	var reports := server.accounts.reports()
	check(reports.size() == 1 and str(reports[0].target_name) == "Chi" and int(reports[0].reason) == ModerationRules.Reason.SPAM,
			"The report is saved against C, for spam")
	check(str(reports[0].context_json).contains("mua acc giá rẻ") and str(reports[0].room) == RoomRules.PUBLIC_CODE, "with the room's chat")
	net_a.friends.report(peer_c, 99)
	check(await _wait(func() -> bool: return server.accounts.reports().size() == 1), "A report without a known reason is not saved")

	var c_account := server.login.account_of(peer_c)
	server.accounts.set_chat_muted_until(c_account, int(Time.get_unix_time_from_system()) + 3600)
	var c_system := record(net_c.system_message)
	var before := a_chat.size()
	await _later(1.1)
	net_c.send_chat("tôi bị khóa à")
	check(await _wait(func() -> bool: return not c_system.is_empty()), "A muted player is told")
	check(str(c_system[0][0]).begins_with("Bạn bị tạm khóa chat đến") if not c_system.is_empty() else false, "until when")
	await ticks(10)
	check_eq(a_chat.size(), before, "and nobody gets the message")

	var banned := server.accounts.find_or_create("dev:dung", "Dung")
	server.accounts.set_banned_until(int(banned.id), int(Time.get_unix_time_from_system()) + 86400)
	var client_d: Dictionary = NetTestSupport.make_client(self, "ClientD")
	clients.append(client_d)
	var net_d := client_d.net as NetClient
	net_d.connect_to(NetTestSupport.url(server))
	check(await _wait(func() -> bool: return net_d.is_online()), "A fourth client connects")
	var d_refused := record(net_d.login_refused)
	net_d.login_dev("Dung")
	check(await _wait(func() -> bool: return not d_refused.is_empty()), "A banned account cannot log in")
	check_eq(d_refused[0][0] if not d_refused.is_empty() else -1, LoginRules.Refusal.BANNED, "and is told why")
	NetTestSupport.cleanup(server, clients)
	clients.clear()


func _test_client() -> void:
	var cell := Control.new()
	cell.size = Vector2(640, 360)
	root.add_child(cell)
	var card := (load(MINI_CARD) as PackedScene).instantiate() as MiniCard
	cell.add_child(card)
	await ticks(1)
	var hides := record(card.hide_toggled)
	var blocks := record(card.block_requested)
	var reports := record(card.report_requested)
	card.show_profile({"peer": 7, "name": "Chi", "major": "", "badge": 1, "friend": "none", "hidden": false}, Vector2(200, 180))
	await ticks(1)
	var hide_button := card.find_child("Hide", true, false) as Button
	var block_button := card.find_child("Block", true, false) as Button
	var report_button := card.find_child("Report", true, false) as Button
	var reasons := card.find_child("Reasons", true, false) as Control
	check(hide_button.visible and block_button.visible and report_button.visible and not reasons.visible, "The card offers Ẩn tin, Chặn and Báo cáo")
	check(MiniCard.SAFE.encloses(card.get_global_rect()), "and stays on screen (%s)" % card.get_global_rect())
	var note := card.find_child("SafetyNote", true, false) as Label
	check(note.is_visible_in_tree() and note.text == MiniCard.SAFETY_NOTE, "Two lines say how far Ẩn tin and Chặn reach")
	hide_button.pressed.emit()
	check(hides == [[7, true]] and hide_button.text == MiniCard.UNHIDE, "Ẩn tin hides the player's chat and turns into Hiện tin")
	hide_button.pressed.emit()
	check(hides.back() == [7, false] and hide_button.text == MiniCard.HIDE, "Hiện tin brings it back")
	block_button.pressed.emit()
	check(blocks.is_empty() and block_button.text == MiniCard.BLOCK_CONFIRM, "Chặn asks once more")
	block_button.pressed.emit()
	check(blocks == [[7, "Chi"]] and not card.visible, "then blocks and closes the card")
	card.show_profile({"peer": 7, "name": "Chi", "friend": "none", "hidden": true}, Vector2(200, 180))
	await ticks(1)
	check(hide_button.text == MiniCard.UNHIDE and block_button.text == MiniCard.BLOCK, "A card opened again knows the chat is hidden, and asks again before a block")
	# A friend's card writes to that friend (PD-097); anyone else's does not.
	var whisper_button := card.find_child("Whisper", true, false) as Button
	var whispers := record(card.whisper_requested)
	check(not whisper_button.visible, "Nhắn riêng is not offered to someone who is not a friend")
	card.show_profile({"peer": 7, "name": "Chi", "friend": "friend"}, Vector2(600, 180))
	await ticks(1)
	check(whisper_button.visible and MiniCard.SAFE.encloses(card.get_global_rect()), "A friend's card offers Nhắn riêng and stays on screen (%s)" % card.get_global_rect())
	whisper_button.pressed.emit()
	check(whispers == [[7, "Chi"]] and not card.visible, "which asks to write to that friend and closes the card")
	card.show_profile({"peer": 7, "name": "Chi", "friend": "none", "hidden": true}, Vector2(200, 180))
	await ticks(1)
	report_button.pressed.emit()
	check(reasons.visible and not (card.find_child("Safety", true, false) as Control).visible, "Báo cáo shows the reasons")
	check(not note.visible, "in place of the row and its lines")
	(card.find_child("Reason%d" % ModerationRules.Reason.SPAM, true, false) as Button).pressed.emit()
	check(reports == [[7, "Chi", ModerationRules.Reason.SPAM]] and not card.visible, "A reason reports and closes the card")

	# Hidden chat: nothing from that peer reaches the log or a bubble.
	var net := NetClient.new()
	cell.add_child(net)
	var panel := (load(CHAT_PANEL) as PackedScene).instantiate() as ChatPanel
	cell.add_child(panel)
	await ticks(1)
	var chat := ChatWiring.new(net, panel, null, func() -> Player: return null, func() -> LevelPresence: return null)
	chat.set_hidden(7, true)
	net.chat_received.emit(7, "Chi", "spam")
	net.chat_received.emit(8, "An", "chào")
	check_eq(panel.log_text(), "An: chào", "A hidden player's message is left out of the log")
	chat.set_hidden(7, false)
	net.chat_received.emit(7, "Chi", "xin lỗi")
	check(panel.log_text().ends_with("Chi: xin lỗi") and not chat.is_hidden(7), "and shows again once unhidden")

	var menu := (load(GAME_MENU) as PackedScene).instantiate() as GameMenu
	cell.add_child(menu)
	await ticks(1)
	var page := menu.page(GameMenu.Tab.FRIENDS) as FriendsPage
	var unblocked := record(page.unblocked)
	page.show_list({"friends": [], "incoming": [], "outgoing": []}, true)
	check(not (page.get_node("%BlockedTitle") as Control).visible, "Nobody blocked: no Đã chặn section")
	page.show_list({"friends": [], "incoming": [], "outgoing": [], "blocked": [{"id": 3, "name": "Binh"}]}, true)
	await ticks(1)
	var blocked := page.get_node("%Blocked") as Control
	check((page.get_node("%BlockedTitle") as Control).visible and blocked.visible and blocked.get_child_count() == 1, "Đã chặn lists the blocked player")
	var unblock := blocked.get_child(0).get_child(1) as Button
	check_eq(unblock.text, FriendsPage.UNBLOCK, "with Bỏ chặn")
	unblock.pressed.emit()
	check_eq(unblocked, [[3]], "which lifts the block")
	cell.free()


func _wait(condition: Callable) -> bool:
	return await NetTestSupport.wait_until(self, condition)


## Waits `seconds` of real time (the server's rate limit counts real seconds).
func _later(seconds: float) -> void:
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	await _wait(func() -> bool: return Time.get_ticks_msec() >= until)
