extends SceneTree
## Real game clients in their own headless process, driven from outside by tests/net (Python):
##   godot --headless --path game --script res://tests/net_process/bot.gd -- --control=<port>
## It connects to that port of this machine and takes one JSON order per line, {"id", "op", "bot", …}; each gets one
## answer {"id", "ok", …}, and what happens to a client meanwhile is told as {"event", "bot", …}. Orders run side by side.
## A client is NetClient on its own MultiplayerAPI branch with the game's ConnectionWiring (a lost connection is picked up
## as the shell does it, only sooner: see _add) and ChatOutbox (a line that was not confirmed is sent again under its number).
## A script error ends a headless Godot with exit code 0, so the end is told as well: `quit` prints LAST_LINE. When the
## control connection goes, the process ends: a killed test leaves no client behind.

const LAST_LINE := "BOTS DONE"
const SCREEN := "res://scenes/ui/connection_screen.tscn"
## Below NetMovementRules.MAX_SPEED.
const WALK_SPEED := 100.0
const TURN_SECONDS := 0.7
const STEP_TIMEOUT := 20.0


class Bot:
	var name: String
	var net: NetClient
	var player: Node2D
	var wiring: ConnectionWiring
	var outbox := ChatOutbox.new()
	var greeted := false
	var logged_in := false
	## The last refusal of a login or a join: -1 for none.
	var refusal := -1
	var token := ""
	var walking := false
	var heading := Vector2.ZERO
	var turn_in := 0.0
	var rng := RandomNumberGenerator.new()
	## How often the connection was lost, and the most nodes of one name ever seen in the room at once.
	var lost := 0
	var most_alike := 0
	var pings: Array[int] = []
	## The server's keepalive arrived on this connection (NetServer.KEEPALIVE_SECONDS).
	var keepalive := false

	func in_room() -> bool:
		return own_node() != null

	func own_node() -> RemotePlayer:
		return net.room.player_node(net.api.get_unique_id()) if net.room != null and net.is_online() else null


var bots: Dictionary[String, Bot] = {}
var _control := StreamPeerTCP.new()
var _received := PackedByteArray()
var _since_retry := 0.0


func _initialize() -> void:
	Engine.max_fps = 60
	var port := 0
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--control="):
			port = int(argument.get_slice("=", 1))
	_control.connect_to_host("127.0.0.1", port)


func _process(delta: float) -> bool:
	_control.poll()
	var status := _control.get_status()
	if status == StreamPeerTCP.STATUS_CONNECTING:
		return false
	if status != StreamPeerTCP.STATUS_CONNECTED:
		quit(1)
		return false
	if _control.get_available_bytes() > 0:
		_received.append_array(_control.get_partial_data(_control.get_available_bytes())[1])
		var end := _received.find(10)
		while end >= 0:
			_obey(JSON.parse_string(_received.slice(0, end).get_string_from_utf8()))
			_received = _received.slice(end + 1)
			end = _received.find(10)
	_since_retry += delta
	for bot: Bot in bots.values():
		if bot.walking and bot.in_room():
			_walk(bot, delta)
		_watch_names(bot)
	if _since_retry > 0.5:
		_since_retry = 0.0
		for bot: Bot in bots.values():
			_send_again(bot)
	return false


func _say(line: Dictionary) -> void:
	_control.put_data((JSON.stringify(line) + "\n").to_utf8_buffer())


func _obey(order: Dictionary) -> void:
	var bot: Bot = bots.get(order.get("bot", ""))
	var answer := {"ok": true}
	match str(order.op):
		"add":
			for name: String in order.bots:
				_add(name, int(order.seed), bool(order.get("real_delays", false)))
		"enter":
			answer = await _enter(bot, order)
		"walk":
			for name: String in order.bots:
				bots[name].walking = bool(order.on)
		"place":
			answer = await _place(bot, StringName(order.level), Vector2(order.at[0], order.at[1]))
		"say":
			_chat(bot, str(order.text))
		"match":
			_matches(bot).request(int(order.action), str(order.value), int(order.target), str(order.game))
		"everything":
			await _everything(bot)
		"leave":
			bot.token = ""
			if bool(order.logout):
				bot.net.logout()
			else:
				bot.net.go_offline()
			answer.ok = await _until(func() -> bool: return not bot.net.is_online())
			bot.logged_in = false
		"state":
			answer.state = {}
			for name in bots:
				answer.state[name] = _state(bots[name])
		"quit":
			for each: Bot in bots.values():
				each.net.disconnect_from_server()
			print("%s: %d clients" % [LAST_LINE, bots.size()])
			quit()
	answer.id = order.id
	_say(answer)


func _add(name: String, rng_seed: int, real_delays: bool) -> void:
	var bot := Bot.new()
	bot.name = name
	bot.rng.seed = hash("%d %s" % [rng_seed, name])
	var client := NetTestSupport.make_client(self, name.replace(" ", "_"))
	bot.net = client.net
	bot.player = client.player
	bots[name] = bot
	var screen := (load(SCREEN) as PackedScene).instantiate() as ConnectionScreen
	root.add_child(screen)
	bot.wiring = ConnectionWiring.new(bot.net, screen, ModeController.new())
	# NOT as in the game, which waits longer and longer (ConnectionWiring.RETRY_DELAYS: 1, 2, 4 … 30 s): every second, so
	# that a scenario does not last minutes. What depends on those waits only shows with "real_delays" in the order.
	if not real_delays:
		bot.wiring.delays.assign(range(60).map(func(_i: int) -> float: return 1.0))
	var net := bot.net
	net.auth_info.connect(func(_dev: bool, _client_id: String, _nonce: String) -> void:
		bot.greeted = true
		bot.keepalive = false
		if bot.wiring.is_resuming():
			bot.wiring.resume_login())
	net.logged_in.connect(func(_name: String, _major: String, _new: bool, _look: String) -> void:
		bot.logged_in = true
		if bot.wiring.is_resuming():
			bot.wiring.resume_room())
	net.login_refused.connect(func(reason: int) -> void:
		bot.refusal = reason
		_tell(bot, "login_refused", {"reason": reason}))
	net.join_refused.connect(func(reason: int) -> void:
		bot.refusal = reason
		_tell(bot, "join_refused", {"reason": reason}))
	net.session_received.connect(func(token: String) -> void: bot.token = token)
	net.connection_lost.connect(func() -> void:
		if net.offline:
			return  # it left by itself
		bot.lost += 1
		bot.greeted = false
		bot.logged_in = false
		bot.outbox.fail_all(ChatOutbox.LOST)
		_tell(bot, "lost", {"taken_over": net.taken_over}))
	net.room_joined.connect(func(code: String) -> void:
		bot.outbox.enter_room(code)
		_hear_matches(bot)
		_tell(bot, "room", {"code": code}))
	net.lobby.keepalive_received.connect(func() -> void: bot.keepalive = true)
	net.pinged.connect(func(ms: int) -> void: bot.pings.append(ms))
	net.chat_received.connect(func(_from: int, from_name: String, text: String) -> void:
		_tell(bot, "chat", {"from": from_name, "text": text, "room": net.room_code}))
	net.system_message.connect(func(text: String) -> void: _tell(bot, "system", {"text": text}))
	net.chat_confirmed.connect(func(id: int) -> void:
		_tell(bot, "confirmed", {"text": bot.outbox.entry(id).get("text", "")})
		bot.outbox.confirm(id))
	net.chat_refused.connect(func(id: int, reason: String) -> void:
		_tell(bot, "chat_refused", {"text": bot.outbox.entry(id).get("text", ""), "reason": reason})
		bot.outbox.drop(id))
	_matches(bot).received.connect(func(kind: StringName, data: Dictionary) -> void:
		if kind != &"snapshot":
			_tell(bot, "match", {"kind": kind, "data": data}))


func _tell(bot: Bot, event: String, more: Dictionary = {}) -> void:
	_say({"event": event, "bot": bot.name}.merged(more))


func _until(condition: Callable) -> bool:
	return await NetTestSupport.wait_until(self, condition, STEP_TIMEOUT)


## Connects if needed; logs in (`login`: [kind, value]); joins `room`, or a new private one for "new". Each step only when
## it is asked for. {ok, step, reason}: the step that failed, with the server's reason (-1: no answer).
func _enter(bot: Bot, order: Dictionary) -> Dictionary:
	var net := bot.net
	bot.refusal = -1
	bot.token = "" if order.has("login") else bot.token
	if not net.is_online():
		bot.greeted = false
		net.connect_to(str(order.url))
		if not await _until(func() -> bool: return net.is_online() and bot.greeted):
			return {"ok": false, "step": "connect", "reason": -1}
	if order.has("login"):
		var value := str(order.login[1])
		if str(order.login[0]) == NetLobby.LOGIN_SESSION:
			net.login_session(value)
		else:
			net.login_dev(value)
		await _until(func() -> bool: return bot.logged_in or bot.refusal >= 0 or not net.is_online())
		if not bot.logged_in:
			return {"ok": false, "step": "login", "reason": bot.refusal}
		await _until(func() -> bool: return not bot.token.is_empty())
	if order.has("room"):
		if str(order.room) == "new":
			net.create_room(bot.name, false)
		else:
			net.join(bot.name, str(order.room))
		await _until(func() -> bool: return bot.in_room() or bot.refusal >= 0)
		if not bot.in_room():
			return {"ok": false, "step": "join", "reason": bot.refusal}
	return {"ok": true, "room": net.room_code, "token": bot.token}


## Stands at `at` in `level` as Đi nhanh does it: the first position after an arrival is taken as it is near one of the
## level's arrival points. True once the server's own copy says so.
func _place(bot: Bot, level: StringName, at: Vector2) -> Dictionary:
	bot.net.set_level(NetClient.PRIVATE_LEVEL)
	await _until(func() -> bool: return bot.in_room() and bot.own_node().level_id == NetClient.PRIVATE_LEVEL)
	bot.player.position = at
	bot.net.set_level(level)
	return {"ok": await _until(func() -> bool:
		return bot.in_room() and bot.own_node().level_id == level and bot.own_node().net_position.distance_to(at) < 2.0)}


func _walk(bot: Bot, delta: float) -> void:
	bot.turn_in -= delta
	if bot.turn_in <= 0.0:
		bot.turn_in = TURN_SECONDS
		# Back towards the gate when far from it, so that everybody stays in one place of the campus.
		var home := NetServer.SPAWN - bot.player.position
		bot.heading = home.normalized() if home.length() > 200.0 else Vector2.from_angle(bot.rng.randf() * TAU)
	bot.player.position += bot.heading * WALK_SPEED * minf(delta, 0.1)


func _watch_names(bot: Bot) -> void:
	if bot.net.room == null:
		return
	var seen := {}
	for node: RemotePlayer in bot.net.room.players.get_children():
		if not node.display_name.is_empty() and not node.is_queued_for_deletion():
			seen[node.display_name] = int(seen.get(node.display_name, 0)) + 1
			bot.most_alike = maxi(bot.most_alike, seen[node.display_name])


func _chat(bot: Bot, text: String) -> void:
	var id := bot.outbox.add(ChatOutbox.ROOM, bot.net.room_code, text)
	_send(bot, bot.outbox.entry(id))


func _send(bot: Bot, entry: Dictionary) -> void:
	bot.net.send_chat(entry.text, entry.id)
	create_timer(ChatOutbox.SENDING_SECONDS).timeout.connect(bot.outbox.expire.bind(entry.id, entry.attempt))


## The player taps a line that did not go through.
func _send_again(bot: Bot) -> void:
	if not bot.in_room():
		return
	for entry in bot.outbox.entries(ChatOutbox.ROOM):
		if entry.state == ChatOutbox.State.FAILED:
			_send(bot, bot.outbox.retry(entry.id))


func _matches(bot: Bot) -> NetMatchLobby:
	return bot.net.lobby.get_node("Matches") as NetMatchLobby


## The court sports tell of a match through the room; table tennis tells through NetMatchLobby (_add).
func _hear_matches(bot: Bot) -> void:
	var room := bot.net.room
	for court: NetMatch in [room.match, room.football, room.badminton, room.pool]:
		if court.started.get_connections().is_empty():
			court.started.connect(func(info: Dictionary, _snapshot: PackedByteArray) -> void:
				_tell(bot, "match", {"kind": "start", "data": info}))
			court.ended.connect(func(result: Dictionary) -> void: _tell(bot, "match", {"kind": "end", "data": result}))
			court.refused.connect(func(reason: int) -> void: _tell(bot, "match", {"kind": "refused", "data": {"reason": reason}}))


## One request of each kind the game sends, for a recording that a fuzzer changes and sends again (tests/net/fuzz.py).
func _everything(bot: Bot) -> void:
	var net := bot.net
	var room := net.room
	net.request_rooms()
	net.report_quest_event(&"location", &"loc_gate_a")
	net.send_measure({"load": 1200, "link": "wifi", "fps": 60, "ping": 20})
	net.travel(&"football")
	net.save_profile(bot.name, &"major_cs", "{}")
	net.open_round(NetMatchLobby.PP, &"loc_pingpong_toa_a_1")
	net.finish_round(NetMatchLobby.PP, {"score": 11, "against": 3})
	net.request_board("piano", &"", "song_ode_to_joy_v2")
	net.request_profile(net.api.get_unique_id())
	net.report_checkin()
	net.send_piano_session(true, 0, "song_ode_to_joy_v2")
	net.send_piano_note(120, 60)
	net.send_piano_clap(net.api.get_unique_id())
	net.send_piano_duet(0, "song_ode_to_joy_v2")
	net.release_seat(net.request_seat("campus/GateA_Bench0"))
	room.classroom.request_state()
	room.classroom.sit(3)
	room.classroom.act(1, 1, 1, 2)
	net.friends.request_list()
	net.friends.send_request("Nobody Here")
	net.friends.answer(1, true)
	net.friends.whisper(1, "hello", 77)
	net.friends.meet(1, "gate")
	net.friends.send_letter(1, PackedInt32Array([0, 60, 200, 64]), 0)
	net.friends.request_letters()
	for court: NetMatch in [room.match, room.football, room.badminton, room.pool]:
		court.open(&"loc_basketball_court_1", &"1v1")
		court.choose_team(1)
		court.set_ready(true)
		court.start()
		court.send_input(1, 1, PackedInt32Array([1, 2, 3]))
		court.request_rating()
		court.leave()
	for action: int in NetMatchLobby.Action.values():
		_matches(bot).request(action, "ABC234", 1, NetMatchLobby.FOOTBALL)
	_matches(bot).move(1, 1, 1, 50)
	net.set_level(&"level_toa_a")
	await create_timer(0.3).timeout
	net.set_level(&"")
	await create_timer(0.3).timeout


func _state(bot: Bot) -> Dictionary:
	var net := bot.net
	var members: Array[Dictionary] = []
	if net.room != null:
		for node: RemotePlayer in net.room.players.get_children():
			if not node.is_queued_for_deletion():
				members.append({"name": node.display_name, "level": node.level_id, "x": node.net_position.x, "y": node.net_position.y})
	return {"online": net.is_online(), "in_room": bot.in_room(), "room": net.room_code, "members": members,
			"x": bot.player.position.x, "y": bot.player.position.y, "lost": bot.lost, "most_alike": bot.most_alike,
			"pings": bot.pings, "keepalive": bot.keepalive, "taken_over": net.taken_over, "token": bot.token,
			"unsent": bot.outbox.entries(ChatOutbox.ROOM).size()}
