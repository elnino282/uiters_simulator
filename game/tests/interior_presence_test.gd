extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/interior_presence_test.gd
## PD-050 (G7): shared interiors. SharedLevels data; a member who goes into Tòa A is hidden on the campus, starts at
## the level's entry on the server (never where the client says), and keeps moving there inside the level's box;
## another member's LevelPresence draws it as a proxy with its name, look, movement and chat bubbles; coming out puts
## it back where it left the campus; a level that is not listed stays private (no positions accepted); and the Tòa A
## interior scene carries a LevelPresence the shell binds.

const LEVEL := &"level_toa_a"
const INTERIOR := "res://scenes/levels/toa_a/toa_a_f1.tscn"
const WALK := Rect2(16, 64, 1568, 640)  # the walkable box between the walls of toa_a_f1.tscn
const GAME_SCENE := "res://scenes/main/game.tscn"


func run_tests() -> void:
	_test_data()
	await _test_room()
	await _test_shell()


func _test_data() -> void:
	var shared: SharedLevels = load("res://data/net/shared_levels.tres")
	check(shared.is_shared(LEVEL) and not shared.is_shared(&"") and not shared.is_shared(NetClient.PRIVATE_LEVEL), "Only Tòa A is shared")
	var interior := (load(INTERIOR) as PackedScene).instantiate()
	check_eq(shared.bounds[LEVEL], WALK, "Its box is the walkable floor")
	var ground := interior.get_node("Ground") as Sprite2D
	check(ground.get_rect().encloses(WALK), "inside the drawn floor")
	check_eq(shared.entry(LEVEL), (interior.get_node("Spawns/entrance") as Marker2D).position, "Its entry is the entrance spawn")
	check_eq(shared.clamp_to(LEVEL, Vector2(2000, -900)), Vector2(1584, 64), "Positions are kept inside the box")
	var facade := interior.get_node("LevelFacade") as LevelFacade
	check(facade.presence != null and facade.presence.get_parent() == interior.get_node("World"), "The interior draws members in its Y-sorted World")
	interior.free()


func _near(a: Vector2, b: Vector2, slack: float = 2.0) -> bool:
	return a.distance_to(b) <= slack


func _test_room() -> void:
	var server := NetTestSupport.start_server(self)
	var a: Dictionary = NetTestSupport.make_client(self, "A")
	var b: Dictionary = NetTestSupport.make_client(self, "B")
	var net_a := a.net as NetClient
	var net_b := b.net as NetClient
	for net: NetClient in [net_a, net_b]:
		net.connect_to(NetTestSupport.url(server))
	check(await NetTestSupport.wait_until(self, func() -> bool: return net_a.is_online() and net_b.is_online()), "Two clients connect")
	check(await NetTestSupport.login(self, a, "Minh Khoa") and await NetTestSupport.login(self, b, "Bao Ngoc"), "and log in")
	net_a.join("Minh Khoa", RoomRules.PUBLIC_CODE)
	net_b.join("Bao Ngoc", RoomRules.PUBLIC_CODE)
	var a_id := net_a.api.get_unique_id()
	var seen_by_b := func() -> RemotePlayer:
		return net_b.room.player_node(a_id) if net_b.room != null else null
	check(await NetTestSupport.wait_until(self, func() -> bool: return seen_by_b.call() != null and net_a.room != null), "B sees A in the room")
	var on_server := server.lobby.room(RoomRules.PUBLIC_CODE).player_node(a_id)

	# A walks a little on the campus, then goes into Tòa A.
	var campus_spot := NetServer.SPAWN + Vector2(12, 0)
	(a.player as Node2D).position = campus_spot
	check(await NetTestSupport.wait_until(self, func() -> bool: return _near(on_server.net_position, campus_spot)), "The server follows A on the campus")
	var presence := LevelPresence.new()
	root.add_child(presence)
	presence.bind(net_b, LEVEL)
	await ticks(2)
	check(presence.proxy_of(a_id) == null, "Nobody is inside yet")

	var entry: Vector2 = (load("res://data/net/shared_levels.tres") as SharedLevels).entry(LEVEL)
	(a.player as Node2D).position = entry  # where the interior's entrance spawn puts the local player
	net_a.set_level(LEVEL)
	check(await NetTestSupport.wait_until(self, func() -> bool: return on_server.level_id == LEVEL), "The server knows A is in Tòa A")
	check(on_server.away, "which still counts as away from the campus")
	check(_near(on_server.net_position, entry), "A starts at the level's entry on the server")
	var target := entry + Vector2(40, -40)
	(a.player as Node2D).position = target
	check(await NetTestSupport.wait_until(self, func() -> bool: return _near(on_server.net_position, target)), "and walks inside the level")
	check(await NetTestSupport.wait_until(self, func() -> bool:
		var node: RemotePlayer = seen_by_b.call()
		return node.level_id == LEVEL and not node.visible), "B no longer draws A on the campus")
	check(await NetTestSupport.wait_until(self, func() -> bool: return presence.proxy_of(a_id) != null), "B's interior draws a proxy of A")
	var proxy := presence.proxy_of(a_id)
	check_eq(proxy.overhead().display_name(), "Minh Khoa", "with A's name")
	check(await NetTestSupport.wait_until(self, func() -> bool: return _near(proxy.position, target)), "at A's place inside")
	(seen_by_b.call() as RemotePlayer).say("xin chào")
	check_eq(proxy.overhead().bubble_text(), "xin chào", "A's chat bubble shows on the proxy")

	(a.player as Node2D).position = Vector2(target.x, WALK.end.y + 120)
	check(await NetTestSupport.wait_until(self, func() -> bool: return _near(on_server.net_position, Vector2(target.x, WALK.end.y))), "The server keeps A inside the level's box")

	var seat := "level_toa_a/LongTableSet1.0"
	var point := NetServer.BENCHES.position_of(LEVEL, seat)
	(a.player as Node2D).position = point
	check(await NetTestSupport.walk_on_server(self, server, a_id, point, LEVEL), "A walks to a table")
	net_a.request_seat(seat)
	check(await NetTestSupport.wait_until(self, func() -> bool: return proxy.paperdoll().sitting and _near(proxy.position, point)), "B sees A sit at the table")
	check_eq(proxy.paperdoll().facing_vector(), Vector2.UP, "The proxy faces the table")
	check_eq(proxy.paperdoll().position.y, -BenchSeats.RAISE, "The proxy sits at the same height")
	net_a.set_level(&"")
	(a.player as Node2D).position = campus_spot
	check(await NetTestSupport.wait_until(self, func() -> bool: return on_server.level_id == &""), "A comes out")
	check(_near(on_server.net_position, campus_spot, 40.0), "back where it left the campus")
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return (seen_by_b.call() as RemotePlayer).visible and presence.proxy_of(a_id) == null), "B draws A on the campus again, and the proxy is gone")
	check(await NetTestSupport.wait_until(self, func() -> bool: return _near(on_server.net_position, campus_spot)), "and A's campus position is followed again")

	# A level that is not shared: hidden, and positions are ignored.
	net_a.set_away(true)
	check(await NetTestSupport.wait_until(self, func() -> bool: return on_server.level_id == NetClient.PRIVATE_LEVEL), "A private interior is still away")
	var kept := on_server.net_position
	(a.player as Node2D).position = campus_spot + Vector2(30, 0)
	on_server.get_parent().get_parent().position_submitted.emit(a_id, campus_spot + Vector2(30, 0), RemotePlayer.now())
	await ticks(10)
	check_eq(on_server.net_position, kept, "and the server takes no position from it")
	check(presence.proxy_of(a_id) == null, "nor is it drawn in Tòa A")
	presence.free()
	NetTestSupport.cleanup(server, [a, b])
	await ticks(2)


## The shell tells the room which level the player is in.
func _test_shell() -> void:
	var game := (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	root.add_child(game)
	current_scene = game
	await ticks(3)
	check_eq(game.net.level_id, &"", "On the campus the level is empty")
	var facade := game.level_host.enter(LEVEL, &"entrance")
	await ticks(3)
	check(game.net.level_id == LEVEL and game.net.away, "Inside Tòa A the client reports that level")
	check(facade.presence != null and facade.presence.proxy_of(1) == null, "and the interior's presence is bound (offline: nobody)")
	var seat := facade.bench_seats.seats()[0]
	facade.player.global_position = seat.global_position + BenchPlaces.STAND_OFFSET
	await ticks(4)
	check(facade.detector.focus == seat, "At the desk, the action selects the correct place")
	await tap_action(&"interact")
	await ticks(3)
	check(facade.player.is_sitting() and facade.detector.focus == null, "E sits and hides the prompt")
	check(facade.place_player(&"entrance") and not facade.player.is_sitting(), "Same-level travel stands first")
	var released := record(facade.bench_seats.release_requested)
	facade.bench_seats.request_seat = func(_key: String) -> int: return 19
	facade.bench_seats.sit(seat)
	game.level_host.enter(&"level_campus", &"toa_a_door")
	check_eq(released, [[19]], "Leaving cancels an unanswered request")
	game.net.bench_answered.emit(19, "")
	check(not game.gameplay.player.is_sitting(), "Late receipt cannot move the new player")
	await ticks(3)
	check_eq(game.net.level_id, &"", "Back on the campus the level is empty again")
	game.queue_free()
	await ticks(1)
