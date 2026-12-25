extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/moderation_test.gd
## Blocking and reporting (PD-084): the store (blocks, reports, mutes, bans, the schema 5 → 6 migration), the
## moderation CLI, then a real server and three clients: a block keeps two players' chat and friend requests apart
## until it is lifted; a report is saved with the room's chat; a muted player is told until when; a banned account
## cannot log in. OPS-02: reports of the same pair merge, open reports are capped, a ban ends an online player's
## connection at the next check and stops its invitations meanwhile; wipe-scores clears the leaderboards. SEC-L7: a
## friend's private messages are reported from the Bạn bè tab with their words before the filter, the room's context
## keeps them too, private messages leave the server's memory after an hour, a stranger cannot be reported that way and
## handled reports are deleted after 180 days. SEC-L6: deleted accounts are written beside the database and deleted
## again after a restore. Last the client: the mini card's Ẩn tin, Chặn and Báo cáo, hidden chat, and the Đã chặn list.

const MIGRATION_DB := "user://test_moderation_v5.db"
const MINI_CARD := "res://scenes/ui/mini_card.tscn"
const GAME_MENU := "res://scenes/ui/game_menu.tscn"
const CHAT_PANEL := "res://scenes/ui/chat_panel.tscn"
const DELETED_FILE := "user://test_moderation_deleted_accounts.txt"

var server: NetServer
var clients: Array = []


func run_tests() -> void:
	_test_store()
	_test_migration()
	_test_cli()
	_test_report_cleanup()
	_test_deleted_accounts()
	await _test_server()
	await _test_whisper_reports()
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
	check_eq(store.restrictions(c), {"chat_muted_until": 500, "banned_until": store.player(c).banned_until}, "restrictions() reads the two dates alone")
	check_eq(store.restrictions(987654), {}, "and nothing for an unknown player")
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
## SEC-L7: ServerCleanup deletes the handled reports made more than HANDLED_REPORT_KEEP_SECONDS ago; open reports and
## recent handled ones stay.
func _test_report_cleanup() -> void:
	var store := AccountStore.new()
	store.open(AccountStore.MEMORY)
	var a := int(store.find_or_create("t:a", "An").id)
	var b := int(store.find_or_create("t:b", "Binh").id)
	var now := 1_900_000_000
	var keep := ModerationRules.HANDLED_REPORT_KEEP_SECONDS
	var old_handled := store.add_report(a, b, ModerationRules.Reason.SPAM, "UIT", "[]", now - keep - 1)
	var old_open := store.add_report(a, b, ModerationRules.Reason.SPAM, "UIT", "[]", now - keep - 1)
	var new_handled := store.add_report(a, b, ModerationRules.Reason.SPAM, "UIT", "[]", now - keep + 60)
	store.set_report_handled(old_handled)
	store.set_report_handled(new_handled)
	var cleanup := ServerCleanup.new(store)
	cleanup.run(now)
	check_eq(store.reports(true).map(func(row: Dictionary) -> int: return int(row.id)), [old_open, new_handled],
			"The hourly clean-up deletes a handled report older than 180 days, not an open one or a recent one (SEC-L7)")
	store.close()


## SEC-L6: DeletedAccounts writes each deletion beside the database and, at a start, deletes again an account a restored
## backup brought back, only if it still has the google_sub it was deleted with.
func _test_deleted_accounts() -> void:
	var path := ProjectSettings.globalize_path(DELETED_FILE)
	DirAccess.remove_absolute(path)
	var store := AccountStore.new()
	store.open(AccountStore.MEMORY)
	var a := int(store.find_or_create("t:a", "An").id)
	var b := int(store.find_or_create("t:b", "Binh").id)
	var c := int(store.find_or_create("t:c", "Chi").id)
	check_eq(DeletedAccounts.reapply(path, store, 100), 0, "Without the file nothing is deleted")
	check(DeletedAccounts.record(path, a, "t:a", 100) and DeletedAccounts.record(path, b, "t:someone-else", 100),
			"Two deletions are written to the file")
	check(not FileAccess.get_file_as_string(path).contains("t:a"), "which keeps a hash of the google_sub, not the google_sub")
	# As after a restore: the accounts are still in the database.
	check_eq(DeletedAccounts.reapply(path, store, 200), 1, "At a start the restored account is deleted again")
	check(store.is_deleted(a) and not store.is_deleted(b) and not store.is_deleted(c),
			"only the one whose google_sub matches: an id handed out again to someone else stays")
	check_eq(DeletedAccounts.reapply(path, store, 300), 0, "The next start finds nothing to do")
	store.set_banned_until(c, 10_000)
	store.delete_account(c, 400)
	DeletedAccounts.record(path, c, "t:c", 400)
	check_eq(DeletedAccounts.reapply(path, store, 500), 0, "A banned account deleted with its google_sub kept is not deleted again and again")
	check(not DeletedAccounts.record("", a, "t:a", 1), "No path, nothing written")
	store.close()
	DirAccess.remove_absolute(path)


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
	# wipe-scores (OPS-02): the account's rounds and versus rating leave the leaderboards; the others' stay.
	store.add_score(c, "shootout", 12, 1.0, "{}", now)
	store.add_score(c, "piano", 900, 0.9, "{}", now, "song")
	store.add_score(a, "shootout", 5, 1.0, "{}", now)
	store._exec("INSERT INTO ratings (player_id, game, rating, wins, losses, updated_at) VALUES (?, 'pool', 1300, 1, 0, ?)", [c, now])
	check_eq(store.board("shootout", 0, 5).size(), 2, "Two players are on the shootout leaderboard")
	check_eq(ModerationCli.run(store, PackedStringArray(["wipe-scores", str(c), "shootout"]), now),
			[0, "Đã xóa 1 lượt chơi và 0 hạng đấu của tài khoản %d (shootout)" % c], "wipe-scores with a game says what went")
	var shootout := store.board("shootout", 0, 5)
	check(shootout.size() == 1 and int(shootout[0].player_id) == a, "Only the other player stays on that leaderboard")
	check(store.board("piano", 0, 5, "song").size() == 1 and store.rating_board("pool", 5).size() == 1, "and the account's other games stay")
	check_eq(ModerationCli.run(store, PackedStringArray(["wipe-scores", str(c)]), now),
			[0, "Đã xóa 1 lượt chơi và 1 hạng đấu của tài khoản %d (mọi trò chơi)" % c], "wipe-scores without a game takes every game")
	check(store.board("piano", 0, 5, "song").is_empty() and store.rating_board("pool", 5).is_empty(), "the rating leaderboard too")
	# Nothing to remove (a mistyped game, or an account without scores) is an error, not "removed 0" (owner's review).
	store.add_score(a, "piano", 700, 0.7, "{}", now, "song")
	check_eq(ModerationCli.run(store, PackedStringArray(["wipe-scores", str(a), "shootuot"]), now),
			[1, "Không có điểm nào của tài khoản %d (shootuot) để xóa" % a], "wipe-scores with a mistyped game says nothing was found")
	check_eq(ModerationCli.run(store, PackedStringArray(["wipe-scores", str(c)]), now),
			[1, "Không có điểm nào của tài khoản %d (mọi trò chơi) để xóa" % c], "and so does an account with no scores left")
	check(store.board("shootout", 0, 5).size() == 1 and store.board("piano", 0, 5, "song").size() == 1, "and the other player's scores stay")
	check(ModerationCli.run(store, PackedStringArray(["wipe-scores", "999"]), now)[0] == 1
			and ModerationCli.run(store, PackedStringArray(["wipe-scores"]), now)[0] == 2, "An unknown account is an error, none shows the usage")
	check(ModerationCli.run(store, PackedStringArray(["mute", "999", "1"]), now)[0] == 1, "An unknown account is an error")
	check(ModerationCli.run(store, PackedStringArray(["mute", str(c)]), now) == [2, ModerationCli.USAGE], "A command without its number shows the usage")
	check(ModerationCli.run(store, PackedStringArray(), now)[0] == 2, "and so does no command")
	var merged := ModerationRules.merge_context(JSON.parse_string(JSON.stringify([{"at": 5, "name": "Chi", "text": "a"}])),
			[{"at": 5, "name": "Chi", "text": "a"}, {"at": 6, "name": "Chi", "text": "b"}])
	check(merged.size() == 2 and str(merged[1].text) == "b", "A merged report keeps each line once, read back or not (%s)" % [merged])
	var long_lines: Array = []
	for i in ModerationRules.MERGED_LINES + 5:
		long_lines.append({"at": i, "name": "Chi", "text": str(i)})
	var capped_lines := ModerationRules.merge_context([], long_lines)
	check(capped_lines.size() == ModerationRules.MERGED_LINES and int(capped_lines[0].at) == 5, "and at most MERGED_LINES, the latest")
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
	expect_error("SQL error: test")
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
	var told: Array[int] = []
	server.moderation.report_saved = func(reason: int) -> void: told.append(reason)
	net_a.friends.report(peer_c, ModerationRules.Reason.SPAM)
	check(await _wait(func() -> bool: return a_events.any(func(e: Array) -> bool: return e == ["reported", "Chi"])), "A reports C and is thanked")
	check_eq(told, [ModerationRules.Reason.SPAM] as Array[int], "The new report is told to the Discord feed (PD-116)")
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
	# A returning player logs in with the session the browser kept; the refusal closed the connection (AccountLock).
	check(await _wait(func() -> bool: return not net_d.is_online()), "The refused client leaves")
	net_d.connect_to(NetTestSupport.url(server))
	check(await _wait(func() -> bool: return net_d.is_online()), "and connects again")
	var kept_at := int(Time.get_unix_time_from_system())
	server.accounts.create_session(int(banned.id), "kept".sha256_text(), kept_at + 86400, kept_at)
	net_d.login_session("kept")
	check(await _wait(func() -> bool: return d_refused.size() == 2) and d_refused[1][0] == LoginRules.Refusal.BANNED,
			"nor with the session it kept (%s)" % [d_refused])

	# OPS-02, on a fake clock: ten reports in a row of the same player make one row; a reporter has at most
	# MAX_OPEN_REPORTS open reports (one that joins an open row still counts).
	var up := [10000.0]
	var unix := [int(Time.get_unix_time_from_system())]
	server.moderation.uptime = func() -> float: return up[0]
	server.moderation.clock = func() -> int: return unix[0]
	var peer_a := net_a.api.get_unique_id()
	for row: Dictionary in server.accounts.reports():
		server.accounts.set_report_handled(int(row.id))
	var thanked := func() -> int: return a_events.filter(func(e: Array) -> bool: return e[0] == "reported").size()
	var pair_rows := func() -> Array: return server.accounts.reports().filter(func(row: Dictionary) -> bool:
			return int(row.reporter) == account_a and int(row.target) == b_account)
	await _later(1.1)
	net_b.send_chat("câu một")
	check(await _wait(func() -> bool: return a_chat.any(func(e: Array) -> bool: return e[2] == "câu một")), "B says something")
	for i in 10:
		var before_thanks: int = thanked.call()
		up[0] += 31.0
		unix[0] += 31
		net_a.friends.report(peer_b, ModerationRules.Reason.HARASSMENT)
		check(await _wait(func() -> bool: return thanked.call() == before_thanks + 1), "Report %d of B is taken" % (i + 1))
		if i == 0:
			await _later(1.1)
			net_b.send_chat("câu hai")
			check(await _wait(func() -> bool: return a_chat.any(func(e: Array) -> bool: return e[2] == "câu hai")), "B says more")
	var rows: Array = pair_rows.call()
	check_eq(rows.size(), 1, "Ten reports of B in five minutes make one row")
	check_eq(told.size(), 2, "and are told once: a report that joins an open row is not a new one")
	check(not rows.is_empty() and str(rows[0].context_json).contains("câu một") and str(rows[0].context_json).contains("câu hai"),
			"which keeps the chat of the first report and takes the later lines")
	var kept_lines: Array = JSON.parse_string(str(rows[0].context_json)) if not rows.is_empty() else []
	check_eq(kept_lines.filter(func(line: Dictionary) -> bool: return str(line.text) == "câu một").size(), 1, "each line once")
	up[0] += 31.0
	unix[0] += ModerationRules.MERGE_SECONDS
	net_a.friends.report(peer_b, ModerationRules.Reason.HARASSMENT)
	check(await _wait(func() -> bool: return (pair_rows.call() as Array).size() == 2), "Ten minutes after the first, a report makes a new row")
	for i in ModerationRules.MAX_OPEN_REPORTS - 2:
		server.accounts.add_report(account_a, int(banned.id), ModerationRules.Reason.SPAM, "UIT", "[]", unix[0])
	var capped := record(net_a.friends.refused)
	up[0] += 31.0
	net_a.friends.report(peer_c, ModerationRules.Reason.SPAM)
	check(await _wait(func() -> bool: return not capped.is_empty()), "A reporter with %d open reports is refused" % ModerationRules.MAX_OPEN_REPORTS)
	check(capped == [[FriendRules.Refusal.TOO_MANY_REPORTS]] and server.accounts.open_report_count(account_a) == ModerationRules.MAX_OPEN_REPORTS,
			"and nothing is saved")
	# The refusal says why: the open reports, not "send more slowly" (owner's review of #275).
	var cap_text := FriendRules.refusal_text(capped[0][0] if not capped.is_empty() else FriendRules.Refusal.NONE)
	check(cap_text.contains("báo cáo") and cap_text.contains(str(ModerationRules.MAX_OPEN_REPORTS)),
			"The capped reporter is told about the %d open reports (%s)" % [ModerationRules.MAX_OPEN_REPORTS, cap_text])
	var thanks: int = thanked.call()
	up[0] += 31.0
	net_a.friends.report(peer_b, ModerationRules.Reason.HARASSMENT)
	check(await _wait(func() -> bool: return thanked.call() == thanks + 1), "A report that joins an open row is still taken")
	check_eq(server.accounts.open_report_count(account_a), ModerationRules.MAX_OPEN_REPORTS, "without a new row")

	# OPS-02: C is banned while online. Until the next check it may still be there, but invites nobody and cannot
	# whisper; the check ends its connection, and it cannot log in again.
	up[0] += 100.0
	await ticks(3)
	var checked_at: float = up[0]
	var now := int(Time.get_unix_time_from_system())
	server.accounts.set_chat_muted_until(c_account, 0)
	server.accounts.add_friend_request(c_account, account_a, 1)
	server.accounts.accept_friend(c_account, account_a)
	server.accounts.set_banned_until(c_account, now + 86400)
	server.moderation.clock = func() -> int: return now
	var c_refusals := record(net_c.friends.refused)
	var c_meets := record(net_c.friends.meet_changed)
	var c_whispers := record(net_c.friends.whisper_received)
	var a_meets := record(net_a.friends.meet_changed)
	var a_whispers := record(net_a.friends.whisper_received)
	net_c.friends.send_request("Binh")
	check(await _wait(func() -> bool: return not c_refusals.is_empty()), "A banned player still online cannot ask for a friend")
	check_eq(c_refusals[0][0] if not c_refusals.is_empty() else -1, FriendRules.Refusal.BLOCKED, "refused like a block")
	check(server.accounts.friendship(c_account, b_account).is_empty(), "and nothing is saved")
	net_c.friends.meet(peer_a, MeetRules.HERE)
	check(await _wait(func() -> bool: return not c_meets.is_empty()), "nor ask to meet")
	check(not c_meets.is_empty() and int(c_meets[0][0].state) == MeetRules.State.REFUSED and int(c_meets[0][0].reason) == FriendRules.Refusal.BLOCKED,
			"refused like a block")
	net_c.friends.whisper(account_a, "chào", 9001)
	check(await _wait(func() -> bool: return not c_whispers.is_empty()), "nor whisper to a friend")
	check(not c_whispers.is_empty() and int(c_whispers[0][0]) == NetFriends.WHISPER_REFUSED and str(c_whispers[0][3]).begins_with("Bạn bị tạm khóa chat đến"),
			"refused as muted until the ban ends")
	check(server.match_hub.basketball.banned.call(peer_c) and not server.match_hub.basketball.banned.call(peer_a),
			"and the courts send no match invitation from it")
	await ticks(10)
	check(a_meets.is_empty() and a_whispers.is_empty(), "A gets none of it")
	up[0] = checked_at + ModerationRules.BAN_CHECK_SECONDS - 1.0
	await ticks(10)
	check(server.login.is_logged_in(peer_c) and net_c.is_online(), "Before the next check C is still there")
	up[0] = checked_at + ModerationRules.BAN_CHECK_SECONDS
	check(await _wait(func() -> bool: return not net_c.is_online() and not server.login.is_logged_in(peer_c)),
			"The check a minute later ends C's connection")
	check(server.login.is_logged_in(peer_a) and net_a.is_online(), "and nobody else's")
	# A fresh client, as the game's own lets go of the old room on a lost connection (ConnectionWiring).
	var client_e: Dictionary = NetTestSupport.make_client(self, "ClientE")
	clients.append(client_e)
	var net_e := client_e.net as NetClient
	net_e.connect_to(NetTestSupport.url(server))
	check(await _wait(func() -> bool: return net_e.is_online()), "C connects again")
	var c_login := record(net_e.login_refused)
	net_e.login_dev("Chi")
	check(await _wait(func() -> bool: return not c_login.is_empty()), "but cannot log in")
	check_eq(c_login[0][0] if not c_login.is_empty() else -1, LoginRules.Refusal.BANNED, "while the ban runs")
	NetTestSupport.cleanup(server, clients)
	clients.clear()


## SEC-L7 with a real server: A reports the private messages of its friend B from the Bạn bè tab's channel; the report
## keeps them as said (before the word filter), under the room WHISPER_ROOM. The room's own context keeps words before
## the filter too. A stranger with no tie cannot be reported that way. After an hour of silence the private messages
## leave the server's memory. SEC-L6: deleting an account through the server writes it to the deleted accounts' file.
func _test_whisper_reports() -> void:
	server = NetTestSupport.start_server(self)
	server.deleted_accounts_path = ProjectSettings.globalize_path(DELETED_FILE)
	DirAccess.remove_absolute(server.deleted_accounts_path)
	for branch in ["A", "B"]:
		var client: Dictionary = NetTestSupport.make_client(self, "Client" + branch)
		clients.append(client)
		(client.net as NetClient).connect_to(NetTestSupport.url(server))
	check(await _wait(func() -> bool: return clients.all(func(c: Dictionary) -> bool: return (c.net as NetClient).is_online())), "Two clients connect")
	var names := ["An", "Binh"]
	for i in clients.size():
		check(await NetTestSupport.login(self, clients[i], names[i]), "%s logs in" % names[i])
		(clients[i].net as NetClient).join(names[i], RoomRules.PUBLIC_CODE)
	check(await _wait(func() -> bool: return clients.all(func(c: Dictionary) -> bool: return (c.net as NetClient).room_code == RoomRules.PUBLIC_CODE)), "and joins the shared room")
	var net_a := clients[0].net as NetClient
	var net_b := clients[1].net as NetClient
	var account_a := server.login.account_of(net_a.api.get_unique_id())
	var account_b := server.login.account_of(net_b.api.get_unique_id())
	server.accounts.add_friend_request(account_a, account_b, 1)
	server.accounts.accept_friend(account_a, account_b)
	var word := server.chat.words[0] if not server.chat.words.is_empty() else ""
	check(not word.is_empty(), "The server has a blocked word list (%s…)" % word.left(1))
	var a_whispers := record(net_a.friends.whisper_received)
	var a_events := record(net_a.friends.event_received)
	var a_refusals := record(net_a.friends.refused)
	net_b.friends.whisper(account_a, "đồ %s" % word, 1)
	check(await _wait(func() -> bool: return not a_whispers.is_empty()), "B whispers to A")
	check(not a_whispers.is_empty() and not str(a_whispers[0][3]).contains(word), "A reads it with the word hidden")
	net_a.friends.report_whispers(account_b, ModerationRules.Reason.HARASSMENT)
	check(await _wait(func() -> bool: return a_events.any(func(e: Array) -> bool: return e == ["reported", "Binh"])),
			"A reports B's private messages and is thanked")
	var rows := server.accounts.reports()
	check(rows.size() == 1 and int(rows[0].target) == account_b and str(rows[0].room) == ModerationRules.WHISPER_ROOM,
			"The report is saved against B, from private messages")
	check(not rows.is_empty() and str(rows[0].context_json).contains("đồ %s" % word),
			"with the message as B said it, so the owner reads the hidden word")

	net_a.send_chat("ê %s" % word)
	check(await _wait(func() -> bool: return not server.chat.history(RoomRules.PUBLIC_CODE).is_empty()), "A says something in the room")
	var said: Array = server.chat.history(RoomRules.PUBLIC_CODE)
	check(not said.is_empty() and str(said[-1].text) == "ê %s" % word, "The room's context for a report keeps it before the filter too")

	var stranger := int(server.accounts.find_or_create("dev:la", "Người lạ").id)
	net_a.friends.report_whispers(stranger, ModerationRules.Reason.SPAM)
	check(await _wait(func() -> bool: return not a_refusals.is_empty()), "A player with no tie to A cannot be reported from the tab")
	check(a_refusals == [[FriendRules.Refusal.UNKNOWN_PLAYER]] and server.accounts.reports(true).size() == 1, "and nothing is saved")

	var unix := [int(Time.get_unix_time_from_system())]
	server.friends.clock = func() -> int: return unix[0]
	check(not server.friends.whispers_between(account_b, account_a).is_empty(), "The private messages are in the server's memory")
	unix[0] += ModerationRules.WHISPER_KEEP_SECONDS + 1
	check(server.friends.whispers_between(account_a, account_b).is_empty(), "and leave it an hour after the last one")

	net_b.delete_account()
	check(await _wait(func() -> bool: return server.accounts.is_deleted(account_b)), "B deletes its account")
	var lines := FileAccess.get_file_as_string(server.deleted_accounts_path).split("\n", false)
	check(lines.size() == 1 and lines[0].begins_with("%d\t" % account_b), "and the deletion is written beside the database (SEC-L6)")
	DirAccess.remove_absolute(server.deleted_accounts_path)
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
	var more := card.find_child("More", true, false) as Button
	var note := card.find_child("SafetyNote", true, false) as Label
	check(more.is_visible_in_tree() and not hide_button.is_visible_in_tree() and not block_button.is_visible_in_tree()
			and not report_button.is_visible_in_tree() and not note.is_visible_in_tree(), "Ẩn tin, Chặn and Báo cáo wait behind ··· (PX-14)")
	more.pressed.emit()
	await ticks(1)
	check(hide_button.is_visible_in_tree() and block_button.is_visible_in_tree() and report_button.is_visible_in_tree() and not reasons.visible,
			"One press on ··· shows all three, the second press is on one of them")
	check(MiniCard.SAFE.encloses(card.get_global_rect()), "and the card stays on screen (%s)" % card.get_global_rect())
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
	check(not block_button.is_visible_in_tree(), "Opened again, the card starts with the row behind ···")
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
	more.pressed.emit()
	report_button.pressed.emit()
	check(reasons.visible and not (card.find_child("Safety", true, false) as Control).visible, "Báo cáo shows the reasons")
	check(not note.visible, "in place of the row and its lines")
	(card.find_child("Cancel", true, false) as Button).pressed.emit()
	check(block_button.is_visible_in_tree() and not reasons.visible, "Hủy goes back to the row")
	report_button.pressed.emit()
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
	var unblock := blocked.get_child(0).get_child(2) as Button
	check_eq([(blocked.get_child(0).get_child(1) as Button).text, unblock.text], [FriendsPage.REPORT, FriendsPage.UNBLOCK],
			"with Báo cáo and Bỏ chặn")
	unblock.pressed.emit()
	check_eq(unblocked, [[3]], "which lifts the block")
	# SEC-L7: Báo cáo shows the reasons in place of the buttons; a reason reports the blocked player's private messages.
	var page_reports := record(page.report_requested)
	(blocked.get_child(0).get_child(1) as Button).pressed.emit()
	await ticks(1)
	var texts := func() -> Array: return blocked.get_child(0).find_children("*", "Button", true, false).map(
			func(button: Button) -> String: return button.text)
	check_eq(texts.call(), ["Quấy rối", "Thô tục", "Spam", FriendsPage.REPORT_CANCEL], "Báo cáo asks why")
	(blocked.get_child(0).get_child(4) as Button).pressed.emit()
	await ticks(1)
	check(page_reports.is_empty() and texts.call() == [FriendsPage.REPORT, FriendsPage.UNBLOCK], "Hủy brings the buttons back")
	(blocked.get_child(0).get_child(1) as Button).pressed.emit()
	await ticks(1)
	(blocked.get_child(0).get_child(3) as Button).pressed.emit()
	await ticks(1)
	check_eq(page_reports, [[3, "Binh", ModerationRules.Reason.SPAM]], "A reason reports the player")
	check_eq(texts.call(), [FriendsPage.REPORT, FriendsPage.UNBLOCK], "and the buttons come back")
	cell.free()


func _wait(condition: Callable) -> bool:
	return await NetTestSupport.wait_until(self, condition)


## Waits `seconds` of real time (the server's rate limit counts real seconds).
func _later(seconds: float) -> void:
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	await _wait(func() -> bool: return Time.get_ticks_msec() >= until)
