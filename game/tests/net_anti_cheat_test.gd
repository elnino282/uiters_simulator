extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/net_anti_cheat_test.gd
## Anti-cheat on the server (audit 2026-12-11). SEC-M2: the movement budget (NetMovementRules.refill/reach: an honest
## walk with bunched packets is followed, a flood of positions moves no faster than walking), the first position's
## place (near where the server holds the player or the spawn point on the campus, near a door, stair or lift in a
## shared level, whose list matches every level's spawns), and with a real server: a far first report, a flood, a
## session picked up again or started on another device, and a first position inside a level. SEC-H2: the piano's
## notes only count through ServerPiano's limits and in time with the round (PianoScoreGame.notes_on_time): the whole
## chart sent at once is dropped and its perfect summary refused, while an honest play, whose last batch comes after
## its session ended, is saved, also when the link stalled or was lost in the middle. SEC-M3: an NPC match's winner must be the side its score names (pool's foul on the 8
## aside), and statistics keep only short snake_case names.

const LEVEL_A := &"level_toa_a"
const LEVEL_C1 := &"level_toa_c_f1"
const LEVEL_C2 := &"level_toa_c_f2"
const PIANO_PLACE := &"loc_piano_toa_a"
const AT_PIANO := Vector2(664, 512)  # the playing spot in front of the piano in toa_a_f1.tscn
const SONG := &"song_ode_to_joy_v2"  # the song marked "keep" (tests/test_piano_song.py)
const KEY := "song_ode_to_joy_v2:hard"
const PARAMS: PianoParams = preload("res://data/minigames/piano/piano.tres")

var shared: SharedLevels = preload("res://data/net/shared_levels.tres")


func run_tests() -> void:
	_test_budget()
	_test_place()
	_test_arrivals_match_spawns()
	_test_note_timing()
	_test_npc_winner()
	_test_stat_keys()
	await _test_movement_online()
	await _test_piano_online()
	await _test_piano_reconnect()


func _test_budget() -> void:
	var walk := NetMovementRules.MAX_SPEED * NetMovementRules.TOLERANCE
	check(is_equal_approx(NetMovementRules.refill(0.0, 0.05), walk * 0.05), "The budget refills at the walking speed with its tolerance")
	check(is_equal_approx(NetMovementRules.refill(0.0, 10.0), NetMovementRules.MAX_BUDGET), "and saves up at most MAX_BUDGET")
	check(is_equal_approx(NetMovementRules.MAX_BUDGET, walk * NetMovementRules.MAX_ELAPSED + NetMovementRules.SLACK),
			"(MAX_ELAPSED of walking plus SLACK)")
	check_eq(NetMovementRules.refill(5.0, -1.0), 5.0, "A clock that went back adds nothing")
	var from := Vector2(10, 10)
	check_eq(NetMovementRules.reach(from, from + Vector2(3, 4), 5.0), from + Vector2(3, 4), "A step within the budget is taken")
	check_eq(NetMovementRules.reach(from, from + Vector2(30, 40), 5.0), from + Vector2(3, 4), "A longer one is cut along its direction")
	check_eq(NetMovementRules.reach(from, from + Vector2(30, 40), -2.0), from, "An empty budget moves nothing")

	# An honest walk: 120 px/s, 20 reports a second, delivered in bunches (3 at once after a 150 ms gap, and one
	# 400 ms stall), is followed within a few pixels and caught up.
	var server := Vector2.ZERO
	var budget := NetMovementRules.MAX_BUDGET
	var worst := 0.0
	var client := Vector2.ZERO
	var last_at := 0.0
	for index in 400:
		client += Vector2(NetMovementRules.MAX_SPEED / 20.0, 0)
		var sent_at := index / 20.0
		var arrive_at := sent_at
		if index % 3 != 2:
			arrive_at = (index + (2 - index % 3)) / 20.0  # held back until the third of the bunch
		if index >= 200 and index < 208:
			arrive_at = 207 / 20.0  # a 400 ms stall
		budget = NetMovementRules.refill(budget, maxf(arrive_at - last_at, 0.0))
		last_at = maxf(arrive_at, last_at)
		var accepted := NetMovementRules.reach(server, client, budget)
		budget -= server.distance_to(accepted)
		server = accepted
		worst = maxf(worst, server.distance_to(client))
	check(worst <= 20.0, "An honest walk with bunched reports is never more than 20 px behind (%.1f px)" % worst)
	check(server.distance_to(client) < 0.01, "and is caught up at the end")

	# The PoC of the audit: 1 200 reports in 0.24 s, each 2 px further.
	server = Vector2.ZERO
	budget = NetMovementRules.MAX_BUDGET
	for index in 1200:
		budget = NetMovementRules.refill(budget, 0.24 / 1200.0)
		var accepted := NetMovementRules.reach(server, Vector2(2.0 * (index + 1), 0), budget)
		budget -= server.distance_to(accepted)
		server = accepted
	check(server.x <= NetMovementRules.MAX_BUDGET + 0.24 * walk + 0.01,
			"1 200 reports in 0.24 s move a player no further than walking does (%.1f px, was 2 300)" % server.x)


func _test_place() -> void:
	var anchors := PackedVector2Array([Vector2(0, 0), Vector2(1000, 0)])
	check_eq(NetMovementRules.place(Vector2(30, 40), anchors, 100.0), Vector2(30, 40), "A first position near an anchor is taken")
	check_eq(NetMovementRules.place(Vector2(1030, 40), anchors, 100.0), Vector2(1030, 40), "near any of them")
	check(NetMovementRules.place(Vector2(300, 400), anchors, 100.0).is_equal_approx(Vector2(60, 80)), "A far one is moved that close to the nearest")
	check_eq(NetMovementRules.place(Vector2(300, 400), PackedVector2Array(), 100.0), Vector2(300, 400), "No anchors: as it is")
	var arrivals := shared.arrivals_of(LEVEL_C1)
	check(arrivals.has(shared.entry(LEVEL_C1)) and arrivals.has(Vector2(1598, 300)), "A level's arrivals hold its entry and its stairs")


## Every spawn a door, stair or lift of a shared level puts a player on is one of its arrivals (and nothing else is).
func _test_arrivals_match_spawns() -> void:
	for level_id: StringName in shared.bounds:
		var definition: LevelDefinition = load("res://data/levels/%s.tres" % level_id)
		var root := definition.scene.instantiate()
		var facade := root.get_node("LevelFacade") as LevelFacade
		var spawns := PackedVector2Array()
		for marker: Node in facade.spawns.get_children():
			spawns.append(_in_root(root, marker as Node2D))
		root.free()
		var listed: PackedVector2Array = shared.arrivals.get(level_id, PackedVector2Array())
		var missing := Array(spawns).filter(func(point: Vector2) -> bool: return not listed.has(point))
		check(missing.is_empty() and listed.size() == spawns.size(), "%s: arrivals are its spawns (missing %s)" % [level_id, missing])


func _in_root(root: Node, node: Node2D) -> Vector2:
	var xf := Transform2D.IDENTITY
	var walker: Node = node
	while walker != root:
		xf = (walker as Node2D).transform * xf
		walker = walker.get_parent()
	return xf.origin


func _test_note_timing() -> void:
	var batch := PackedInt32Array([-1500, 60, 0, 61, 2500, 62, 2501, 63, 90000, 64])
	check_eq(Array(PianoScoreGame.notes_on_time(batch, 0)), [-1500, 60, 0, 61, 2500, 62],
			"Just opened: notes up to the whole second and NOTE_LEAD_MS ahead are kept")
	check_eq(PianoScoreGame.notes_on_time(batch, 89).size(), 10, "90 s on: all of them")
	check_eq(PianoScoreGame.notes_on_time(batch, 87).size(), 8, "the last one not before 87.5 s")
	check(PianoScoreGame.notes_on_time(PackedInt32Array([1, 60, 2]), 10).size() == 2, "An odd last number is no note")
	# Honest timing: the song clock starts at the lead-in (below 0) right after the round opens, so a note played at
	# song time t arrives when the round has been open at least t ms; a late round opening (up to 1.5 s) still passes.
	var chart := PianoChart.load_song(SONG)
	var kept := 0
	for note: Vector3i in chart.notes(&"hard"):
		var opened_late_ms := 1400
		kept += PianoScoreGame.notes_on_time(PackedInt32Array([note.x, note.z]), floori(maxf(note.x - opened_late_ms, 0) / 1000.0)).size() / 2
	check_eq(kept, chart.note_count(&"hard"), "Every note of a play is kept, even with the round's opening 1.4 s late")


func _test_npc_winner() -> void:
	var basketball := NpcMatchScoreGame.basketball()
	var football := NpcMatchScoreGame.football()
	check(basketball.is_possible(_match(21, 15, 0), "normal"), "A basketball win by the side ahead fits")
	check(not basketball.is_possible(_match(0, 21, 0), "normal"), "The PoC: [0, 21] with the player's side as winner is refused")
	check(not basketball.is_possible(_match(21, 15, 1), "normal"), "and so is the side behind")
	check(not basketball.is_possible(_match(21, 15, -1), "normal"), "and no winner with a lead")
	check(football.is_possible(_match(2, 2, -1, "easy"), "easy"), "A football draw has no winner")
	check(not football.is_possible(_match(2, 2, 0, "easy"), "easy"), "and a winner of a draw is refused")
	check(football.is_possible(_match(1, 3, 1, "easy"), "easy"), "A football loss fits")
	check_eq(NpcMatchScoreGame.winner_of([3, 1]), 0, "winner_of: the higher side")
	check_eq(NpcMatchScoreGame.winner_of([1, 3]), 1, "either one")
	check_eq(NpcMatchScoreGame.winner_of([4, 4]), -1, "-1 on a tie")
	var pool := PoolScoreGame.new()
	check(pool.is_possible(_match(2, 7, 0), "normal"), "Pool: the side behind wins when the other fouled on the 8")
	check(not pool.is_possible(_match(2, 2, -1), "normal"), "but a pool game has a winner")
	var badminton := BadmintonScoreGame.new()
	check(badminton.is_possible(_match(11, 5, 0), "normal") and not badminton.is_possible(_match(5, 11, 0), "normal"),
			"Badminton keeps its own check, which agrees")
	var pingpong := PingpongScoreGame.new()
	check(pingpong.is_possible(_match(11, 5, 0), "normal") and not pingpong.is_possible(_match(5, 11, 0), "normal"),
			"and so does table tennis")


func _match(mine: int, theirs: int, winner: int, difficulty: String = "normal") -> Dictionary:
	return {"score": [mine, theirs], "my_team": 0, "winner": winner, "difficulty": difficulty}


func _test_stat_keys() -> void:
	for key: String in ["shots", "best_run", "on_target", "x", "a".repeat(NpcMatchScoreGame.STAT_KEY_LENGTH)]:
		check(NpcMatchScoreGame.is_stat_key(key), "%s is a statistic's name" % key)
	for key: String in ["", "a".repeat(NpcMatchScoreGame.STAT_KEY_LENGTH + 1), "Shots", "shots!", "cú sút", "a b", "a-b"]:
		check(not NpcMatchScoreGame.is_stat_key(key), "'%s' is not" % key)
	var stats := {"shots": 12, "makes": 7.0, "a".repeat(4000): 1, "Name": 3, "dunks": "many"}
	var detail := NpcMatchScoreGame.basketball().detail(_match(21, 15, 0).merged({"stats": stats}))
	check_eq(detail.stats, {"shots": 12, "makes": 7}, "detail keeps only the whole-number statistics with such names (the PoC's 4 000-character key is gone)")
	var many := {}
	for index in 40:
		many["s%d" % index] = index
	check_eq((NpcMatchScoreGame.basketball().detail(_match(21, 15, 0).merged({"stats": many})).stats as Dictionary).size(),
			NpcMatchScoreGame.MAX_STATS, "and at most MAX_STATS of them")


## A connected, logged-in client in the shared room, its player standing at `at`; [client, peer id, server node].
func _join(server: NetServer, branch: String, display_name: String, at: Vector2, level: StringName = &"") -> Array:
	var client: Dictionary = NetTestSupport.make_client(self, branch)
	var net := client.net as NetClient
	(client.player as Node2D).position = at
	if level != &"":
		net.set_level(level)  # not connected yet: sent once the room is joined (a session picked up inside a level)
	net.connect_to(NetTestSupport.url(server))
	check(await NetTestSupport.wait_until(self, func() -> bool: return net.is_online()), "%s connects" % display_name)
	check(await NetTestSupport.login(self, client, display_name), "and logs in")
	net.join(display_name, RoomRules.PUBLIC_CODE)
	var peer_id := net.api.get_unique_id()
	var room := server.lobby.room(RoomRules.PUBLIC_CODE)
	check(await NetTestSupport.wait_until(self, func() -> bool: return net.room != null and room.player_node(peer_id) != null), "and joins")
	return [client, peer_id, room.player_node(peer_id)]


## Waits until the server took the member's first position where its node is (a shared level or the campus).
func _placed(server: NetServer, peer_id: int) -> bool:
	var room := server.lobby.room(RoomRules.PUBLIC_CODE)
	return await NetTestSupport.wait_until(self, func() -> bool:
		var node := room.player_node(peer_id)
		return node != null and not (server._arriving if node.away else server._unplaced).has(peer_id))


func _test_fake_times(server: NetServer, net: NetClient, node: RemotePlayer) -> void:
	net.set_process(false)  # only the positions below
	await ticks(20)
	var peer_id := node.peer_id
	var began := RemotePlayer.now()
	var start := node.net_position
	var stamp := node.net_stamp
	var ordered := true
	var near := true
	var sent := 0
	for fake: float in [NAN, INF, -INF, 1e300, -1e300, began + 3600.0, began - 3600.0, 0.0, began + 7200.0, began]:
		sent += 1
		net.room.send_position(start + Vector2(0, 400.0 * sent), fake)
		var before := node.net_position
		check(await NetTestSupport.wait_until(self, func() -> bool: return node.net_position != before), "The position sent with time %s is taken" % fake)
		ordered = ordered and node.net_stamp > stamp and is_finite(node.net_stamp)
		stamp = node.net_stamp
		near = near and absf(stamp - RemotePlayer.now()) <= PositionStamp.MAX_SKEW + 0.1
	check(ordered, "Every stamp is a number later than the last one")
	check(near, "and near the server's clock")
	var spent := RemotePlayer.now() - began
	check(node.net_position.distance_to(start) <= NetMovementRules.MAX_BUDGET + spent * NetMovementRules.MAX_SPEED * NetMovementRules.TOLERANCE + 1.0,
			"Made-up times move A %.0f px in %.2f s: the server's clock limits the speed" % [node.net_position.distance_to(start), spent])
	check(server._stamps.has(peer_id), "The member's stamps are kept while it is here")
	(net.player as Node2D).position = node.net_position
	net.set_process(true)


func _test_movement_online() -> void:
	var server := NetTestSupport.start_server(self)
	var clients: Array = []
	var spawn := NetServer.SPAWN

	# A fresh join that reports a spot 2 676 px away (the audit's free teleport) is placed FIRST_REACH from the spawn.
	var far := spawn + Vector2(-1600, -2145)
	var joined := await _join(server, "A", "Minh Khoa", far)
	clients.append(joined[0])
	var node_a: RemotePlayer = joined[2]
	check(await _placed(server, joined[1]), "A's first report is taken")
	check(node_a.net_position.distance_to(spawn) <= NetMovementRules.FIRST_REACH + 0.5,
			"A first report %d px from the spawn point puts A at most FIRST_REACH from it (%.0f px)" % [far.distance_to(spawn), node_a.net_position.distance_to(spawn)])

	# A flood: 1 200 reports in one frame, each 2 px further, move A no further than walking.
	var net_a := (joined[0] as Dictionary).net as NetClient
	var start := node_a.net_position
	(joined[0].player as Node2D).position = start
	var began := RemotePlayer.now()
	for index in 1200:
		net_a.room.send_position(start + Vector2(2.0 * (index + 1), 0), RemotePlayer.now())
	await NetTestSupport.wait_until(self, func() -> bool: return node_a.net_position.x > start.x)
	await ticks(10)
	var spent := RemotePlayer.now() - began
	var moved := node_a.net_position.distance_to(start)
	check(moved <= NetMovementRules.MAX_BUDGET + spent * NetMovementRules.MAX_SPEED * NetMovementRules.TOLERANCE + 1.0,
			"1 200 reports at once move A %.0f px in %.2f s: walking speed, not 2 400 px" % [moved, spent])

	# The time sent with a position is a hint for drawing: a made-up one buys no distance and never reaches the others.
	await _test_fake_times(server, net_a, node_a)

	# A session picked up again (NET-08) starts where its player stood, and its first report there is taken.
	var spot := spawn + Vector2(600, -900)  # inside the campus frame (x up to 848)
	joined = await _join(server, "B", "Bao Ngoc", spawn)
	var node_b: RemotePlayer = joined[2]
	check(await _placed(server, joined[1]), "B is placed at the gate")
	node_b.net_position = spot  # as if B had walked there
	(joined[0].player as Node2D).position = spot
	clients.append(joined[0])
	var net_b := (joined[0] as Dictionary).net as NetClient
	net_b.disconnect_from_server()
	var room := server.lobby.room(RoomRules.PUBLIC_CODE)
	check(await NetTestSupport.wait_until(self, func() -> bool: return room.player_node(joined[1]) == null), "B's connection ends")
	joined = await _join(server, "B2", "Bao Ngoc", spot)
	clients.append(joined[0])
	node_b = joined[2]
	check_eq(node_b.net_position, spot, "B comes back where it stood, not at the gate")
	check(await _placed(server, joined[1]) and node_b.net_position.is_equal_approx(spot), "and its first report there is taken (%s, %s)" % [node_b.net_position, server._unplaced.has(joined[1])])
	check(not server._position_holds.has(server.login.account_of(joined[1])), "The held position is used once")
	# Minutes later (a tab left hidden, a phone locked) the page still has its player there, and so does the server.
	var late_id: int = joined[1]
	((joined[0] as Dictionary).net as NetClient).disconnect_from_server()
	check(await NetTestSupport.wait_until(self, func() -> bool: return room.player_node(late_id) == null), "B's connection ends once more")
	server.uptime = func() -> float: return RemotePlayer.now() + 3600.0
	joined = await _join(server, "B4", "Bao Ngoc", spot)
	clients.append(joined[0])
	check(await _placed(server, joined[1]) and (joined[2] as RemotePlayer).net_position.is_equal_approx(spot), "An hour later B still comes back where it stood")

	# The same account on another device (NET-07) starts at the gate: its first report there is taken too.
	var gone_id: int = joined[1]
	((joined[0] as Dictionary).net as NetClient).disconnect_from_server()
	check(await NetTestSupport.wait_until(self, func() -> bool: return room.player_node(gone_id) == null), "B's second connection ends")
	joined = await _join(server, "B3", "Bao Ngoc", spawn)
	clients.append(joined[0])
	check(await _placed(server, joined[1]) and (joined[2] as RemotePlayer).net_position.is_equal_approx(spawn),
			"B on another device, at the gate, is placed at the gate")

	# Inside a shared level: a first position at a stair is taken; one far from every door is moved near the nearest.
	joined = await _join(server, "C", "Gia Huy", spawn)
	clients.append(joined[0])
	var node_c: RemotePlayer = joined[2]
	var net_c := (joined[0] as Dictionary).net as NetClient
	check(await _placed(server, joined[1]), "C is placed on the campus")
	var stair_b := Vector2(1598, 300)
	(joined[0].player as Node2D).position = stair_b
	net_c.set_level(LEVEL_C1)
	check(await NetTestSupport.wait_until(self, func() -> bool: return node_c.level_id == LEVEL_C1), "C goes into Tòa C floor 1")
	check(await _placed(server, joined[1]) and node_c.net_position.is_equal_approx(stair_b), "C's first position, at the head of stair B, is taken")
	var middle := Vector2(1000, 160)
	(joined[0].player as Node2D).position = middle
	net_c.set_level(LEVEL_C2)
	check(await NetTestSupport.wait_until(self, func() -> bool: return node_c.level_id == LEVEL_C2), "C goes up to floor 2")
	check(await _placed(server, joined[1]), "and reports a spot far from every stair")
	var nearest := 1e9
	for arrival in shared.arrivals_of(LEVEL_C2):
		nearest = minf(nearest, arrival.distance_to(node_c.net_position))
	check(nearest <= NetMovementRules.ARRIVAL_REACH + 0.5 and not node_c.net_position.is_equal_approx(middle),
			"which puts C at most ARRIVAL_REACH from a stair (%.0f px), not where it said" % nearest)

	# A session picked up inside a level: its first position there is taken where it stood in that level.
	var inside := Vector2(1100, 200)
	node_c.net_position = inside  # as if C had walked there
	(joined[0].player as Node2D).position = inside
	var c_id: int = joined[1]
	net_c.disconnect_from_server()
	check(await NetTestSupport.wait_until(self, func() -> bool: return room.player_node(c_id) == null), "C's connection ends on floor 2")
	joined = await _join(server, "C2", "Gia Huy", inside, LEVEL_C2)
	clients.append(joined[0])
	node_c = joined[2]
	check(await NetTestSupport.wait_until(self, func() -> bool: return node_c.level_id == LEVEL_C2), "C comes back on floor 2")
	check(await _placed(server, joined[1]) and node_c.net_position.is_equal_approx(inside), "where it stood, not at a stair")

	# Out to the campus: the court of the play offer (PX-09) is taken, with the round of the game that starts there;
	# anywhere else is near where C stood on the campus.
	net_c = (joined[0] as Dictionary).net as NetClient
	var refused := record(net_c.round_result)
	(joined[0].player as Node2D).position = NetMovementRules.CAMPUS_ARRIVALS[&"shootout"]
	net_c.set_level(&"")
	net_c.open_round(ShootoutRules.GAME_ID, &"loc_basketball_court_1")
	check(await NetTestSupport.wait_until(self, func() -> bool: return node_c.level_id == &"" and not server._arriving.has(joined[1])), "C comes out at basketball court 1")
	check(node_c.net_position.is_equal_approx(NetMovementRules.CAMPUS_ARRIVALS[&"shootout"]), "which is taken as it is (%s)" % node_c.net_position)
	check(await NetTestSupport.wait_until(self, func() -> bool: return server.scores._rounds.has(server.login.account_of(joined[1]))) and refused.is_empty(),
			"and the round opened on arrival waits for that position")
	node_c.net_position = spawn
	net_c.set_level(LEVEL_C2)
	check(await NetTestSupport.wait_until(self, func() -> bool: return node_c.level_id == LEVEL_C2), "C goes inside again")
	(joined[0].player as Node2D).position = far
	net_c.set_level(&"")
	check(await NetTestSupport.wait_until(self, func() -> bool: return node_c.level_id == &"" and not server._arriving.has(joined[1])), "and out, saying it is far away")
	nearest = node_c.net_position.distance_to(spawn)
	for arrival: Vector2 in NetMovementRules.CAMPUS_ARRIVALS.values():
		nearest = minf(nearest, node_c.net_position.distance_to(arrival))
	check(nearest <= NetMovementRules.ARRIVAL_REACH + NetMovementRules.MAX_BUDGET and node_c.net_position.distance_to(far) > 200.0,
			"which puts C near where it stood or one of the courts, not there (%s)" % node_c.net_position)

	# Đi nhanh from the campus to a court on it (PX-17): the server moves C there itself, but only once Đi nhanh is open.
	var pitch := NetMovementRules.CAMPUS_ARRIVALS[&"football"]
	var state_c := server.progress.state_of(joined[1])
	node_c.net_position = spawn
	(joined[0].player as Node2D).position = pitch
	net_c.travel(&"football")
	await ticks(20)
	check(node_c.net_position.distance_to(pitch) > 1000.0, "Before the first quest's polo C cannot jump (%s)" % node_c.net_position)
	state_c.quest_status[ServerProgress.FIRST_QUEST] = GameState.QuestStatus.COMPLETED
	net_c.travel(&"nowhere")
	await ticks(20)
	check(node_c.net_position.distance_to(pitch) > 1000.0, "nor to a place that is not in the list")
	net_c.travel(&"football")
	check(await NetTestSupport.wait_until(self, func() -> bool: return node_c.net_position.is_equal_approx(pitch)), "after it C stands at the pitch")
	node_c.level_id = LEVEL_C2
	server._on_travel_reported(joined[1], NetLobby.TRAVEL, "badminton")
	check(node_c.net_position.is_equal_approx(pitch), "From inside a building it goes through the door instead")
	node_c.level_id = &""
	NetTestSupport.cleanup(server, clients)
	await ticks(2)


func _test_piano_online() -> void:
	var server := NetTestSupport.start_server(self)
	var now := [1_800_000_000]
	server.scores.clock = func() -> int: return now[0]
	var relay_now := [1000.0]
	server.piano.clock = func() -> float: return relay_now[0]
	var joined := await _join(server, "P", "Minh Khoa", shared.entry(LEVEL_A), LEVEL_A)
	var client: Dictionary = joined[0]
	var net := client.net as NetClient
	var a_id: int = joined[1]
	var node: RemotePlayer = joined[2]
	check(await NetTestSupport.wait_until(self, func() -> bool: return node.level_id == LEVEL_A) and await _placed(server, a_id), "A is in Tòa A")
	(client.player as Node2D).position = AT_PIANO
	node.net_position = AT_PIANO  # as if A had walked to the piano
	var answers := record(net.round_result)
	var chart := PianoChart.load_song(SONG)
	var notes := chart.notes(&"hard")
	var total := chart.note_count(&"hard")
	var seconds := int(server.scores.games[PianoRules.GAME_ID].min_seconds(KEY))
	var perfect := {"total": total, "perfect": total, "good": 0, "miss": 0, "stray": 0, "max_combo": total,
			"score": PianoRules.best_score(total, 0, PARAMS), "accuracy": PianoRules.accuracy(total, 0, total, 0, PARAMS),
			"song": String(SONG), "difficulty": "hard"}
	var heard := func() -> int: return (server.scores._round_of(a_id).get("notes", PackedInt32Array()) as PackedInt32Array).size() / 2

	# The PoC: the whole chart in one batch, then a perfect summary after the song's length.
	var whole := PackedInt32Array()
	for note: Vector3i in notes:
		whole.append(note.x)
		whole.append(note.z)
	net.open_round(PianoRules.GAME_ID, PIANO_PLACE, KEY)
	await ticks(10)
	net.room.send_piano_notes(whole)
	await ticks(10)
	check_eq(heard.call(), 0, "The whole %d-note chart in one batch never reaches the round (ServerPiano's batch limit)" % total)
	# In allowed batches, but all at once: only the notes of the first seconds can have been played yet.
	for first in range(0, whole.size(), NetRoom.PIANO_BATCH_NOTES * 2):
		relay_now[0] += 1.0
		net.room.send_piano_notes(whole.slice(first, first + NetRoom.PIANO_BATCH_NOTES * 2))
		await ticks(2)
	await ticks(10)
	var early := Array(notes).filter(func(note: Vector3i) -> bool: return note.x <= 1000 + PianoScoreGame.NOTE_LEAD_MS).size()
	check_eq(heard.call(), early, "Sent in small batches at once, only the notes of the first 2.5 s are kept")
	now[0] += seconds
	net.finish_round(PianoRules.GAME_ID, perfect)
	check(await NetTestSupport.wait_until(self, func() -> bool: return answers.size() == 1), "The perfect summary is answered")
	check(not answers.back()[0].saved and int(answers.back()[0].reason) == ServerScores.Refusal.IMPOSSIBLE, "and refused")
	check_eq(server.accounts.best_score(server.login.account_of(a_id), PianoRules.GAME_ID, 0, KEY), -1, "Nothing is saved")

	# An honest play: each batch when its notes are played, the session ended before the last one (PianoScreen._finish,
	# then NetClient.finish_round sends what is left). It counts and is saved.
	net.open_round(PianoRules.GAME_ID, PIANO_PLACE, KEY)
	var opened: int = now[0]
	net.send_piano_session(true, -chart.lead_in_ms, KEY)
	await ticks(10)
	var last := whole.size() - 2
	for first in range(0, whole.size(), 2 * 4):
		var chunk := whole.slice(first, mini(first + 2 * 4, last))
		if chunk.is_empty():
			continue
		now[0] = opened + maxi(floori((chunk[chunk.size() - 2] + chart.lead_in_ms) / 1000.0), now[0] - opened)
		relay_now[0] += 0.5
		net.room.send_piano_notes(chunk)
		await ticks(1)
	now[0] = opened + maxi(seconds, chart.duration_ms / 1000 + 1)
	net.send_piano_session(false, chart.duration_ms, KEY)
	relay_now[0] += 0.5
	net.room.send_piano_notes(whole.slice(last))
	await ticks(10)
	check_eq(heard.call(), total, "Every note of an honest play is kept, the last batch after its session ended too")
	net.finish_round(PianoRules.GAME_ID, perfect)
	check(await NetTestSupport.wait_until(self, func() -> bool: return answers.size() == 2), "Its summary is answered")
	check(bool(answers.back()[0].saved), "and saved (%s)" % answers.back()[0])

	# The same play over a link that stalls once in the middle: what it held back arrives together.
	for stall: int in [3, 15]:
		now[0] += 100
		relay_now[0] += 100.0
		net.open_round(PianoRules.GAME_ID, PIANO_PLACE, KEY)
		await ticks(10)
		opened = now[0]
		var relay_opened: float = relay_now[0]
		for first in range(0, whole.size(), 2):  # a batch for every note: as many as the client can send
			var at := (whole[first] + chart.lead_in_ms) / 1000.0
			at = 25.0 if at > 25.0 - stall and at < 25.0 else at
			now[0] = opened + floori(at)
			relay_now[0] = relay_opened + at
			server.piano.notes(a_id, whole.slice(first, first + 2), RoomRules.PUBLIC_CODE)
		check_eq(heard.call(), total, "A link that stalls for %d s loses no note of the play" % stall)
		now[0] = opened + chart.duration_ms / 1000 + 3
		var count := answers.size()
		net.finish_round(PianoRules.GAME_ID, perfect)
		check(await NetTestSupport.wait_until(self, func() -> bool: return answers.size() > count) and bool(answers.back()[0].saved),
				"and it is saved (%s)" % answers.back()[0])
	NetTestSupport.cleanup(server, [client])
	await ticks(2)


## A connection lost during a song: the notes that went into the dead link and those played before the client was back are
## sent once it is in the room again, in batches the server takes, and the play is saved.
func _test_piano_reconnect() -> void:
	var server := NetTestSupport.start_server(self)
	var now := [1_800_000_000]
	server.scores.clock = func() -> int: return now[0]
	var joined := await _join(server, "R", "Minh Khoa", shared.entry(LEVEL_A), LEVEL_A)
	var client: Dictionary = joined[0]
	var net := client.net as NetClient
	var node: RemotePlayer = joined[2]
	check(await NetTestSupport.wait_until(self, func() -> bool: return node.level_id == LEVEL_A) and await _placed(server, joined[1]), "The pianist is in Tòa A")
	(client.player as Node2D).position = AT_PIANO
	node.net_position = AT_PIANO
	var answers := record(net.round_result)
	var chart := PianoChart.load_song(SONG)
	var notes := chart.notes(&"hard")
	var total := notes.size()
	var submitted := record(server.lobby.room(RoomRules.PUBLIC_CODE).piano_notes_submitted)
	net.open_round(PianoRules.GAME_ID, PIANO_PLACE, KEY)
	await ticks(10)
	now[0] += chart.duration_ms / 1000 + 3
	for index in 40:
		net.send_piano_note(notes[index].x, notes[index].z)
		await ticks(1)
	await ticks(20)
	# The link died twenty notes ago; the client only hears of it now, and plays on.
	var entry: Dictionary = server.scores._rounds.values()[0]
	entry.notes = (entry.notes as PackedInt32Array).slice(0, 40)
	net.disconnect_from_server()
	check(await NetTestSupport.wait_until(self, func() -> bool: return int(entry.peer) == 0), "The server hears that the pianist's connection ended")
	for index in range(40, total - 1):
		net.send_piano_note(notes[index].x, notes[index].z)
	net.connect_to(NetTestSupport.url(server))
	check(await NetTestSupport.wait_until(self, func() -> bool: return net.is_online()) and await NetTestSupport.login(self, client, "Minh Khoa"), "The same account is back")
	net.join("Minh Khoa", RoomRules.PUBLIC_CODE)
	check(await NetTestSupport.wait_until(self, func() -> bool: return net.room != null), "and in the room")
	await ticks(5)
	net.send_piano_note(notes[total - 1].x, notes[total - 1].z)
	net.finish_round(PianoRules.GAME_ID, {"total": total, "perfect": total, "good": 0, "miss": 0, "stray": 0, "max_combo": total,
			"score": PianoRules.best_score(total, 0, PARAMS), "accuracy": 1.0, "song": String(SONG), "difficulty": "hard"})
	check(await NetTestSupport.wait_until(self, func() -> bool: return answers.size() == 1) and bool(answers.back()[0].saved),
			"The play is saved with every note (%s)" % [answers])
	check(submitted.all(func(call: Array) -> bool: return (call[1] as PackedInt32Array).size() <= NetRoom.PIANO_BATCH_NOTES * 2),
			"None of the batches was larger than the server takes")
	NetTestSupport.cleanup(server, [client])
	await ticks(2)
