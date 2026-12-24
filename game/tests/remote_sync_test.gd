extends SceneTreeTest
## How other players are drawn over the network since protocol 33: when each position was reached comes with it
## (PositionStamp), and RemotePlayer.Playout finds out how late to draw. The links are simulated with fixed seeds
## (WalkLinkRun); one part runs a real server and two clients.


func run_tests() -> void:
	_test_stamps()
	_test_clock_offset()
	_test_delay_limits()
	_test_slew()
	_test_unstamped()
	_test_place()
	_test_links()
	await _test_online()


## The server keeps the member's own spacing, and its own time where the member's cannot be used.
func _test_stamps() -> void:
	var stamps := PositionStamp.new()
	check(is_equal_approx(stamps.take(5000.0, 100.0), 100.0), "The first position is at the server's time")
	check(is_equal_approx(stamps.take(5000.05, 100.25), 100.05), "One 200 ms late keeps its own time")
	check(is_equal_approx(stamps.take(5000.10, 100.25), 100.10), "and so does the next one of the burst")
	var last := stamps.take(5000.10, 100.3)
	check(is_equal_approx(last, 100.3), "The same time again: the server's time")
	for bad: float in [NAN, INF, -INF, 0.0, 4999.0]:
		var next := stamps.take(bad, 100.4)
		check(is_finite(next) and next > last and next < 100.5, "%s is not used" % bad)
		last = next
	check(is_equal_approx(stamps.take(9000.0, 101.0), 101.0), "A clock far off is measured anew")
	check(is_equal_approx(stamps.take(9000.05, 101.06), 101.05), "and used from there")
	last = 0.0
	var ordered := true
	for i in 5000:
		var next := stamps.take(9001.0 + i * 0.0001, 102.0)
		ordered = ordered and next >= last
		last = next
	check(ordered, "Stamps never go back")
	check(last <= 102.0 + PositionStamp.MAX_SKEW, "A flood does not push them past MAX_SKEW ahead (%.2f)" % (last - 102.0))
	check(stamps.server_time(103.5) >= last, "The server's own moves are on the same clock")


## Whatever the clocks say, a snapshot is drawn the measured wait after the earliest arrival.
func _test_clock_offset() -> void:
	for apart: float in [-5000.0, 0.0, 86400.0]:
		var playout := RemotePlayer.Playout.new()
		for i in 60:
			playout.receive(10.0 + apart + i * 0.05 + 0.03, 10.0 + i * 0.05)
		var at := playout.render_time(13.0 + apart, 12.95)
		check(is_equal_approx(at, 13.0 - 0.03 - playout.delay), "Clocks %.0f s apart: drawn %.3f s behind" % [apart, 13.0 - at])


func _test_delay_limits() -> void:
	var steady := RemotePlayer.Playout.new()
	check(is_equal_approx(steady.delay, 0.15), "It starts at 150 ms")
	for i in 100:
		steady.receive(i * 0.05, i * 0.05)
	check(is_equal_approx(steady.delay, 0.075), "A link without jitter: 75 ms")
	var rough := RemotePlayer.Playout.new()
	for i in 100:
		rough.receive(i * 0.05 + (0.08 if i % 5 == 0 else 0.0), i * 0.05)
	check(absf(rough.delay - 0.13) < 0.001, "One in five 80 ms late: 130 ms (%.3f)" % rough.delay)
	for i in 100:
		rough.receive(5.0 + i * 0.05 + (0.6 if i % 4 == 0 else 0.0), 5.0 + i * 0.05)
	check(is_equal_approx(rough.delay, 0.25), "Never more than 250 ms")
	for i in 100:
		rough.receive(10.0 + i * 0.05, 10.0 + i * 0.05)
	check(is_equal_approx(rough.delay, 0.075), "Only the last hundred count")


## The drawn time never runs much faster or slower than real time, and grows its wait faster than it shrinks it.
func _test_slew() -> void:
	var playout := RemotePlayer.Playout.new()
	var arrived := 0
	var before := NAN
	var slowest := INF
	var fastest := -INF
	var grown := 0
	var shrunk := 0
	for frame in 3600:
		var now := frame / 60.0
		while arrived * 0.05 <= now:
			var rough := arrived > 400 and arrived < 600
			playout.receive(now + (0.2 if rough and arrived % 6 == 0 else 0.0), arrived * 0.05)
			arrived += 1
		var at := playout.render_time(now, now)
		if not is_nan(before) and frame > 120:
			var rate := (at - before) * 60.0
			slowest = minf(slowest, rate)
			fastest = maxf(fastest, rate)
			grown += int(rate < 0.99)
			shrunk += int(rate > 1.01)
		before = at
	check(slowest > 0.87 and fastest < 1.04, "Walking speed is kept within -12%% and +3%% (%.2f to %.2f)" % [slowest, fastest])
	check(grown > 0 and shrunk > grown * 2, "It waits longer quickly and shorter slowly (%d and %d frames)" % [grown, shrunk])
	playout.receive(70.0, 70.0 - 0.2)
	var standing := playout.render_time(75.0, 69.8)
	check(is_equal_approx(standing, 75.0 - playout._apart - playout.delay), "While the player stands the wait is right at once")


## The server set a position without a time (or an old one): it is drawn as of its arrival.
func _test_unstamped() -> void:
	var playout := RemotePlayer.Playout.new()
	check_eq(playout.receive(20.0, -INF), 20.0, "Without any stamp: the time it came")
	var last := playout.receive(21.0, 121.0)
	check_eq(last, 121.0, "With one: the stamp")
	check(is_equal_approx(playout.receive(22.0, 121.0), 122.0), "The same stamp again: the arrival, on the stamps' clock")
	check(playout.receive(20.0, 121.0) > 122.0, "never before the last one")


## A position that did not change sends nothing (NET-11); both values are replicated on change, the time first.
func _test_place() -> void:
	var node := (load("res://scenes/net/remote_player.tscn") as PackedScene).instantiate() as RemotePlayer
	node.place(Vector2(10, 0), 1.0)
	node.place(Vector2(10, 0), 2.0)
	check(node.net_stamp == 1.0 and node.net_position == Vector2(10, 0), "Standing still leaves the time as it was")
	var config := (node.get_node("Synchronizer") as MultiplayerSynchronizer).replication_config
	var paths := config.get_properties()
	check(paths.find(NodePath(".:net_stamp")) == paths.find(NodePath(".:net_position")) - 1, "The time is replicated just before the position")
	check_eq(config.property_get_replication_mode(NodePath(".:net_stamp")), SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE, "on change")
	check(RemotePlayer.STAND_SECONDS == 0.15 and RemotePlayer.RESTART_LEAD == 0.05 and RemotePlayer.JUMP_DISTANCE == 256.0, "Standing, starting and Đi nhanh are as before")
	node.free()


## A minute of walking over each link. Limits: a little above the measured share of uneven frames and visible delay.
## Before protocol 33 they were 9, 10, 10, 27 and 18 %, and 212, 272, 372, 268 and 283 ms.
func _test_links() -> void:
	var limits := [[0.02, 150.0], [0.01, 210.0], [0.01, 310.0], [0.05, 230.0], [0.14, 230.0]]
	for i in WalkLinkRun.LINKS.size():
		var link: Array = WalkLinkRun.LINKS[i]
		var run := WalkLinkRun.new(self, link)
		var share := float(run.uneven) / run.walking_frames
		check(run.walking_frames > 1500 and share <= limits[i][0], "%s: %.1f%% uneven frames (at most %.0f%%)" % [link[0], share * 100.0, limits[i][0] * 100.0])
		check(run.delay <= limits[i][1], "%s: drawn %.0f ms late (at most %.0f)" % [link[0], run.delay, limits[i][1]])


## Over a real server: the time and the position come in one message, and an interior's proxy draws the same moment.
func _test_online() -> void:
	var server := NetTestSupport.start_server(self)
	var clients: Array = []
	for who: String in ["An", "Binh"]:
		var client := NetTestSupport.make_client(self, who)
		var net := client.net as NetClient
		net.connect_to(NetTestSupport.url(server))
		if not await NetTestSupport.wait_until(self, net.is_online) or not await NetTestSupport.login(self, client, who):
			check(false, who + " logs in")
			return
		net.join(who, RoomRules.PUBLIC_CODE)
		check(await NetTestSupport.wait_until(self, func() -> bool: return net.room != null and net.room.player_node(net.api.get_unique_id()) != null), who + " joins")
		clients.append(client)
	var walker := clients[0].player as Node2D
	var id := (clients[0].net as NetClient).api.get_unique_id()
	var on_server := server.lobby.room(RoomRules.PUBLIC_CODE).player_node(id)
	var room_b := (clients[1].net as NetClient).room
	check(await NetTestSupport.wait_until(self, func() -> bool: return room_b.player_node(id) != null), "Binh sees An")
	var seen := room_b.player_node(id)
	var given: Dictionary = {}
	var began := RemotePlayer.now()
	while RemotePlayer.now() - began < 1.0:
		walker.position.x += 1.0
		given[on_server.net_stamp] = on_server.net_position
		await process_frame
	check(await NetTestSupport.wait_until(self, func() -> bool: return seen.net_position == on_server.net_position), "Binh has An's last position")
	given[on_server.net_stamp] = on_server.net_position
	var together := seen._snapshots.size() > 5
	for i in range(2, seen._snapshots.size()):
		var snapshot: Array = seen._snapshots[i]
		# After a slow frame push_snapshot puts the standing position back before the next one, with a time of its own.
		if snapshot[1] != seen._snapshots[i - 1][1]:
			together = together and given.get(snapshot[0]) == snapshot[1]
	check(together, "Each snapshot has the time and the position the server gave together (%d)" % seen._snapshots.size())
	var proxy := (load("res://scenes/net/player_proxy.tscn") as PackedScene).instantiate() as PlayerProxy
	proxy.follow(seen)
	root.add_child(proxy)
	var now := RemotePlayer.now()
	check_eq(seen.render_time(now), seen.render_time(now), "Asking twice in a frame changes nothing")
	proxy._process(1.0 / 60.0)
	seen._process(1.0 / 60.0)
	check(proxy.position.distance_to(seen.position) < 1.0, "The proxy draws the same moment as the player's node")
	proxy.free()
	NetTestSupport.cleanup(server, clients)
	await ticks(2)
