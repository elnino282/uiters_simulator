extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/pingpong_online_test.gd
## PD-114. Real WebSockets and a shell, two campus rooms, one private table.
const A = NetMatchLobby.Action
const COURT := &"loc_pingpong_toa_a_1"
const FLOOR := &"level_toa_a_f2"
const SETTINGS := "user://test_pingpong_online.cfg"
var server: NetServer
var matches: ServerMatchLobbies
var shell: GameShell
var flow: PingpongWiring
var guest: Dictionary
var rival: Dictionary
var clients: Array = []
var host_id: int
var guest_id: int
var wire: NetMatchLobby
var received: Dictionary = {}
var now := [1700000000]


func run_tests() -> void:
	var url := MatchLobby.match_link("https://game.test/game/?private=123#old", "K7F2QA")
	check_eq(url, "https://game.test/game/#match=K7F2QA", "Link strips other URL parameters")
	check_eq(MatchLobby.code_from_fragment("#match=k7f2qa"), "K7F2QA", "Link fragment normalized")
	for bad: String in ["#match=01IOAB", "#match=AAAAAA&next=bad", "#pingpong=K7F2QA", "#other=K7F2QA", "K7F2QA"]:
		check(MatchLobby.code_from_fragment(bad).is_empty(), "Ignore malformed link " + bad)
	server = NetTestSupport.start_server(self)
	matches = server.match_hub.lobbies
	matches.clock = func() -> int: return now[0]
	guest = await _connect("Guest", "Hải Nam", true)
	guest_id = guest.net.api.get_unique_id()
	wire = guest.lobby.get_node("Matches")
	wire.received.connect(func(kind: StringName, data: Dictionary) -> void: received[kind] = data)
	rival = await _connect("Other", "Hải Đăng", false)
	shell = (load("res://scenes/main/game.tscn") as PackedScene).instantiate() as GameShell
	shell.settings_path = SETTINGS
	shell._match_link = "K7F2QA"
	shell.net.server_url = NetTestSupport.url(server)
	root.add_child(shell)
	check(await NetTestSupport.login_shell(self, shell, "Tuấn Anh"), "Host signs in")
	(shell.room_screen.get_node("%JoinPublic") as Button).pressed.emit()
	flow = shell.minigames.pingpong
	check(await _wait(func() -> bool: return shell.minigames.lobbies.screen is MatchLobby), "Share link waits for login")
	var link := shell.minigames.lobbies.screen as MatchLobby
	check(await _wait(func() -> bool: return link._note.text == ServerMatchLobbies.EXPIRED), "A dead link says why")
	check_eq(link._field.text, "K7F2QA", "The link's code stays to try again")
	check(link.state.is_empty() and shell._match_link.is_empty(), "No seat or repeated link")
	_press("Quay lại")
	check(await _wait(func() -> bool: return shell.chat_panel.visible), "Host joins UIT")
	host_id = shell.net.api.get_unique_id()
	flow = shell.minigames.pingpong
	shell.level_host.enter(FLOOR, &"stair_3")
	await ticks(4)
	var at := Vector2(80, 88)  # Clear floor north of table 1.
	shell.gameplay.player.global_position = at
	check(await NetTestSupport.walk_on_server(self, server, host_id, at, FLOOR), "Host at table 1")
	await _lobby()
	await _match()
	await _guest_ui()
	await _same_room()
	await _local_lobby()
	await _expiry_and_block()
	shell.net.disconnect_from_server()
	shell.queue_free()
	await ticks(3)
	NetTestSupport.cleanup(server, clients)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))
	check(true, "Ran to the end")


func _connect(branch: String, display: String, private_room: bool) -> Dictionary:
	var c := NetTestSupport.make_client(self, branch)
	clients.append(c)
	var net: NetClient = c.net
	net.connect_to(NetTestSupport.url(server))
	check(await _wait(net.is_online), "Client connects")
	check(await NetTestSupport.login(self, c, display), "Client logs in")
	if private_room:
		net.create_room(display, false)
	else:
		net.join(display, "UIT")
	check(await _wait(func() -> bool: return net.room != null), "Client joins")
	return c


func _wait(condition: Callable) -> bool:
	return await NetTestSupport.wait_until(self, condition)


func _press(text: String) -> void:
	for button: Button in shell.minigames.lobbies.screen.find_children("*", "Button", true, false):
		if button.text == text and not button.disabled:
			button.pressed.emit()
			return
	check(false, "Missing button: " + text)


func _create() -> MatchLobby:
	check(flow.open(COURT), "Open menu")
	var local := flow.screen.get_node("%Friend1v1") as Button
	var matches_button := flow.screen.get_node("%Matches") as Button
	check(local.visible and not local.disabled and local.text == "Đấu tại chỗ", "Same-table play has its own button")
	check(matches_button.visible and not matches_button.disabled and matches_button.text == "Mã, link, xếp hạng",
			"Private rooms and ranking share the second button")
	matches_button.pressed.emit()
	var page := shell.minigames.lobbies.screen as MatchLobby
	var footer: Array[String] = []
	for button: Button in page._rows.get_child(-1).get_children():
		footer.append(button.text)
	check_eq(footer, ["Quay lại", "Xếp hạng", "BXH Elo"], "The code page has no duplicate local play action")
	_press("Tạo phòng")
	check(await _wait(func() -> bool: return not page.state.is_empty()), "Created private lobby")
	return page


func _lobby() -> void:
	var page := await _create()
	var code: String = page.state.code
	check(RoomRules.is_private_code(code) and page.state.seconds == ServerMatchLobbies.HOLD, "Ten minute six-letter code (PX-26)")
	wire.request(A.JOIN, "AAAAAA" if code != "AAAAAA" else "BBBBBB")
	check(await _wait(func() -> bool: return received.has(&"notice")), "Mistyped code is rejected")
	_press("Đổi mã")
	check(await _wait(func() -> bool: return page.state.code != code), "Code rotated")
	var first := server.login.account_of(host_id)
	var second := server.login.account_of(guest_id)
	page.share_base = "https://game.test/"
	page.show_lobby(page.state)
	check_eq((page.find_child("Link", true, false) as LineEdit).text, "https://game.test/#match=" + str(page.state.code), "The link is on the host's page")
	check_eq((page.find_child("RoomCode", true, false) as Label).text, page.state.code, "So is the code")
	check(page._rows.size.y <= 340 and page._rows.size.x <= 610, "Waiting host fits the viewport")
	server.accounts.add_friend_request(first, second, now[0])
	server.accounts.accept_friend(first, second)
	wire.request(A.BUSY, "", 1)
	check(await _wait(func() -> bool: return matches.is_busy(guest_id)), "Local minigame reports busy")
	_press("Làm mới")
	var row := func() -> Button: return page.find_child("Friend%d" % second, true, false) as Button
	check(await _wait(func() -> bool: return row.call() != null), "Friends across rooms beside the code")
	check(row.call().text == "Đang bận" and row.call().disabled, "Busy friend cannot be invited")
	shell.minigames.lobbies.request(A.INVITE, "", second)
	check(await _wait(func() -> bool: return page._status.contains("đang bận")), "Server rechecks busy")
	check(not received.has(&"invite"), "No invitation while busy")
	wire.request(A.BUSY, "", 0)
	check(await _wait(func() -> bool: return not matches.is_busy(guest_id)), "Now free")
	_press("Làm mới")
	check(await _wait(func() -> bool: return not page._friends.friends[0].get("busy", false)), "Refreshed presence")
	_press("Mời")
	check(await _wait(func() -> bool: return received.has(&"invite") and page._pending.has(second)), "Guest invited privately")
	var old_code: String = received.invite.code
	_press("Hủy mời")
	check(await _wait(func() -> bool: return received.has(&"revoke") and page._pending.is_empty()), "Host cancellation clears both sides")
	received.clear()
	wire.request(A.ACCEPT, old_code)
	check(await _wait(func() -> bool: return received.has(&"notice")), "Cancelled invitation cannot seat guest")
	matches._invites.forget(first)
	matches._limit.forget(first)
	_press("Mời")
	check(await _wait(func() -> bool: return received.has(&"invite") and page._pending.has(second)), "Reinvite")
	wire.request(A.DECLINE, page.state.code)
	check(await _wait(func() -> bool: return page._pending.is_empty() and page._status.contains("từ chối")), "Decline reaches host")
	received.clear()
	_press("Mời")
	check(await _wait(func() -> bool: return received.has(&"invite") and page._pending.has(second)), "Another invite")
	wire.request(A.BUSY, "", 1)
	check(await _wait(func() -> bool: return received.has(&"revoke") and page._pending.is_empty()), "Starting another game revokes pending invite")
	wire.request(A.BUSY, "", 0)
	received.clear()
	shell.minigames.lobbies.request(A.INVITE, "", second)
	check(await _wait(func() -> bool: return received.has(&"invite")), "Available again")
	var inbox := MeetInbox.new()
	inbox.receive_private_match(received.invite)
	check_eq(inbox.next_card().match_code, page.state.code, "Card carries the right code")
	wire.request(A.ACCEPT, received.invite.code)
	check(await _wait(func() -> bool: return page.state.names.size() == 2 and received.has(&"revoke")), "Accepting joins and revokes")
	inbox.revoke_private_match(received.revoke.code)
	check(inbox.is_empty(), "Revoked invite drops")
	_press("Mời ra")
	check(await _wait(func() -> bool: return page.state.names.size() == 1 and received.has(&"closed")), "Guest removed")
	check(page.state.code != received.invite.code, "Kicking also rotates the code")
	matches._limit.forget(first)
	matches._limit.forget(second)
	wire.request(A.JOIN, str(page.state.code).to_lower())
	var other := rival.lobby.get_node("Matches") as NetMatchLobby
	other.request(A.JOIN, page.state.code)
	check(await _wait(func() -> bool: return page.state.names.size() == 2), "Concurrent join")
	await ticks(8)
	var table := matches.match_of(host_id)
	check_eq(table.peers.size(), 2, "One guest only")
	if not guest_id in table.peers:
		other.request(A.LEAVE)
		await _wait(func() -> bool: return page.state.names.size() == 1)
		wire.request(A.JOIN, page.state.code)
		await _wait(func() -> bool: return guest_id in table.peers)
	check_eq(table.ready, [false, true] as Array[bool], "Guest is ready on arrival")
	wire.request(A.START)
	await ticks(4)
	check(table.play == null, "Guest cannot start")
	wire.request(A.READY, "", 0)
	check(await _wait(func() -> bool: return page.state.ready == [false, false]), "Guest asks for a moment")
	shell.minigames.lobbies.request(A.START)
	await ticks(6)
	check(table.play == null, "Host waits for the guest")
	wire.request(A.READY, "", 1)
	check(await _wait(func() -> bool: return page.state.ready == [false, true]), "Guest ready again")
	await ticks(3)
	check(page._rows.size.y <= 340, "Lobby fits base viewport")
	_press("Bắt đầu")
	check(await _wait(func() -> bool: return flow.screen is PingpongScreen and received.has(&"start")), "Both start")
	check(guest.net.room_code != shell.net.room_code and guest.net.room_code != "", "Campus rooms stay distinct")


func _check_paddles(screen: PingpongScreen, near_seat: int) -> void:
	var palette := PingpongScreen.VIEW
	for side in 2:
		var paddle := screen.stage.court.paddles[side]
		var red := side == near_seat
		var rim := (paddle.get_child(0) as MeshInstance3D).material_override as StandardMaterial3D
		var face := (paddle.get_child(1) as MeshInstance3D).material_override as StandardMaterial3D
		check_eq(face.albedo_color, palette.paddle_mine if red else palette.paddle_theirs, "Face colour for seat %d, side %d" % [near_seat, side])
		check_eq(rim.albedo_color, palette.paddle_mine_rim if red else palette.paddle_theirs_rim, "Rim colour for seat %d, side %d" % [near_seat, side])


func _match() -> void:
	var table := matches.match_of(host_id)
	var view := flow.screen as PingpongScreen
	var remote := PingpongMatchClient.new(1, received.start.snapshot)
	var other := (load(PingpongWiring.MATCH) as PackedScene).instantiate() as PingpongScreen
	root.add_child(other)
	other.begin_online(remote, received.start)
	_check_paddles(view, 0)
	_check_paddles(other, 1)
	check(other._local(remote.game.paddles[1].position).z > 0, "Second player at near end")
	check(other._local(PingpongParams.right(1)) == Vector3.RIGHT, "Right is right")
	other.queue_free()
	check_eq(table.play.game.tick, 0, "Countdown freezes ball")
	view.pause()
	check(await _wait(func() -> bool: return table.play.game.tick > 8 and table.play.ack[0] > 0), "Pause menu does not pause server")
	view.resume()
	check(received.has(&"snapshot"), "Full state delivered")
	var old := guest_id
	guest.net.disconnect_from_server()
	check(await _wait(func() -> bool: return table.peers[1] == 0), "Seat held after drop")
	var held := table.play.game.snapshot()
	await ticks(6)
	check_eq(table.play.game.snapshot(), held, "Frozen on disconnect")
	guest = await _connect("Return", "Hải Nam", false)
	guest_id = guest.net.api.get_unique_id()
	wire = guest.lobby.get_node("Matches")
	check(await _wait(func() -> bool: return table.peers[1] == guest_id), "Seat recovered in another campus room")
	check(flow.screen == view and view.client != null, "The player who stayed keeps the same match on screen")
	check(guest_id != old and table.play.countdown > 0, "Reconnect starts another countdown")
	var previous := guest
	guest = await _connect("Takeover", "Hải Nam", true)
	guest_id = guest.net.api.get_unique_id()
	wire = guest.lobby.get_node("Matches")
	check(await _wait(func() -> bool: return previous.net.taken_over and table.peers[1] == guest_id), "A new login replaces the old seat")
	check_eq(table.play.game.snapshot(), held, "Session replacement keeps the whole match")
	var account := server.login.account_of(host_id)
	var points := int(server.drl.state(account, int(server.drl.clock.call())).drl)
	table.play.countdown = 0
	table.play.game.score = [10, 5]
	table.play.game.server = 1
	table.play.remaining = 1
	check(await _wait(func() -> bool: return flow.screen is VersusResult), "Server ends the match")
	check_eq(server.accounts.match_count(), 1, "Exactly one match stored")
	check(int(server.drl.state(account, int(server.drl.clock.call())).drl) > points, "Host received ĐRL")
	check_eq(flow.report.saving, GameReport.Saving.SAVED, "Result confirmed")
	matches._limit.forget(account)
	(flow.screen.get_node("%Rematch") as Button).pressed.emit()
	await ticks(8)
	check(table.ended, "One vote does not restart")
	wire.request(A.REMATCH)
	check(await _wait(func() -> bool: return flow.is_online_match()), "Two votes restart")
	check_eq(table.play.game.first_server, 1, "First serve swaps")
	wire.request(A.LEAVE)
	check(await _wait(func() -> bool: return flow.screen is VersusResult), "Leaving forfeits")
	check_eq(server.accounts.match_count(), 2, "Forfeit saved once")
	flow.close()
	check(shell.gameplay.modes.is_exploring() and shell.net.room_code == "UIT", "Back on campus")


## The old guest now hosts in a private room. Test both paths from the shell as seat 1.
func _guest_ui() -> void:
	var account := server.login.account_of(guest_id)
	matches._limit.forget(account)
	matches._limit.forget(server.login.account_of(host_id))
	var at := PingpongScoreGame.PLACES.areas[COURT].get_center()
	var node := server.lobby.room(guest.net.room_code).player_node(guest_id)
	guest.player.position = at
	node.level_id = FLOOR
	node.net_position = at
	wire.request(A.CREATE, String(COURT))
	if not await _wait(func() -> bool: return matches.match_of(guest_id) != null):
		check(false, "Remote host created a table")
		return
	var table := matches.match_of(guest_id)
	check(shell.menu.open(GameMenu.Tab.FRIENDS), "Friends menu opened")
	var join := shell.menu_pages.friends.page.get_node("%JoinMatch") as Button
	check(not join.disabled, "Join by code is enabled")
	join.pressed.emit()
	if not await _wait(func() -> bool: return shell.minigames.lobbies.screen is MatchLobby):
		check(false, "Code entry from the friends page")
		return
	var page := shell.minigames.lobbies.screen as MatchLobby
	page.set_touch_enabled(true)
	check(page._compose.enabled and page._field.size.y >= 44, "Touch code entry with compose bar")
	page._field.text = table.code
	_press("Vào phòng")
	check(await _wait(func() -> bool: return page.state.get("seat", -1) == 1), "Join from another room")
	_press("Rời phòng")
	check(await _wait(func() -> bool: return table.peers.size() == 1 and shell.minigames.lobbies.screen == null and not flow.is_open()), "Close returns guest to campus")
	shell._match_link = table.code
	check(await _wait(func() -> bool: return shell.minigames.lobbies.screen != null and shell.minigames.lobbies.screen.state.get("seat", -1) == 1), "A shared link takes the seat by itself")
	_press("Rời phòng")
	check(await _wait(func() -> bool: return table.peers.size() == 1 and shell.minigames.lobbies.screen == null), "And can be left")
	wire.request(A.INVITE, "", server.login.account_of(host_id))
	if not await _wait(func() -> bool: return shell.invite_card.mode == InviteCard.Mode.INVITE):
		check(false, "Shell invitation received")
		return
	check(shell.invite_card.text().contains("bóng bàn"), "Table tennis invite in shared inbox")
	(shell.invite_card.get_node("%Decline") as Button).pressed.emit()
	check(await _wait(func() -> bool: return table.invitations.is_empty()), "Decline sent by guest shell")
	wire.request(A.INVITE, "", server.login.account_of(host_id))
	check(await _wait(func() -> bool: return shell.invite_card.mode == InviteCard.Mode.INVITE), "New invitation after decline")
	(shell.invite_card.get_node("%Accept") as Button).pressed.emit()
	check(await _wait(func() -> bool: return shell.minigames.lobbies.screen is MatchLobby and not shell.minigames.lobbies.screen.state.is_empty()), "Card opens remote lobby")
	_press("Chờ mình chút")
	check(await _wait(func() -> bool: return not table.ready[1] and not shell.minigames.lobbies.screen.state.ready[1]),
			"Guest asks for a moment through the UI")
	_press("Sẵn sàng")
	check(await _wait(func() -> bool: return table.ready == [false, true]), "Guest ready through the UI")
	wire.request(A.START)
	check(await _wait(func() -> bool: return flow.is_online_match()), "Remote match starts")
	var old := flow.screen as PingpongScreen
	check(old.my_seat == 1 and old.names[0] == "Hải Nam", "Shell uses guest perspective")
	await ticks(5)
	check(old.stage.court.paddles[0].position.z > 0.0, "Own paddle drawn on near side")
	var previous_id := old.get_instance_id()
	server.api.multiplayer_peer.disconnect_peer(host_id)
	check(await _wait(func() -> bool: return table.peers[1] == 0), "Shell disconnect holds seat")
	check(await _wait(func() -> bool: return flow.is_online_match() and flow.screen.get_instance_id() != previous_id), "Shell automatically resumes")
	host_id = shell.net.api.get_unique_id()
	check_eq(table.peers[1], host_id, "Restored account in its own room")
	_check_paddles(flow.screen as PingpongScreen, 1)
	flow.close()
	check(await _wait(func() -> bool: return matches.match_of(guest_id) == null), "Leave after resume cleans up")


## Two clients on UIT. Let both predictive controllers play over the sockets, without
## editing scores, timers or the ball. The second client samples its pointer at 30 Hz.
func _same_room() -> void:
	matches._limit.forget(server.login.account_of(host_id))
	var at := PingpongScoreGame.PLACES.areas[COURT].get_center()
	check(await NetTestSupport.walk_on_server(self, server, host_id, at, FLOOR), "Host returned to table")
	var page := await _create()
	var other := rival.lobby.get_node("Matches") as NetMatchLobby
	var inbox: Dictionary = {}
	var receive := func(kind: StringName, data: Dictionary) -> void: inbox[kind] = data
	other.received.connect(receive)
	other.request(A.JOIN, page.state.code)
	check(await _wait(func() -> bool: return page.state.names.size() == 2), "Same campus room")
	var before := server.accounts.match_count()
	_press("Bắt đầu")
	if not await _wait(func() -> bool: return flow.is_online_match() and inbox.has(&"start")):
		check(false, "Same-room match started")
		return
	var view := flow.screen as PingpongScreen
	view.set_physics_process(false)
	var first := view.client
	var second := PingpongMatchClient.new(1, inbox.start.snapshot)
	second.send_input = other.move
	var easy := preload("res://data/minigames/pingpong/ai_easy.tres")
	var a := PingpongAI.new(0, PingpongServerMatch.PARAMS, easy, 72)
	var b := PingpongAI.new(1, PingpongServerMatch.PARAMS, easy, 73)
	var paddle := 0
	for i in 18000:
		if inbox.has(&"end"):
			break
		if inbox.has(&"snapshot"):
			second.snapshot(inbox.snapshot)
		first.advance(a.input(first.game))
		if i % 2 == 0:
			paddle = b.input(second.game)
		second.advance(paddle)
		await physics_frame
	other.received.disconnect(receive)
	if not inbox.has(&"end"):
		check(false, "A complete game over two sockets")
		return
	check(inbox.end.reason.is_empty() and inbox.end.score.max() >= 11, "A full game decided by play")
	check_eq(first.game.score, inbox.end.score, "Both clients agree on final points")
	check_eq(server.accounts.match_count(), before + 1, "Full game recorded once")
	check(await _wait(func() -> bool: return flow.screen is VersusResult), "Full game result")
	flow.close()
	await ticks(5)


func _local_lobby() -> void:
	var at := Vector2(80, 88)
	matches._limit.forget(server.login.account_of(host_id))
	shell.gameplay.player.global_position = at
	check(await NetTestSupport.walk_on_server(self, server, host_id, at, FLOOR), "Host stands at the table for local play")
	check(flow.open(COURT), "Open the table menu for local play")
	(flow.screen.get_node("%Friend1v1") as Button).pressed.emit()
	var page := shell.minigames.lobbies.screen as MatchLobby
	if not await _wait(func() -> bool: return page != null and page._local_lobby != null):
		check(false, "Đấu tại chỗ opens the two-seat lobby directly")
		return
	var lobby := page._local_lobby
	check(page.state.local and not page.state.rated and str(page.state.code).is_empty(), "Local lobby has no code or Elo")
	check(lobby.get_node("%Rules").text.contains("11 điểm") and lobby.get_node("%Nobody").text.contains("Đấu tại chỗ"),
			"Shared lobby uses the sport's rules and directs the opponent to the same table")
	check(not page._center.visible and (lobby.get_node("%Start") as Button).disabled, "The solo host sees an empty seat and cannot start")
	page.set_touch_enabled(true)
	var ready := lobby.get_node("%Ready") as Button
	var start := lobby.get_node("%Start") as Button
	check(ready.custom_minimum_size.y >= 44 and start.custom_minimum_size.y >= 44, "Lobby buttons support touch")
	await tap_action(&"pause")
	check(await _wait(func() -> bool: return flow.screen is VersusModeMenu and matches.match_of(host_id) == null),
			"Back releases the solo seat and returns to the table menu")
	(flow.screen.get_node("%Friend1v1") as Button).pressed.emit()
	page = shell.minigames.lobbies.screen as MatchLobby
	check(await _wait(func() -> bool: return page._local_lobby != null), "The host can open the lobby again")
	lobby = page._local_lobby
	ready = lobby.get_node("%Ready") as Button
	start = lobby.get_node("%Start") as Button
	var peer: int = rival.net.api.get_unique_id()
	rival.player.position = at
	rival.net.set_level(FLOOR)
	check(await NetTestSupport.walk_on_server(self, server, peer, at, FLOOR), "Opponent stands at the same table")
	matches._limit.forget(server.login.account_of(peer))
	var other := rival.lobby.get_node("Matches") as NetMatchLobby
	other.request(A.LOCAL, String(COURT), 0, NetMatchLobby.PP)
	check(await _wait(func() -> bool: return page.state.names.size() == 2), "The second player takes the empty seat")
	ready.button_pressed = true
	check(await _wait(func() -> bool: return page.state.ready == [true, false]), "Ready updates on the server")
	check(start.disabled, "One ready seat cannot start")
	other.request(A.READY, "", 1)
	check(await _wait(func() -> bool: return not start.disabled), "Both ready seats enable the host's Start button")
	start.pressed.emit()
	check(await _wait(flow.is_online_match), "Start hands the same-table match to the table-tennis screen")
	flow.close()
	check(await _wait(func() -> bool: return matches.match_of(host_id) == null), "Leaving the game frees the table")


func _expiry_and_block() -> void:
	matches._limit.forget(server.login.account_of(host_id))
	var at := PingpongScoreGame.PLACES.areas[COURT].get_center()
	check(await NetTestSupport.walk_on_server(self, server, host_id, at, FLOOR), "Still at original table")
	var page := await _create()
	var peer: int = rival.net.api.get_unique_id()
	var other := rival.lobby.get_node("Matches") as NetMatchLobby
	var calls := record(other.received)
	var account := server.login.account_of(peer)
	var owner := server.login.account_of(host_id)
	server.accounts.add_friend_request(owner, account, now[0])
	server.accounts.accept_friend(owner, account)
	matches._invites.forget(owner)
	shell.minigames.lobbies.request(A.INVITE, "", account)
	check(await _wait(func() -> bool: return not calls.is_empty()), "Private invitation delivered")
	var table := matches.match_of(host_id)
	check_eq(table.invitations.get(peer), now[0] + 120, "Invitation has a two minute limit")
	now[0] += 121
	check(await _wait(func() -> bool: return page._status.contains("hết hạn")), "Host learns invite expired")
	check(table.invitations.is_empty(), "Server removes expired invitations")
	calls.clear()
	other.request(A.ACCEPT, page.state.code)
	check(await _wait(func() -> bool: return not calls.is_empty()), "Expired invitation answered")
	check(matches.match_of(peer) == null, "Expired invite cannot join a valid code")
	server.moderation.block(peer, host_id)
	check(not table.invitations.has(peer), "Block by recipient revokes invitation")
	await ticks(6)
	calls.clear()
	other.request(A.JOIN, page.state.code)
	check(await _wait(func() -> bool: return not calls.is_empty()), "Blocked request answered")
	check(matches.match_of(peer) == null, "Blocked guest cannot enter")
	for i in 10:
		other.request(A.JOIN, "ZZZZZZ")
	check(await _wait(func() -> bool: return calls.size() >= 11), "All code requests answered")
	check(str(calls.back()).contains("quá nhanh"), "Rate limited by account")
	now[0] += ServerMatchLobbies.HOLD + 1
	await ticks(8)
	check(matches.match_of(host_id) == null and flow.screen is VersusModeMenu, "Expired lobby releases table")
	flow.close()
