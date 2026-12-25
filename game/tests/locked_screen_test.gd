extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/locked_screen_test.gd
## A locked account (OPS-02): what the server says about it (AccountLock: the end with its year, the time left, the
## reasons), LockedScreen (fits, touch, no time known, the end passing, mail and copy) and the ways into it against a real
## server: the login, a saved session, a lost connection picked up, a ban in a room, before a room, over a minigame, the
## menu, a conversation and rewards. The screen stays when the server closes, never carries the admin's own words, and
## once the lock is over the account logs in. A server that sends no notice still gets the screen; the refusal itself
## never depends on it.

const SCREEN := "res://scenes/ui/locked_screen.tscn"
const GAME_SCENE := "res://scenes/main/game.tscn"
const TEST_SETTINGS := "user://test_locked_settings.cfg"
const SAFE := Rect2(8, 8, 624, 344)
const DAY := 86400
## 21:30 on 28 December 2026 in Vietnam.
const END := 1798468200
const NOTE := "ghi chú nội bộ của quản trị"

var _now: int = 0


func run_tests() -> void:
	_test_lock()
	_test_codes()
	await _test_view()
	await _test_login_refused()
	await _test_saved_session()
	await _test_banned_in_room()
	await _test_banned_before_room()
	await _test_banned_over_minigame_and_menu()
	await _test_banned_over_boxes()
	await _test_resume_refused()
	await _test_no_notice()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


func _wait(condition: Callable, timeout: float = NetTestSupport.TIMEOUT) -> bool:
	return await NetTestSupport.wait_until(self, condition, timeout)


func _lock(until: int, why: String = "", account: int = 12, now: int = END - 2 * DAY) -> AccountLock:
	var lock := AccountLock.parse(AccountLock.to_text(until, why, account, now))
	return lock


func _test_lock() -> void:
	var lock := _lock(END, "harassment")
	check_eq(lock.end_text(), "21:30 ngày 28/12/2026", "The end is a whole date in Vietnam time")
	check_eq(lock.reason_text(), "Quấy rối người chơi khác", "The code reads as words")
	check_eq(lock.account, 12, "with the account")
	for pair: Array in [[30, "dưới 1 phút"], [59, "dưới 1 phút"], [60, "1 phút"], [61, "2 phút"], [59 * 60, "59 phút"], [3600, "1 giờ"],
			[3600 + 60, "1 giờ 1 phút"], [23 * 3600 + 59 * 60, "23 giờ 59 phút"], [DAY - 1, "1 ngày"], [DAY, "1 ngày"],
			[2 * DAY + 3 * 3600, "2 ngày 3 giờ"], [2 * DAY - 60, "2 ngày"], [365 * DAY, "365 ngày"]]:
		check_eq(_lock(END, "", 1, END - int(pair[0])).left_text(), pair[1], "%d seconds" % pair[0])
	# The device's own clock may be wrong: only what goes by on it counts.
	_now = int(Time.get_unix_time_from_system())
	lock.clock = func() -> int: return _now
	check(absi(lock.seconds_left() - 2 * DAY) <= 2, "The time left is the server's")
	_now += DAY
	check(absi(lock.seconds_left() - DAY) <= 2 and not lock.is_over(), "less what went by")
	_now += DAY + 5
	check(lock.is_over() and lock.seconds_left() == 0, "The end passes")
	_now -= 9 * DAY
	check(lock.seconds_left() <= 2 * DAY, "A clock set back never makes the lock longer")
	expect_error("Parse JSON failed")
	for text: String in ["", "{", "[]", "null", "12", "{\"until\":\"x\",\"why\":[1],\"account\":{},\"now\":null}", "{\"until\":-5,\"account\":-1}"]:
		var odd := AccountLock.parse(text)
		check(odd.until == 0 and odd.why == "" and odd.account == 0 and odd.end_text() == "" and not odd.is_over(), "Not a lock's text, so nothing is known: " + text)
	check_eq(_lock(END, "vi phạm X").why, "", "A code the client does not know is none")
	check(_lock(1 << 60).end_text().ends_with("/9999"), "An end without end is still a date")


## The reason's code goes from the admin's ban or the CLI into the audit and back, only for the ban that runs.
func _test_codes() -> void:
	var store := AccountStore.new()
	store.open(":memory:")
	var a := int(store.find_or_create("t:a", "An").id)
	var b := int(store.find_or_create("t:b", "Binh").id)
	check_eq(store.ban_code(a, 0), "", "No ban, no code")
	var now := 1000
	check_eq(ModerationCli.run(store, PackedStringArray(["ban", str(a), "3", "cheating"]), now)[0], 0, "The CLI takes a reason")
	var until := int(store.player(a).banned_until)
	check_eq(until, now + 3 * DAY, "for the days given")
	check_eq(store.ban_code(a, until), "cheating", "and the ban has it")
	check_eq(store.ban_code(b, until), "", "nobody else's")
	check_eq(ModerationCli.run(store, PackedStringArray(["ban", str(a), "3", "xấu"]), now)[0], 2, "An unknown reason is a usage error")
	check_eq(int(store.player(a).banned_until), until, "and changes nothing")
	store.audited("x", "mute", AccountStore.audit_player(a), "", {"until": until, "why": "spam"}, now, func() -> bool: return true)
	check_eq(store.ban_code(a, until), "cheating", "A mute until the same moment is not the ban")
	ModerationCli.run(store, PackedStringArray(["ban", str(a), "5"]), now)
	check_eq(store.ban_code(a, int(store.player(a).banned_until)), "", "A new ban without a reason does not keep the old one's")
	check_eq(store.ban_code(a, until), "", "which is over with it")
	store.audited("x", "ban", AccountStore.audit_player(b), NOTE, {"until": 77, "why": NOTE}, now, store.set_banned_until.bind(b, 77))
	check_eq(store.ban_code(b, 77), "", "Only a known code comes out")
	store.close()


func _test_view() -> void:
	var ui := Control.new()
	ui.size = Vector2(640, 360)
	root.add_child(ui)
	var screen := (load(SCREEN) as PackedScene).instantiate() as LockedScreen
	ui.add_child(screen)
	await ticks(2)
	check(not screen.visible, "Starts hidden")
	var titles := record(screen.title_requested)
	var logins := record(screen.login_requested)
	var exit := screen.get_node("%Exit") as Button
	var until := screen.get_node("%Until") as Label
	var left := screen.get_node("%Left") as Label
	var reason := screen.get_node("%Reason") as Label
	for touch: bool in [false, true]:
		screen.set_touch_enabled(touch)
		for why: String in ["", "harassment", "offensive", "spam", "cheating"]:
			screen.open(_lock(END, why, 999999))
			await ticks(3)
			var card := (screen.get_node("Panel") as Control).get_global_rect()
			check(SAFE.encloses(card), "The card is inside the safe margin (%s, touch %s, '%s')" % [card, touch, why])
		for button: Button in [exit, screen.get_node("%Email"), screen.get_node("%Copy")]:
			check(text_width(button.text, true) <= button.size.x - 16.0, "The label fits its button: " + button.text)
			check(not touch or button.size.y >= 44.0, "A finger's height on touch: " + button.text)
	check(until.get_line_count() == 1 and until.text == "Mở lại lúc 21:30 ngày 28/12/2026", "The end is one row")
	check_eq(left.text, "Còn 2 ngày", "over the time left")
	check(exit.has_focus() and exit.text == LockedScreen.EXIT, "The way out has the keyboard")
	check_eq((screen.get_node("%Account") as Label).text, "Mã tài khoản của bạn: 999999", "The account's number shows")
	# The support.
	var mails: Array[String] = []
	var copies: Array[String] = []
	screen.open_mail = func(url: String) -> void: mails.append(url)
	screen.copy_text = func(text: String) -> void: copies.append(text)
	(screen.get_node("%Email") as Button).pressed.emit()
	check(mails.size() == 1 and mails[0].begins_with("mailto:" + LockedScreen.SUPPORT_EMAIL + "?subject=") and mails[0].contains("999999")
			and not mails[0].contains(" ") and not mails[0].contains("\n"), "The mail is addressed and names the account (%s)" % mails)
	(screen.get_node("%Copy") as Button).pressed.emit()
	check(copies.size() == 1 and copies[0].contains(LockedScreen.SUPPORT_EMAIL) and copies[0].contains("999999") and copies[0].contains("28/12/2026"), "Copying takes the address, the account and the end")
	check_eq((screen.get_node("%Copy") as Button).text, LockedScreen.COPIED, "and says so")
	exit.pressed.emit()
	check(titles.size() == 1 and logins.is_empty(), "While it runs the button leaves for the title")
	# Nothing known.
	screen.open(AccountLock.parse(""))
	await ticks(2)
	check(until.text == LockedScreen.UNTIL_UNKNOWN and reason.text == LockedScreen.REASON_UNKNOWN and not (screen.get_node("%Account") as Label).visible,
			"Without the server's notice the screen says what it does not know")
	check_eq((screen.get_node("%Copy") as Button).text, LockedScreen.COPY, "and the copy button is new again")
	# The end passes while it is open.
	var lock := _lock(END, "spam")
	_now = int(Time.get_unix_time_from_system())
	lock.clock = func() -> int: return _now
	screen.open(lock)
	(screen.get_node("%Copy") as Button).grab_focus()
	_now += 2 * DAY + 5
	(screen.get_node("Tick") as Timer).timeout.emit()
	check(exit.text == LockedScreen.LOGIN and exit.has_focus() and not until.visible and left.text == LockedScreen.LEFT_OVER
			and not (screen.get_node("%Email") as Button).is_visible_in_tree(), "Once it is over the screen only offers to log in")
	exit.pressed.emit()
	check(logins.size() == 1 and titles.size() == 1, "and the button does")
	# Esc and the menu's keys stop here.
	var key := InputEventAction.new()
	key.action = &"pause"
	key.pressed = true
	root.push_input(key)
	check(root.is_input_handled() and screen.visible, "Esc stays on the screen")
	ui.free()


func _start(server: NetServer, persist: bool = false) -> GameShell:
	var game := (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	game.persist_session = persist
	game.handle_navigation = false
	game.logout_scene = ""
	game.net.server_url = NetTestSupport.url(server)
	root.add_child(game)
	current_scene = game
	await ticks(3)
	return game


func _account(server: NetServer, name: String) -> int:
	return int(server.accounts.find_players(name)[0].id)


## Bans as the admin page does: the words for the admins, the code for the player.
func _ban(server: NetServer, account: int, seconds: int, why: String = "harassment") -> int:
	var now := int(Time.get_unix_time_from_system())
	var until := now + seconds
	server.accounts.audited("admin", "ban", AccountStore.audit_player(account), NOTE, {"until": until, "why": why, "reports": [41]}, now,
			server.accounts.set_banned_until.bind(account, until))
	return until


func _stop(game: GameShell, server: NetServer) -> void:
	game.queue_free()
	server.free()
	await ticks(2)


## The lock's screen is alone: nothing under it waits, retries or holds the login.
func _check_alone(game: GameShell, where: String) -> void:
	check(game.locked_screen.visible and game.locked_screen.is_visible_in_tree(), where + ": the lock's screen shows")
	for other: Control in [game.login_screen, game.connection_screen, game.room_screen, game.character_screen, game.game_menu]:
		check(not other.visible, "%s: %s is closed" % [where, other.name])
	check(not game.connection.is_resuming() and not game.net.can_resume() and not game.net.is_online(), where + ": nothing connects again")
	check(not game.gameplay.modes.is_exploring(), where + ": the player does not walk")


## What reached the client: one notice of four facts, and nothing the admins wrote for themselves (_ban).
func _check_sent(events: Array, where: String) -> void:
	var texts := events.filter(func(event: Array) -> bool: return event[0] == AccountLock.EVENT).map(func(event: Array) -> String: return event[1])
	check_eq(texts.size(), 1, where + ": the server tells of the lock once")
	var data: Dictionary = JSON.parse_string(texts[0]) if not texts.is_empty() else {}
	var keys := data.keys()
	keys.sort()
	check_eq(keys, ["account", "now", "until", "why"], where + ": it says these four things only")
	check(not texts.is_empty() and not str(texts[0]).contains(NOTE), where + ": the admins' note stays on the server")


func _enter(game: GameShell, name: String) -> bool:
	if not await NetTestSupport.login_shell(self, game, name):
		return false
	(game.room_screen.get_node("%JoinPublic") as Button).pressed.emit()
	return await _wait(func() -> bool: return game._in_room and game.gameplay.modes.is_exploring())


func _type_login(game: GameShell, name: String) -> bool:
	if not await _wait(func() -> bool: return game.login_screen.visible):
		return false
	(game.login_screen.get_node("%DevName") as LineEdit).text = name
	(game.login_screen.get_node("%DevLogin") as Button).pressed.emit()
	return true


## A login of a locked account; the server going away changes nothing; when the lock is over the account logs in.
func _test_login_refused() -> void:
	var server := NetTestSupport.start_server(self)
	var account := int(server.accounts.find_or_create("dev:minh khoa", "Minh Khoa").id)
	var until := _ban(server, account, 3 * DAY)
	var game := await _start(server)
	var refusals := record(game.net.login_refused)
	var events := record(game.net.friends.event_received)
	var locks := record(game.net.account_locked)
	check(await _type_login(game, "Minh Khoa") and await _wait(func() -> bool: return game.locked_screen.visible), "The locked account gets its screen")
	_check_alone(game, "Login")
	check(refusals.size() == 1 and refusals[0][0] == LoginRules.Refusal.BANNED and server.login.logged_in_peers().is_empty(), "The server refused the login")
	var lock := game.net.lock
	check(locks.size() == 1 and lock.until == until and lock.why == "harassment" and lock.account == account, "with the end, the reason and the account")
	_check_sent(events, "Login")
	check(await _wait(func() -> bool: return server.api.get_peers().is_empty()), "The client does not stay connected")
	await ticks(90)
	_check_alone(game, "Later")
	check(server.api.get_peers().is_empty(), "nor connect again by itself")
	game.net.bind_level(game._facade)
	check(not game.net.is_online() and game.net.api == null, "not on a new level either")
	# Android's Back leaves for the title.
	var titles := record(game.back_to_title_requested)
	check(game.handle_back_request() and titles.size() == 1, "Back goes to the title screen")
	game.queue_free()
	await ticks(2)
	# Another account logs in here; the locked one does once its time is over.
	game = await _start(server)
	check(await NetTestSupport.login_shell(self, game, "Lan"), "Another account logs in on the same device")
	game.queue_free()
	await ticks(2)
	server.accounts.set_banned_until(account, int(Time.get_unix_time_from_system()) - 1)
	game = await _start(server)
	check(await NetTestSupport.login_shell(self, game, "Minh Khoa") and not game.locked_screen.visible, "When the lock is over the account logs in")
	await _stop(game, server)


## A remembered login of a locked account: the token goes, so the next start asks which account.
func _test_saved_session() -> void:
	var server := NetTestSupport.start_server(self)
	var game := await _start(server, true)
	check(await NetTestSupport.login_shell(self, game, "Minh Khoa"), "The player logs in")
	check(await _wait(func() -> bool: return not game.session.saved_token().is_empty()), "and is remembered")
	var account := server.login.account_of(game.net.api.get_unique_id())
	game.queue_free()
	await ticks(3)
	_ban(server, account, DAY, "cheating")
	game = await _start(server, true)
	check(await _wait(func() -> bool: return game.locked_screen.visible), "The next start shows the lock")
	_check_alone(game, "Saved session")
	check_eq(game.net.lock.why, "cheating", "with its reason")
	check(game.session.saved_token().is_empty() and not game.session.is_trying(), "and the token is forgotten")
	await _stop(game, server)


## A ban while the player is in a room, as the admin page gives it: out at once, and no "Mất kết nối" on the way.
func _test_banned_in_room() -> void:
	var server := NetTestSupport.start_server(self)
	var game := await _start(server, true)
	check(await _enter(game, "Minh Khoa"), "The player is in the shared room")
	var peer := game.net.api.get_unique_id()
	var account := server.login.account_of(peer)
	var lost := record(game.net.connection_lost)
	var events := record(game.net.friends.event_received)
	var card := record(game.connection_screen.visibility_changed)
	var until := _ban(server, account, 7 * DAY, "spam")
	server.moderation.kick.call(peer)
	check(server.login.peer_of(account) == 0 and server.members(RoomRules.PUBLIC_CODE).is_empty(), "The server has the player out at once")
	check(await _wait(func() -> bool: return game.locked_screen.visible), "The game shows the lock")
	_check_alone(game, "In a room")
	check(game.net.lock.until == until and game.net.lock.why == "spam", "with the end and the reason")
	check(lost.is_empty() and card.is_empty(), "and never a lost connection")
	_check_sent(events, "In a room")
	check(game.session.saved_token().is_empty(), "The token is forgotten here too")
	await ticks(150)
	_check_alone(game, "After the server closed")
	game.queue_free()
	await ticks(2)

	# A client that ignores the notice is closed by the server, and cannot do anything meanwhile.
	var deaf: Dictionary = NetTestSupport.make_client(self, "Deaf")
	var net := deaf.net as NetClient
	net.connect_to(NetTestSupport.url(server))
	check(await _wait(net.is_online) and await NetTestSupport.login(self, deaf, "Hoa"), "Another client logs in")
	net.friends.event_received.disconnect(net._on_friends_event)
	var id := net.api.get_unique_id()
	var hoa := server.login.account_of(id)
	_ban(server, hoa, DAY)
	server.moderation.kick.call(id)
	net.login_dev("Hoa")
	net.join("Hoa", RoomRules.PUBLIC_CODE)
	await ticks(10)
	check(not server.login.is_logged_in(id) and server.members(RoomRules.PUBLIC_CODE).is_empty(), "It neither logs in nor joins while it is being closed")
	check(await _wait(func() -> bool: return not server.api.get_peers().has(id)), "and the server closes it")
	(deaf.holder as Node).queue_free()
	server.free()
	await ticks(2)


## On the room screen there is no room to go back into: a ban there must not look like a lost connection either. The
## minute's check, which a ban written with the CLI waits for, does the same as the admin page.
func _test_banned_before_room() -> void:
	var server := NetTestSupport.start_server(self)
	var game := await _start(server)
	check(await NetTestSupport.login_shell(self, game, "Minh Khoa") and game.room_screen.visible, "The player is on the room screen")
	_ban(server, server.login.account_of(game.net.api.get_unique_id()), DAY)
	server.moderation.uptime = func() -> float: return 1.0e9
	check(await _wait(func() -> bool: return game.locked_screen.visible), "The check shows the lock")
	_check_alone(game, "On the room screen")
	await _stop(game, server)


func _test_banned_over_minigame_and_menu() -> void:
	var server := NetTestSupport.start_server(self)
	var game := await _start(server)
	check(await _enter(game, "Minh Khoa"), "The player is in the shared room")
	check(game.menu.open(GameMenu.Tab.SETTINGS) and game.game_menu.visible, "and in the menu")
	var peer := game.net.api.get_unique_id()
	_ban(server, server.login.account_of(peer), DAY)
	server.moderation.kick.call(peer)
	check(await _wait(func() -> bool: return game.locked_screen.visible), "The lock shows over the menu")
	_check_alone(game, "Over the menu")
	game.queue_free()
	await ticks(2)

	game = await _start(server)
	check(await _enter(game, "Hoa"), "Another player is in the room")
	check(game.minigames.basketball.open(&"loc_basketball_court_1"), "and opens a minigame")
	await ticks(3)
	peer = game.net.api.get_unique_id()
	_ban(server, server.login.account_of(peer), DAY)
	server.moderation.kick.call(peer)
	check(await _wait(func() -> bool: return game.locked_screen.visible), "The lock shows over the minigame")
	_check_alone(game, "Over a minigame")
	check(game.locked_screen.get_index() > game.minigame_host.get_index() and not game.minigame_host.is_visible_in_tree()
			and not game.minigame_host.can_process(), "which neither shows nor runs under it")
	game.queue_free()
	await ticks(2)

	# In table tennis the mouse is the paddle, so its arrow is hidden: the lock's screen needs it back.
	game = await _start(server)
	check(await _enter(game, "Lan") and game.minigames.pingpong.play_first(&"loc_pingpong_toa_a_1"), "A third player plays table tennis")
	var live := game.minigames.pingpong.screen as PingpongScreen
	await ticks(3)
	var move := InputEventMouseMotion.new()
	move.position = root.get_final_transform() * Vector2(200, 300)
	move.global_position = move.position
	Input.parse_input_event(move)
	Input.flush_buffered_events()
	await ticks(3)
	check(live.page == PingpongScreen.Page.LIVE and live.arrow_hidden, "with the mouse on the court")
	peer = game.net.api.get_unique_id()
	_ban(server, server.login.account_of(peer), DAY)
	server.moderation.kick.call(peer)
	check(await _wait(func() -> bool: return game.locked_screen.visible), "The lock shows over the match")
	await ticks(3)
	check(not live.arrow_hidden, "and the mouse's arrow is back")
	await _stop(game, server)


## A conversation about to offer its choices, and rewards waiting in a row: neither takes the keyboard from the way out.
func _test_banned_over_boxes() -> void:
	var server := NetTestSupport.start_server(self)
	for box: String in ["conversation", "rewards"]:
		var game := await _start(server)
		check(await _enter(game, "Minh Khoa" if box == "rewards" else "Hoa"), "The player is in the shared room")
		var shown: Control = game.gameplay.dialogue_box if box == "conversation" else game.reward_dialog
		if box == "conversation":
			check(game.gameplay.dialogue.start(load("res://data/dialogue/first_play_offer.tres"), &"npc_desk_staff"), "and is asked something")
		else:
			var items: Array[ItemDefinition] = [load("res://data/items/item_title_qua_mon.tres")]
			game.reward_dialog.add_reward(items, 0, 100)
			game.reward_dialog.add_reward(items, 0, 200)
		await ticks(2)
		check(shown.is_visible_in_tree(), "The %s is open" % box)
		var peer := game.net.api.get_unique_id()
		_ban(server, server.login.account_of(peer), DAY)
		server.moderation.kick.call(peer)
		check(await _wait(func() -> bool: return game.locked_screen.visible), "The lock shows over the " + box)
		await ticks(400)
		await tap_action(&"interact")
		_check_alone(game, "Over the " + box)
		check(not shown.visible and (game.locked_screen.get_node("%Exit") as Button).has_focus(), "The way out keeps the keyboard over the " + box)
		var titles := record(game.locked_screen.title_requested)
		await tap_action(&"ui_accept")
		check_eq(titles.size(), 1, "and Enter takes it")
		game.queue_free()
		await ticks(2)
	server.free()
	await ticks(2)


## The ban came while the connection was down: picking the session up is refused, and the lock takes over.
func _test_resume_refused() -> void:
	var server := NetTestSupport.start_server(self)
	var game := await _start(server)
	check(await _enter(game, "Minh Khoa"), "The player is in the shared room")
	var account := server.login.account_of(game.net.api.get_unique_id())
	server.api.multiplayer_peer.disconnect_peer(game.net.api.get_unique_id())
	check(await _wait(func() -> bool: return game.connection.is_resuming()), "The connection drops")
	_ban(server, account, DAY)
	check(await _wait(func() -> bool: return game.locked_screen.visible), "Picking it up shows the lock")
	_check_alone(game, "Resumed")
	await ticks(150)
	_check_alone(game, "Resumed, later")
	await _stop(game, server)


## A server from before the notice only refuses.
func _test_no_notice() -> void:
	var server := NetTestSupport.start_server(self)
	server.login.tell_ban = Callable()
	_ban(server, int(server.accounts.find_or_create("dev:minh khoa", "Minh Khoa").id), DAY)
	var game := await _start(server)
	check(await _type_login(game, "Minh Khoa") and await _wait(func() -> bool: return game.locked_screen.visible), "The refusal alone shows the screen")
	_check_alone(game, "No notice")
	check_eq((game.locked_screen.get_node("%Until") as Label).text, LockedScreen.UNTIL_UNKNOWN, "without an end")
	await _stop(game, server)
