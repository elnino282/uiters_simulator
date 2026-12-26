extends SceneTreeTest
## Real two-client WebSocket integration test for persistent server-authoritative position holds
## (Option A: PositionHolds JSON snapshot beside the database).
##
## godot --headless --path game --fixed-fps 60 --script res://tests/reconnect_restart_visibility_test.gd

const COURT_A := Vector2(478, -1886)
const COURT_B := Vector2(430, -1870)
const POS_EPS := 4.0

var _dir := ""
var _server: NetServer
var _clients: Array = []


func run_tests() -> void:
	_dir = OS.get_user_data_dir().path_join("test_pos_holds_%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(_dir)
	_test_validation_and_corrupt_files()
	_test_write_limits_and_online_priority()
	await _test_simultaneous_restart_reconnect()
	await _test_periodic_flush_clock_fixture()
	await _test_online_ttl_refresh_and_move_dirty()
	await _test_cross_room_and_floor_isolation()
	await _test_indoor_same_and_cross_floor()
	await _test_disconnect_before_first_position()
	await _test_sequential_and_repeated_reconnects()
	await _test_crash_snapshot_and_ttl_no_extend()
	await _test_account_deletion_erases_hold()
	await _test_notice_saves_and_expired_holds_leave_the_file()
	await _test_no_database_keeps_the_file()
	_test_first_reach_math_baseline()
	_cleanup_dir(_dir)


func _test_write_limits_and_online_priority() -> void:
	var sub := _dir.path_join("lim")
	DirAccess.make_dir_recursive_absolute(sub)
	var now := Time.get_unix_time_from_system()
	var levels := SharedLevels.new()
	var holds: Dictionary = {}
	# One online account with shorter expiry + MAX_ENTRIES offline accounts with longer expiry:
	# online must ALWAYS survive trimming.
	holds[99999] = {"campus": COURT_A, "level": &"", "at": COURT_A, "until_unix": now + 60.0, "online": true}
	for i in range(1, PositionHolds.MAX_ENTRIES + 5):
		holds[i] = {"campus": COURT_B, "level": &"", "at": COURT_B, "until_unix": now + 1000.0 + float(i), "online": false}
	check(PositionHolds.write(sub, holds, now, NetServer.POSITION_HOLD_SECONDS), "Write with overflow trims cleanly")
	var loaded := PositionHolds.read(sub, now, NetServer.POSITION_HOLD_SECONDS, levels)
	check_eq(loaded.size(), PositionHolds.MAX_ENTRIES, "Loaded snapshot obeys MAX_ENTRIES (%d)" % PositionHolds.MAX_ENTRIES)
	check(loaded.has(99999), "Online entry preserved ahead of offline holds during trim")
	check(not loaded.has(1), "Oldest offline entry evicted first during trim")
	check(loaded.has(PositionHolds.MAX_ENTRIES + 4), "Newest offline entry retained during trim")
	var raw_bytes := FileAccess.get_file_as_bytes(sub.path_join(PositionHolds.FILE_NAME)).size()
	check(raw_bytes <= PositionHolds.MAX_FILE_BYTES, "UTF-8 file size within MAX_FILE_BYTES (%d)" % raw_bytes)
	_cleanup_dir(sub)


func _test_periodic_flush_clock_fixture() -> void:
	var sub := _dir.path_join("flush")
	DirAccess.make_dir_recursive_absolute(sub)
	_server = _start_persisted_server(sub)
	var fake_time := [100.0]
	_server.uptime = func() -> float: return fake_time[0]
	_server._keepalive_at = 100.0
	_server._position_holds_checked_at = 100.0
	_server._position_holds_saved_at = 100.0
	_clients = [NetTestSupport.make_client(self, "FlushA")]
	await _enter_public(0, "Lan", "Flush Lan")
	await _place_at_court(0, COURT_A)
	var snap_path := sub.path_join(PositionHolds.FILE_NAME)
	# Before 30s elapsed: keepalive_tick must NOT write snapshot.
	fake_time[0] = 120.0
	_server.keepalive_tick()
	check(not FileAccess.file_exists(snap_path), "keepalive_tick before 30s does not write snapshot")
	# At 30s elapsed while dirty: keepalive_tick flushes snapshot and clears dirty.
	fake_time[0] = 130.0
	_server.keepalive_tick()
	check(FileAccess.file_exists(snap_path), "keepalive_tick at 30s flushes dirty snapshot")
	check(not _server._position_holds_dirty, "Dirty flag cleared after periodic flush")
	var mtime_before := FileAccess.get_modified_time(snap_path)
	# After another 30s with no movement: clean server does not rewrite needlessly.
	fake_time[0] = 165.0
	_server.keepalive_tick()
	check_eq(FileAccess.get_modified_time(snap_path), mtime_before, "Clean server does not rewrite snapshot")
	NetTestSupport.cleanup(_server, _clients)
	_server = null
	_clients.clear()
	_cleanup_dir(sub)
	await ticks(2)


func _test_online_ttl_refresh_and_move_dirty() -> void:
	var sub := _dir.path_join("ttlref")
	DirAccess.make_dir_recursive_absolute(sub)
	_server = _start_persisted_server(sub)
	var fake_up := [100.0]
	var fake_unix := [1_800_000_000.0]
	_server.uptime = func() -> float: return fake_up[0]
	_server.unix_time = func() -> float: return fake_unix[0]
	_server._keepalive_at = 100.0
	_server._position_holds_checked_at = 100.0
	_server._position_holds_saved_at = 100.0
	_clients = [NetTestSupport.make_client(self, "TtlA")]
	await _enter_public(0, "Lan", "Ttl Lan")
	var peer_id := (_clients[0].net as NetClient).api.get_unique_id()
	await NetTestSupport.wait_until(self, func() -> bool: return _server.lobby.room(RoomRules.PUBLIC_CODE).player_node(peer_id) != null)
	var acc := _server.login.account_of(peer_id)
	var node := _server.lobby.room(RoomRules.PUBLIC_CODE).player_node(peer_id)
	var offline_acc := 88888
	var offline_exp: float = fake_unix[0] + NetServer.POSITION_HOLD_SECONDS
	_server._position_holds[offline_acc] = {
		"campus": COURT_B, "level": &"", "at": COURT_B, "placed": 0,
		"until": fake_up[0] + NetServer.POSITION_HOLD_SECONDS, "until_unix": offline_exp,
	}
	_server._position_holds_dirty = false
	var snap_path := sub.path_join(PositionHolds.FILE_NAME)
	_server._move(node, COURT_A)
	check(_server._position_holds_dirty, "_move() marks snapshot dirty when position changes")
	check(not FileAccess.file_exists(snap_path), "_move() never writes snapshot directly")
	fake_up[0] += 30.0
	fake_unix[0] += 30.0
	_server.keepalive_tick()
	var snap_init := PositionHolds.read(sub, fake_unix[0], NetServer.POSITION_HOLD_SECONDS, SharedLevels.new())
	var online_init_exp := float(snap_init[acc].until_unix)
	check(not _server._position_holds_dirty and snap_init.has(acc), "Initial flush wrote online hold")
	# Step 30s at a time for 13 hours (1,560 ticks) calling keepalive_tick() every step.
	for _step in int((13.0 * 3600.0) / 30.0):
		fake_up[0] += 30.0
		fake_unix[0] += 30.0
		_server.keepalive_tick()
	var snap_after := PositionHolds.read(sub, fake_unix[0], NetServer.POSITION_HOLD_SECONDS, SharedLevels.new())
	check(snap_after.has(acc), "Online hold still present after 13h stepped idle")
	check(float(snap_after[acc].until_unix) > online_init_exp + 36000.0,
			"Online expires_at_unix actually refreshed (init=%.0f after=%.0f)" % [online_init_exp, float(snap_after[acc].until_unix)])
	check(snap_after.has(offline_acc) and absf(float(snap_after[offline_acc].until_unix) - offline_exp) < 0.01,
			"Offline hold expires_at_unix was NOT extended")
	NetTestSupport.cleanup(_server, _clients)
	_server = null
	_clients.clear()
	_cleanup_dir(sub)
	await ticks(2)


func _test_cross_room_and_floor_isolation() -> void:
	var sub := _dir.path_join("iso")
	DirAccess.make_dir_recursive_absolute(sub)
	_server = _start_persisted_server(sub)
	_clients = [
		NetTestSupport.make_client(self, "IsoA"),
		NetTestSupport.make_client(self, "IsoB"),
	]
	check(await _enter_public(0, "Lan", "Iso Lan"), "Iso A joins UIT")
	var net_b := _clients[1].net as NetClient
	net_b.connect_to(NetTestSupport.url(_server))
	await NetTestSupport.wait_until(self, net_b.is_online)
	await NetTestSupport.login(self, _clients[1], "Iso Binh")
	var b_joined := [false]
	net_b.room_joined.connect(func(_c: String) -> void: b_joined[0] = true, CONNECT_ONE_SHOT)
	net_b.create_room("Binh", false)
	await NetTestSupport.wait_until(self, func() -> bool: return b_joined[0])
	await ticks(4)
	check_eq(_remote_count(0), 0, "Cross-room isolation: A in UIT sees 0 players from private room")
	check_eq(_remote_count(1), 0, "Cross-room isolation: B in private room sees 0 players from UIT")
	var priv_code := net_b.room_code
	check(priv_code != RoomRules.PUBLIC_CODE and not priv_code.is_empty(), "B is in a distinct private room")
	var port := _server.port
	_server.stop()
	_server.free()
	for c: Dictionary in _clients:
		(c.net as NetClient).disconnect_from_server()
	await ticks(2)
	_server = _start_persisted_server(sub, port)
	check(await _enter_public(0, "Lan", "Iso Lan"), "Iso A rejoins UIT after restart")
	net_b.connect_to(NetTestSupport.url(_server))
	await NetTestSupport.wait_until(self, net_b.is_online)
	await NetTestSupport.login(self, _clients[1], "Iso Binh")
	b_joined[0] = false
	net_b.room_joined.connect(func(_c: String) -> void: b_joined[0] = true, CONNECT_ONE_SHOT)
	net_b.join("Binh", priv_code)
	await NetTestSupport.wait_until(self, func() -> bool: return b_joined[0])
	await ticks(4)
	check_eq(_remote_count(0), 0, "Post-restart cross-room isolation: A sees 0")
	check_eq(_remote_count(1), 0, "Post-restart cross-room isolation: B sees 0")
	NetTestSupport.cleanup(_server, _clients)
	_server = null
	_clients.clear()
	_cleanup_dir(sub)
	await ticks(2)


func _test_indoor_same_and_cross_floor() -> void:
	var sub := _dir.path_join("indoor")
	DirAccess.make_dir_recursive_absolute(sub)
	_server = _start_persisted_server(sub)
	_clients = [
		NetTestSupport.make_client(self, "IndA"),
		NetTestSupport.make_client(self, "IndB"),
	]
	check(await _enter_public(0, "Lan", "Ind Lan"), "Indoor A enters UIT")
	check(await _enter_public(1, "Binh", "Ind Binh"), "Indoor B enters UIT")
	await _place_at_court(0, COURT_A)
	await _place_at_court(1, COURT_B)
	var net_a := _clients[0].net as NetClient
	var net_b := _clients[1].net as NetClient
	var id_a := net_a.api.get_unique_id()
	var id_b := net_b.api.get_unique_id()
	var f1 := &"level_toa_c_f1"
	var f2 := &"level_toa_c_f2"
	var levels := load("res://data/net/shared_levels.tres") as SharedLevels
	var arrivals := levels.arrivals_of(f1)
	var pos_a := Vector2(900, 200)
	var pos_b := Vector2(1050, 200)
	# Prove both test coordinates are strictly beyond ARRIVAL_REACH from EVERY arrival point.
	for arr: Vector2 in arrivals:
		check(pos_a.distance_to(arr) > NetMovementRules.ARRIVAL_REACH,
				"pos_a (%.0f,%.0f) is > ARRIVAL_REACH from arrival %s" % [pos_a.x, pos_a.y, arr])
		check(pos_b.distance_to(arr) > NetMovementRules.ARRIVAL_REACH,
				"pos_b (%.0f,%.0f) is > ARRIVAL_REACH from arrival %s" % [pos_b.x, pos_b.y, arr])
	# Negative control: without persisted indoor anchor, pos_a cannot be accepted directly.
	var neg_a := NetMovementRules.place(pos_a, arrivals, NetMovementRules.ARRIVAL_REACH)
	check(neg_a.distance_to(pos_a) > 200.0,
			"Negative control: without indoor anchor, pos_a is clamped %.1f px away" % neg_a.distance_to(pos_a))

	# Create real LevelPresence nodes for both clients bound to level_toa_c_f1.
	var presence_a := LevelPresence.new()
	var presence_b := LevelPresence.new()
	root.add_child(presence_a)
	root.add_child(presence_b)
	presence_a.bind(net_a, f1)
	presence_b.bind(net_b, f1)

	# 1. Both enter level_toa_c_f1 via real WebSocket NetClient.set_level(), then walk to pos_a / pos_b.
	net_a.set_level(f1)
	net_b.set_level(f1)
	check(await NetTestSupport.wait_until(self, func() -> bool:
		var r := _server.lobby.room(RoomRules.PUBLIC_CODE)
		if r == null:
			return false
		var na := r.player_node(id_a)
		var nb := r.player_node(id_b)
		return na != null and nb != null and na.level_id == f1 and nb.level_id == f1),
		"Pre-restart: server accepts both clients entering level_toa_c_f1")
	(_clients[0].player as Node2D).position = pos_a
	(_clients[1].player as Node2D).position = pos_b
	check(await NetTestSupport.walk_on_server(self, _server, id_a, pos_a, f1), "A moves validly to pos_a on f1")
	check(await NetTestSupport.walk_on_server(self, _server, id_b, pos_b, f1), "B moves validly to pos_b on f1")
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return _sees_proxy_at(presence_a, id_b, pos_b) and _sees_proxy_at(presence_b, id_a, pos_a)),
		"Pre-restart: real LevelPresence proxies visible at pos_a/pos_b on f1")

	# 2. Restart server while both are online at far indoor coordinates.
	var port := _server.port
	_server.stop()
	_server.free()
	for c: Dictionary in _clients:
		(c.net as NetClient).disconnect_from_server()
	await ticks(2)
	var snap := PositionHolds.read(sub, Time.get_unix_time_from_system(), NetServer.POSITION_HOLD_SECONDS, levels)
	check(snap.size() == 2, "Indoor snapshot saved both accounts")
	var acc_positions := []
	for acc_key: int in snap.keys():
		check_eq(snap[acc_key].level, f1, "Snapshot stores real shared level_toa_c_f1")
		acc_positions.append(snap[acc_key].at)
	check(acc_positions.any(func(p: Vector2) -> bool: return p.distance_to(pos_a) <= POS_EPS),
			"Snapshot stores exact pos_a")
	check(acc_positions.any(func(p: Vector2) -> bool: return p.distance_to(pos_b) <= POS_EPS),
			"Snapshot stores exact pos_b")

	# 3. Reconnect both into the same room (NO manual server position assignment!).
	_server = _start_persisted_server(sub, port)
	check(await _enter_public(0, "Lan", "Ind Lan"), "Post-restart: Indoor A rejoins UIT")
	check(await _enter_public(1, "Binh", "Ind Binh"), "Post-restart: Indoor B rejoins UIT")
	id_a = net_a.api.get_unique_id()
	id_b = net_b.api.get_unique_id()
	check(await NetTestSupport.wait_until(self, func() -> bool:
		var r := _server.lobby.room(RoomRules.PUBLIC_CODE)
		if r == null:
			return false
		var na := r.player_node(id_a)
		var nb := r.player_node(id_b)
		return na != null and nb != null and na.level_id == f1 and nb.level_id == f1 \
				and na.net_position.distance_to(pos_a) <= POS_EPS \
				and nb.net_position.distance_to(pos_b) <= POS_EPS),
		"Post-restart: server restores both players to level_toa_c_f1 at far indoor positions")
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return _sees_proxy_at(presence_a, id_b, pos_b) and _sees_proxy_at(presence_b, id_a, pos_a)),
		"Post-restart: real LevelPresence proxies visible at restored pos_a/pos_b")

	# 4. Move B to level_toa_c_f2 (real floor swap rebinds B's LevelPresence to f2): proxies must disappear two-way.
	(_clients[1].player as Node2D).position = Vector2(544, 304)
	net_b.set_level(f2)
	presence_b.bind(net_b, f2)
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return presence_a.proxy_of(id_b) == null and presence_b.proxy_of(id_a) == null),
		"Cross-floor: LevelPresence proxies disappear two-way")

	# 5. Return B to level_toa_c_f1 (rebind B's LevelPresence to f1): proxies reappear two-way.
	(_clients[1].player as Node2D).position = Vector2(544, 300)
	net_b.set_level(f1)
	presence_b.bind(net_b, f1)
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return presence_a.proxy_of(id_b) != null and presence_b.proxy_of(id_a) != null),
		"B returns to f1: LevelPresence proxies reappear two-way")

	# 6. Exit indoor for A -> restored to COURT_A and proxy removed on B. As in the game, the player stands outside before
	# its level changes: its next position would otherwise still be the one inside.
	(_clients[0].player as Node2D).position = COURT_A
	net_a.set_level(&"")
	check(await NetTestSupport.wait_until(self, func() -> bool:
		var r := _server.lobby.room(RoomRules.PUBLIC_CODE)
		var na := r.player_node(id_a) if r != null else null
		return na != null and not na.away and na.net_position.distance_to(COURT_A) <= POS_EPS \
				and presence_b.proxy_of(id_a) == null),
		"Exiting indoor restores A to COURT_A and clears proxy on B")

	presence_a.free()
	presence_b.free()
	NetTestSupport.cleanup(_server, _clients)
	_server = null
	_clients.clear()
	_cleanup_dir(sub)
	await ticks(2)


func _sees_proxy_at(presence: LevelPresence, remote_peer: int, expected: Vector2) -> bool:
	var proxy := presence.proxy_of(remote_peer)
	return proxy != null and proxy.is_visible_in_tree() and proxy.position.distance_to(expected) <= POS_EPS


func _test_disconnect_before_first_position() -> void:
	var sub := _dir.path_join("dropfirst")
	DirAccess.make_dir_recursive_absolute(sub)
	_server = _start_persisted_server(sub)
	_clients = [NetTestSupport.make_client(self, "DropA")]
	await _enter_public(0, "Lan", "Drop Lan")
	await _place_at_court(0, COURT_A)
	var acc := _server.login.account_of((_clients[0].net as NetClient).api.get_unique_id())
	var port := _server.port
	_server.stop()
	_server.free()
	(_clients[0].net as NetClient).disconnect_from_server()
	await ticks(2)

	# Reconnect then disconnect BEFORE sending any movement report: persisted court hold must remain.
	_server = _start_persisted_server(sub, port)
	check(await _enter_public(0, "Lan", "Drop Lan"), "Client joins S2 before first position")
	await ticks(2)
	(_clients[0].net as NetClient).disconnect_from_server()
	await ticks(4)
	_server.stop()
	_server.free()
	var after := PositionHolds.read(sub, Time.get_unix_time_from_system(), NetServer.POSITION_HOLD_SECONDS, SharedLevels.new())
	check(after.has(acc) and after[acc].campus.distance_to(COURT_A) <= POS_EPS,
			"Disconnect before first position preserves court hold")
	_server = null
	_clients.clear()
	_cleanup_dir(sub)
	await ticks(2)


func _test_first_reach_math_baseline() -> void:
	# Exact math against current NetMovementRules.FIRST_REACH (160 px):
	var clamped := NetMovementRules.place(COURT_A, PackedVector2Array([NetServer.SPAWN]), NetMovementRules.FIRST_REACH)
	var dist := clamped.distance_to(COURT_A)
	check(is_equal_approx(NetMovementRules.FIRST_REACH, 160.0), "FIRST_REACH stays unchanged at 160 px")
	check(dist > 1850.0 and dist < 1860.0,
			"Baseline math: without hold, SPAWN->court leaves %.1f px clamped distance" % dist)


func _test_validation_and_corrupt_files() -> void:
	var sub := _dir.path_join("val")
	DirAccess.make_dir_recursive_absolute(sub)
	var now := Time.get_unix_time_from_system()
	var levels := SharedLevels.new()
	check(PositionHolds.read("", now, NetServer.POSITION_HOLD_SECONDS, levels).is_empty(),
			"Empty maintenance_dir returns no holds")
	check(PositionHolds.read(sub, now, NetServer.POSITION_HOLD_SECONDS, levels).is_empty(),
			"Missing snapshot file returns no holds")
	check(not PositionHolds.write("", {1: {}}, now, NetServer.POSITION_HOLD_SECONDS),
			"Empty maintenance_dir refuses to write")

	var path := sub.path_join(PositionHolds.FILE_NAME)
	for bad: String in [
		"",
		"{bad json",
		"[]",
		"{\"version\":99,\"holds\":{}}",
		"{\"version\":1,\"holds\":[]}",
	]:
		_write_raw(path, bad)
		allow_error("NetServer: ignoring", "expected warning for damaged position_holds.json")
		check(PositionHolds.read(sub, now, NetServer.POSITION_HOLD_SECONDS, levels).is_empty(),
				"Damaged file ignored: %s" % bad)

	# Mixed valid + invalid entries: only the valid entry survives.
	var mixed := {
		"version": 1,
		"holds": {
			"10": {"campus": [478, -1886], "level": "", "at": [478, -1886], "expires_at_unix": now + 3600.0},
			"0": {"campus": [0, 0], "level": "", "at": [0, 0], "expires_at_unix": now + 3600.0},
			"-5": {"campus": [0, 0], "level": "", "at": [0, 0], "expires_at_unix": now + 3600.0},
			"abc": {"campus": [0, 0], "level": "", "at": [0, 0], "expires_at_unix": now + 3600.0},
			"11": {"campus": [478, -1886], "level": "", "at": [478, -1886], "expires_at_unix": now - 10.0},
			"12": {"campus": [99999, 99999], "level": "", "at": [99999, 99999], "expires_at_unix": now + 3600.0},
			"13": {"campus": [0, 0], "level": "unknown_fake_level", "at": [0, 0], "expires_at_unix": now + 3600.0},
			"14": {"campus": ["x", 0], "level": "", "at": [0, 0], "expires_at_unix": now + 3600.0},
			"15": {"campus": [0, 0], "level": "", "at": [0, 0]},
			"16": "not_an_object",
		},
	}
	_write_raw(path, JSON.stringify(mixed))
	var parsed := PositionHolds.read(sub, now, NetServer.POSITION_HOLD_SECONDS, levels)
	check_eq(parsed.size(), 1, "Only the single valid entry survives mixed corrupt file")
	check(parsed.has(10), "Valid account 10 loaded")
	check_eq(parsed[10].campus, Vector2(478, -1886), "Account 10 campus position preserved exactly")
	_cleanup_dir(sub)


func _test_simultaneous_restart_reconnect() -> void:
	var sub := _dir.path_join("sim")
	DirAccess.make_dir_recursive_absolute(sub)
	_server = _start_persisted_server(sub)
	_clients = [
		NetTestSupport.make_client(self, "RecA"),
		NetTestSupport.make_client(self, "RecB"),
	]
	check(await _enter_public(0, "Lan", "An Lan"), "A joins public room on S1")
	check(await _enter_public(1, "Binh", "Binh An"), "B joins public room on S1")
	await _place_at_court(0, COURT_A)
	await _place_at_court(1, COURT_B)

	var acc_a := _server.login.account_of((_clients[0].net as NetClient).api.get_unique_id())
	var acc_b := _server.login.account_of((_clients[1].net as NetClient).api.get_unique_id())
	check(acc_a > 0 and acc_b > 0 and acc_a != acc_b, "Two distinct stable accounts (%d, %d)" % [acc_a, acc_b])

	check(await _wait_sees_at(0, 1, COURT_B), "Pre-restart: A sees B at court")
	check(await _wait_sees_at(1, 0, COURT_A), "Pre-restart: B sees A at court")

	# Graceful stop while both are online -> saves snapshot before closing sockets/freeing nodes.
	var port := _server.port
	_server.stop()
	_server.free()
	_server = null
	for c: Dictionary in _clients:
		(c.net as NetClient).disconnect_from_server()
	await ticks(2)

	var snap_path := sub.path_join(PositionHolds.FILE_NAME)
	check(FileAccess.file_exists(snap_path), "Snapshot file written on graceful shutdown")
	var snap := PositionHolds.read(sub, Time.get_unix_time_from_system(), NetServer.POSITION_HOLD_SECONDS, load("res://data/net/shared_levels.tres") as SharedLevels)
	check(snap.has(acc_a) and snap.has(acc_b), "Snapshot contains both online accounts")
	check(snap[acc_a].campus.distance_to(COURT_A) <= POS_EPS, "Snapshot A campus matches court")
	check(snap[acc_b].campus.distance_to(COURT_B) <= POS_EPS, "Snapshot B campus matches court")

	# Start fresh S2 on the same folder/DB and reconnect both clients simultaneously while standing still.
	_server = _start_persisted_server(sub, port)
	(_clients[0].player as Node2D).position = COURT_A
	(_clients[1].player as Node2D).position = COURT_B
	var t_connect := Time.get_ticks_msec()
	(_clients[0].net as NetClient).connect_to(NetTestSupport.url(_server))
	(_clients[1].net as NetClient).connect_to(NetTestSupport.url(_server))
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return (_clients[0].net as NetClient).is_online() and (_clients[1].net as NetClient).is_online()),
		"Both clients reconnect simultaneously to S2")
	check(await NetTestSupport.login(self, _clients[0], "An Lan"), "A re-logs into S2")
	check(await NetTestSupport.login(self, _clients[1], "Binh An"), "B re-logs into S2")
	var connect_login_ms := Time.get_ticks_msec() - t_connect

	var joined := [false, false]
	(_clients[0].net as NetClient).room_joined.connect(func(_c: String) -> void: joined[0] = true, CONNECT_ONE_SHOT)
	(_clients[1].net as NetClient).room_joined.connect(func(_c: String) -> void: joined[1] = true, CONNECT_ONE_SHOT)
	(_clients[0].net as NetClient).join("Lan", RoomRules.PUBLIC_CODE)
	(_clients[1].net as NetClient).join("Binh", RoomRules.PUBLIC_CODE)
	check(await NetTestSupport.wait_until(self, func() -> bool: return joined[0] and joined[1]),
			"Both clients join UIT simultaneously on S2")

	var start_frame := Engine.get_process_frames()
	var t0 := Time.get_ticks_msec()
	var seen := await NetTestSupport.wait_until(self, func() -> bool:
		return _sees_at(0, 1, COURT_B) and _sees_at(1, 0, COURT_A))
	var frames := Engine.get_process_frames() - start_frame
	var elapsed_ms := Time.get_ticks_msec() - t0
	print("RECONNECT_SIM_METRIC: connect_login_ms=%d frames=%d ms=%d err_a=%.2f err_b=%.2f" % [
		connect_login_ms, frames, elapsed_ms,
		_server.lobby.room(RoomRules.PUBLIC_CODE).player_node((_clients[0].net as NetClient).api.get_unique_id()).net_position.distance_to(COURT_A),
		_server.lobby.room(RoomRules.PUBLIC_CODE).player_node((_clients[1].net as NetClient).api.get_unique_id()).net_position.distance_to(COURT_B),
	])
	check(seen, "After restart (standing still), both clients see each other at court (frames=%d, ms=%d)" % [frames, elapsed_ms])
	check_eq(_server.members(RoomRules.PUBLIC_CODE).size(), 2, "Server has exactly 2 members")
	check_eq(_remote_count(0), 1, "Client A sees exactly 1 opponent (no duplicate/ghost)")
	check_eq(_remote_count(1), 1, "Client B sees exactly 1 opponent (no duplicate/ghost)")
	var id_a := (_clients[0].net as NetClient).api.get_unique_id()
	var id_b := (_clients[1].net as NetClient).api.get_unique_id()
	check_eq(_server.login.account_of(id_a), acc_a, "Account A preserved across restart")
	check_eq(_server.login.account_of(id_b), acc_b, "Account B preserved across restart")
	var srv_a := _server.lobby.room(RoomRules.PUBLIC_CODE).player_node(id_a)
	var srv_b := _server.lobby.room(RoomRules.PUBLIC_CODE).player_node(id_b)
	check(srv_a.net_position.distance_to(COURT_A) <= POS_EPS, "Server A at court (err=%.2f px)" % srv_a.net_position.distance_to(COURT_A))
	check(srv_b.net_position.distance_to(COURT_B) <= POS_EPS, "Server B at court (err=%.2f px)" % srv_b.net_position.distance_to(COURT_B))
	check(not srv_a.away and not srv_b.away, "Both players remain on campus (level isolation intact)")

	NetTestSupport.cleanup(_server, _clients)
	_server = null
	_clients.clear()
	_cleanup_dir(sub)
	await ticks(2)


func _test_sequential_and_repeated_reconnects() -> void:
	var sub := _dir.path_join("seq")
	DirAccess.make_dir_recursive_absolute(sub)
	_server = _start_persisted_server(sub)
	_clients = [
		NetTestSupport.make_client(self, "SeqA"),
		NetTestSupport.make_client(self, "SeqB"),
	]
	await _enter_public(0, "Lan", "Seq Lan")
	await _enter_public(1, "Binh", "Seq Binh")
	await _place_at_court(0, COURT_A)
	await _place_at_court(1, COURT_B)

	for round_idx in 5:
		var port := _server.port
		_server.stop()
		_server.free()
		for c: Dictionary in _clients:
			(c.net as NetClient).disconnect_from_server()
		await ticks(2)
		_server = _start_persisted_server(sub, port)
		var first_idx := round_idx % 2
		var second_idx := 1 - first_idx
		(_clients[first_idx].player as Node2D).position = COURT_A if first_idx == 0 else COURT_B
		(_clients[second_idx].player as Node2D).position = COURT_A if second_idx == 0 else COURT_B
		check(await _enter_public(first_idx, "Lan" if first_idx == 0 else "Binh", "Seq Lan" if first_idx == 0 else "Seq Binh"),
				"Round %d: first client (%d) reconnects" % [round_idx, first_idx])
		check(await _enter_public(second_idx, "Lan" if second_idx == 0 else "Binh", "Seq Lan" if second_idx == 0 else "Seq Binh"),
				"Round %d: second client (%d) reconnects" % [round_idx, second_idx])
		var sf := Engine.get_process_frames()
		var t0 := Time.get_ticks_msec()
		var ok := await _wait_sees_at(0, 1, COURT_B) and await _wait_sees_at(1, 0, COURT_A)
		var frames := Engine.get_process_frames() - sf
		var ms := Time.get_ticks_msec() - t0
		check(ok, "Round %d: both see each other at court (frames=%d, ms=%d)" % [round_idx, frames, ms])
		check(frames <= 300, "Round %d: visibility converges within frame cap (%d)" % [round_idx, frames])

	NetTestSupport.cleanup(_server, _clients)
	_server = null
	_clients.clear()
	_cleanup_dir(sub)
	await ticks(2)


func _test_crash_snapshot_and_ttl_no_extend() -> void:
	var sub := _dir.path_join("crash")
	DirAccess.make_dir_recursive_absolute(sub)
	_server = _start_persisted_server(sub)
	_clients = [NetTestSupport.make_client(self, "CrashA")]
	await _enter_public(0, "Lan", "Crash Lan")
	await _place_at_court(0, COURT_A)
	var acc := _server.login.account_of((_clients[0].net as NetClient).api.get_unique_id())

	# Simulate periodic flush writing the snapshot, then abrupt crash (no graceful stop save).
	_server._save_position_holds()
	var snap1 := PositionHolds.read(sub, Time.get_unix_time_from_system(), NetServer.POSITION_HOLD_SECONDS, SharedLevels.new())
	check(snap1.has(acc), "Periodic snapshot recorded online account before crash")
	var orig_exp := float(snap1[acc].until_unix)
	_server.api.multiplayer_peer.close()
	_server.api.multiplayer_peer = OfflineMultiplayerPeer.new()
	_server.api = null
	_server.free()
	(_clients[0].net as NetClient).disconnect_from_server()
	await ticks(2)

	# Restart from crash snapshot without client logging in; save again and ensure offline TTL is NOT extended.
	_server = _start_persisted_server(sub)
	_server._save_position_holds()
	var snap2 := PositionHolds.read(sub, Time.get_unix_time_from_system(), NetServer.POSITION_HOLD_SECONDS, SharedLevels.new())
	check(snap2.has(acc), "Crash snapshot reloaded on S2")
	check(float(snap2[acc].until_unix) <= orig_exp + 0.01,
			"Restarting server does not extend offline hold TTL (%.1f <= %.1f)" % [float(snap2[acc].until_unix), orig_exp])

	NetTestSupport.cleanup(_server, _clients)
	_server = null
	_clients.clear()
	_cleanup_dir(sub)
	await ticks(2)


func _test_account_deletion_erases_hold() -> void:
	var sub := _dir.path_join("del")
	DirAccess.make_dir_recursive_absolute(sub)
	_server = _start_persisted_server(sub)
	_clients = [NetTestSupport.make_client(self, "DelA")]
	await _enter_public(0, "Lan", "Del Lan")
	await _place_at_court(0, COURT_A)
	var peer_id := (_clients[0].net as NetClient).api.get_unique_id()
	var acc := _server.login.account_of(peer_id)
	_server._save_position_holds()
	check(PositionHolds.read(sub, Time.get_unix_time_from_system(), NetServer.POSITION_HOLD_SECONDS, SharedLevels.new()).has(acc),
			"Hold exists before account deletion")
	_server._on_account_deletion_requested(peer_id)
	await ticks(2)
	check(not PositionHolds.read(sub, Time.get_unix_time_from_system(), NetServer.POSITION_HOLD_SECONDS, SharedLevels.new()).has(acc),
			"Account deletion immediately removes hold from persisted snapshot")
	NetTestSupport.cleanup(_server, _clients)
	_server = null
	_clients.clear()
	_cleanup_dir(sub)
	await ticks(2)


## A deploy ends the server without stop(): its notice saves what changed since the last flush. And nobody has to play
## for an expired hold to leave the file.
func _test_notice_saves_and_expired_holds_leave_the_file() -> void:
	var sub := _dir.path_join("notice")
	DirAccess.make_dir_recursive_absolute(sub)
	_server = _start_persisted_server(sub)
	_clients = [NetTestSupport.make_client(self, "NoticeA")]
	await _enter_public(0, "Lan", "Notice Lan")
	await _place_at_court(0, COURT_A)
	var acc := _server.login.account_of((_clients[0].net as NetClient).api.get_unique_id())
	var snap_path := sub.path_join(PositionHolds.FILE_NAME)
	_server.check_maintenance()
	check(not FileAccess.file_exists(snap_path), "Without a notice the holds wait for the periodic flush")
	_write_raw(sub.path_join(ServerMaintenance.NOTICE_FILE),
			JSON.stringify({"at": int(Time.get_unix_time_from_system()) + 60, "text": ""}))
	_server.check_maintenance()
	var levels := SharedLevels.new()
	var noticed := PositionHolds.read(sub, Time.get_unix_time_from_system(), NetServer.POSITION_HOLD_SECONDS, levels)
	check(noticed.has(acc) and (noticed[acc].campus as Vector2).distance_to(COURT_A) <= POS_EPS,
			"A deploy's notice saves where the player stands")
	(_clients[0].net as NetClient).disconnect_from_server()
	check(await NetTestSupport.wait_until(self, func() -> bool: return _server._room_of.is_empty()), "The player left")
	_server._save_position_holds()
	check(FileAccess.get_file_as_string(snap_path).contains('"%d"' % acc), "The hold of a player who left is in the file")
	var later := float(_server.uptime.call()) + NetServer.POSITION_HOLD_SECONDS + 60.0
	_server.uptime = func() -> float: return later
	_server.keepalive_tick()
	check(not FileAccess.get_file_as_string(snap_path).contains('"%d"' % acc), "An expired hold leaves the file while nobody plays")
	NetTestSupport.cleanup(_server, _clients)
	_server = null
	_clients.clear()
	_cleanup_dir(sub)
	await ticks(2)


## A server that cannot open its database lets nobody in; its stop must not empty the file of the last good run.
func _test_no_database_keeps_the_file() -> void:
	var sub := _dir.path_join("nodb")
	DirAccess.make_dir_recursive_absolute(sub.path_join("accounts.sqlite"))  # a folder where the file should be
	var now := Time.get_unix_time_from_system()
	PositionHolds.write(sub, {7: {"campus": COURT_A, "level": &"", "at": COURT_A, "until_unix": now + 600.0}}, now,
			NetServer.POSITION_HOLD_SECONDS)
	var before := FileAccess.get_file_as_string(sub.path_join(PositionHolds.FILE_NAME))
	expect_error("cannot open the accounts database")
	expect_error("unable to open database file")
	_server = _start_persisted_server(sub)
	_server.stop()
	check_eq(FileAccess.get_file_as_string(sub.path_join(PositionHolds.FILE_NAME)), before, "The file is unchanged")
	_server.free()
	_server = null
	_cleanup_dir(sub)
	await ticks(2)


func _start_persisted_server(dir: String, fixed_port: int = 0) -> NetServer:
	var srv := (load(NetTestSupport.SERVER_SCENE) as PackedScene).instantiate() as NetServer
	srv.name = "Server"
	srv.start_on_ready = false
	srv.dev_login = true
	srv.maintenance_dir = dir
	srv.db_path = dir.path_join("accounts.sqlite")
	root.add_child(srv)
	NetTestSupport.allow_late_packets(self)
	if fixed_port > 0:
		srv.port = fixed_port
		var err := srv.start()
		if err != OK:
			NetTestSupport.start_on_free_port(srv)
	else:
		NetTestSupport.start_on_free_port(srv)
	return srv


func _enter_public(index: int, display_name: String, login_name: String) -> bool:
	var net := _clients[index].net as NetClient
	if not net.is_online():
		net.connect_to(NetTestSupport.url(_server))
		if not await NetTestSupport.wait_until(self, net.is_online):
			return false
		if not await NetTestSupport.login(self, _clients[index], login_name):
			return false
	var done := [false]
	net.room_joined.connect(func(_c: String) -> void: done[0] = true, CONNECT_ONE_SHOT)
	net.join(display_name, RoomRules.PUBLIC_CODE)
	return await NetTestSupport.wait_until(self, func() -> bool: return done[0])


func _place_at_court(index: int, where: Vector2) -> void:
	var net := _clients[index].net as NetClient
	var peer_id := net.api.get_unique_id()
	var room := _server.lobby.room(RoomRules.PUBLIC_CODE)
	await NetTestSupport.wait_until(self, func() -> bool: return room.player_node(peer_id) != null)
	var node := room.player_node(peer_id)
	# Use server-authoritative move fixture (mirrors Đi nhanh) then sync client position.
	_server._move(node, where)
	_server._unplaced.erase(peer_id)
	_server._position_holds_dirty = true
	(_clients[index].player as Node2D).position = where
	await ticks(6)


func _remote_count(viewer_idx: int) -> int:
	var viewer_net := _clients[viewer_idx].net as NetClient
	var room := viewer_net.lobby.room(viewer_net.room_code)
	check(room != null, "Viewer %d room '%s' exists before counting remotes" % [viewer_idx, viewer_net.room_code])
	if room == null:
		return -1
	check(room.player_node(viewer_net.api.get_unique_id()) != null,
			"Viewer %d has local player node in '%s'" % [viewer_idx, viewer_net.room_code])
	var count := 0
	for child in room.get_node("Players").get_children():
		if child is RemotePlayer and (child as RemotePlayer).peer_id != viewer_net.api.get_unique_id():
			count += 1
	return count


func _sees_at(viewer_idx: int, target_idx: int, expected: Vector2) -> bool:
	var viewer_net := _clients[viewer_idx].net as NetClient
	var target_peer := (_clients[target_idx].net as NetClient).api.get_unique_id()
	var room := viewer_net.lobby.room(RoomRules.PUBLIC_CODE)
	if room == null:
		return false
	var node := room.player_node(target_peer)
	return node != null and node.is_visible_in_tree() and not node.away \
			and node.net_position.distance_to(expected) <= POS_EPS \
			and node.position.distance_to(expected) <= POS_EPS


func _wait_sees_at(viewer_idx: int, target_idx: int, expected: Vector2) -> bool:
	return await NetTestSupport.wait_until(self, func() -> bool: return _sees_at(viewer_idx, target_idx, expected))


func _write_raw(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _cleanup_dir(dir: String) -> void:
	if dir.is_empty() or not DirAccess.dir_exists_absolute(dir):
		return
	var da := DirAccess.open(dir)
	if da != null:
		da.list_dir_begin()
		var name := da.get_next()
		while not name.is_empty():
			if not da.current_is_dir():
				DirAccess.remove_absolute(dir.path_join(name))
			else:
				_cleanup_dir(dir.path_join(name))
			name = da.get_next()
		da.list_dir_end()
	DirAccess.remove_absolute(dir)
