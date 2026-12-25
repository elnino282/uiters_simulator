extends SceneTree
## The real server as its own process, with a probe: scenes/net/server_main.tscn unchanged, plus one JSON line on
## stdout per event, so that a test outside Godot (tests/net, tests/e2e) can wait for what happened instead of
## sleeping.
##   godot --headless --path game --script res://tests/support/probe_server.gd -- --port N --db /abs/x.db --dev-login
## The server reads its own arguments as always (NetConfig). The probe adds:
##   --certs-url=http://127.0.0.1:N/certs   where Google's keys are fetched from (a test's own key server)
##   --auth-timeout=<seconds>               the handshake limit; the server keeps Godot's 3 s without it
##   --newer-protocol                       speaks a newer protocol, so that every client is outdated
##   --parent=<pid>                         quits once that process is gone, so that a killed test run leaves no server
## Lines (`PROBE {json}`): started {port}, joined {peer}, left {peer}, room {peer, code, name, account}, and
## `state` {members: [{peer, account, name, room, level, x, y}]} whenever it changed (looked at every 0.2 s), and
## `pace` {fps}: the frames per real second of the last 5.

const SERVER_SCENE := "res://scenes/net/server_main.tscn"
const STATE_SECONDS := 0.2
const PARENT_SECONDS := 5.0
const PACE_MSEC := 5000

var server: NetServer
var _since: float = 0.0
var _last_state: String = ""
var _parent: String = ""
var _parent_since: float = 0.0
var _frames: int = 0
var _pace_since: int = 0


func _initialize() -> void:
	server = (load(SERVER_SCENE) as PackedScene).instantiate() as NetServer
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--certs-url="):
			var keys := GoogleKeys.new()
			keys.certs_url = argument.get_slice("=", 1)
			root.add_child(keys)
			server.google_keys = keys
		elif argument.begins_with("--parent="):
			_parent = argument.get_slice("=", 1)
	if OS.get_cmdline_user_args().has("--newer-protocol"):
		server.protocol_version = NetProtocol.VERSION + 1
	server.started.connect(_on_started)
	server.peer_joined.connect(func(peer: int) -> void: _say({"event": "joined", "peer": peer}))
	server.peer_left.connect(func(peer: int) -> void: _say({"event": "left", "peer": peer}))
	server.room_joined.connect(func(peer: int, code: String) -> void:
		_say({"event": "room", "peer": peer, "code": code, "account": server.login.account_of(peer)}))
	root.add_child(server)


func _process(delta: float) -> bool:
	_since += delta
	if _since >= STATE_SECONDS and server.login != null:
		_since = 0.0
		var members := _members()
		var state := JSON.stringify(members)
		if state != _last_state:
			_last_state = state
			_say({"event": "state", "members": members})
	# In real time: the engine shortens `delta` when it falls behind.
	_frames += 1
	var passed := Time.get_ticks_msec() - _pace_since
	if passed >= PACE_MSEC:
		_say({"event": "pace", "fps": snappedf(_frames * 1000.0 / passed, 0.1)})
		_frames = 0
		_pace_since += passed
	_parent_since += delta
	if not _parent.is_empty() and _parent_since >= PARENT_SECONDS:
		_parent_since = 0.0
		# OS.is_process_running() knows this process's own children only. `kill -0` asks and sends nothing; 1: no such process.
		if OS.execute("kill", ["-0", _parent]) == 1:
			quit()
	return false


func _on_started(port: int) -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--auth-timeout="):
			server.api.auth_timeout = float(argument.get_slice("=", 1))
	_say({"event": "started", "port": port})


func _members() -> Array[Dictionary]:
	var members: Array[Dictionary] = []
	for peer: int in server.login.logged_in_peers():
		var member := {"peer": peer, "account": server.login.account_of(peer), "name": "", "room": server.room_of(peer),
				"level": "", "x": 0.0, "y": 0.0}
		var room := server.lobby.room(member.room) if not str(member.room).is_empty() else null
		var node := room.player_node(peer) if room != null else null
		if node != null:
			member.merge({"name": node.display_name, "level": str(node.level_id), "x": snappedf(node.net_position.x, 0.1),
					"y": snappedf(node.net_position.y, 0.1)}, true)
		members.append(member)
	return members


func _say(line: Dictionary) -> void:
	print("PROBE ", JSON.stringify(line))
