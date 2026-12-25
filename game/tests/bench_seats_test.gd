extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/bench_seats_test.gd
## Benches to sit on together (chat audit P2-3): BenchSeats makes two "Ngồi" seats per bench, sits the player facing
## the camera, refuses a seat someone holds, and a move key gets the player up in front of the bench; the campus has
## them on every bench; a member on a bench sits for the others (replicated) and gets up when it changes level; a
## bubble can last longer for people seated together.

const PLAYER := "res://scenes/player/player.tscn"
const BENCH := "res://scenes/campus/gate_demo/props/uit_bench.tscn"
const OVERHEAD := "res://scenes/ui/overhead_labels.tscn"
const CAMPUS := "res://scenes/main/main.tscn"


func run_tests() -> void:
	await _test_seats()
	await _test_campus()
	await _test_network()
	await _test_longer_bubble()


func _test_seats() -> void:
	var world := Node2D.new()
	root.add_child(world)
	var bench := (load(BENCH) as PackedScene).instantiate() as StaticBody2D
	bench.position = Vector2(100, 100)
	world.add_child(bench)
	var player := (load(PLAYER) as PackedScene).instantiate() as Player
	player.position = Vector2(100, 140)
	world.add_child(player)
	var seats := BenchSeats.new()
	seats.benches = [bench] as Array[Node2D]
	seats.player = player
	world.add_child(seats)
	await ticks(2)
	var made := seats.seats()
	check_eq(made.size(), 2, "A bench gets two seats")
	check(made.all(func(seat: Interactable) -> bool: return seat.prompt == BenchSeats.PROMPT and not seat.show_hint), "each an [E] Ngồi without a hint icon")
	var changes := record(seats.seated_changed)
	var refusals := record(seats.refused)
	var releases := record(seats.release_requested)
	seats.request_seat = func(_id: String) -> int: return 7
	check(seats.sit(made[0]) and not player.is_sitting(), "Wait for a receipt before sitting")
	seats.confirm(7, "Chỗ đã có người")
	check(not player.is_sitting() and refusals.size() == 1, "A refused claim leaves the player standing")
	player.position = Vector2(94, 111)
	seats.sit(made[0])
	seats.stand()
	seats.confirm(7, "")
	check(not seats.is_seated() and releases == [[7]], "Cancellation releases even a late grant")
	seats.request_seat = Callable()
	made[1].interact(player)
	check(player.is_sitting() and seats.is_seated() and player.global_position == made[1].global_position, "[E] on a free seat sits the player on it")
	# A physics tick can run before the deferred collision disable takes effect.
	player._physics_process(1.0 / 60.0)
	check_eq(player.global_position, made[1].global_position, "A seated player stays on the bench during that tick")
	check(player.paperdoll().position.y == -BenchSeats.RAISE, "raised onto the bench")
	check_eq(changes, [[true]], "and tells the room")
	check(not seats.sit(made[0]), "A seated player does not sit again")
	var before := player.global_position
	Input.action_press(&"move_down")
	await physics_frame
	await physics_frame
	Input.action_release(&"move_down")
	check(not player.is_sitting() and not seats.is_seated(), "A move key gets the player up")
	check(player.global_position.distance_to(before + BenchPlaces.STAND_OFFSET) < 4.0, "in front of the bench (%s)" % player.global_position)
	check_eq(changes.back(), [false], "and tells the room")
	world.free()


func _test_campus() -> void:
	var seen: Dictionary[String, bool] = {}
	for file in [CAMPUS, "res://scenes/levels/toa_a/toa_a_f1.tscn", "res://scenes/levels/toa_a/toa_a_f2.tscn",
			"res://scenes/levels/toa_b/toa_b_f1.tscn", "res://scenes/levels/toa_c/toa_c_f1.tscn",
			"res://scenes/levels/toa_c/toa_c_f2.tscn", "res://scenes/levels/toa_c/toa_c_f3.tscn"]:
		var scene := (load(file) as PackedScene).instantiate()
		root.add_child(scene)
		await ticks(3)
		var facade := scene.get_node("LevelFacade") as LevelFacade
		var seats := facade.bench_seats
		var level := &"" if file == CAMPUS else facade.level_id
		check_eq(seats.level, level, "Seat keys use the room's level")
		if file == CAMPUS:
			check_eq(seats.seats().size(), 66, "All 33 campus benches include two places")
		var body := facade.player.get_node("CollisionShape2D") as CollisionShape2D
		var query := PhysicsShapeQueryParameters2D.new()
		query.collision_mask = facade.player.collision_mask
		query.shape = body.shape
		var space := facade.player.get_world_2d().direct_space_state
		print(file, " seats: ", seats.seats().size())
		for seat in seats.seats():
			var id := seats.seat_id(seat)
			check(not seen.has(id), "Unique seat " + id)
			seen[id] = true
			check_eq(NetServer.BENCHES.position_of(level, id), seat.global_position, "Server and scene agree on " + id)
			var exit := seat.global_position + BenchPlaces.stand_offset(id)
			query.transform = Transform2D(0.0, exit + body.position)
			var hits := space.intersect_shape(query)
			check(hits.is_empty(), "%s exit %s blocked by %s" % [id, exit, hits.map(func(h: Dictionary) -> String: return str(h.collider.name))])
			facade.player.global_position = exit
			facade.player.face_toward(seat.global_position)
			await ticks(3)
			check(facade.detector.focus == seat, "Can focus " + id + " from the aisle")
		scene.free()
	for key in NetServer.BENCHES.anchors:
		for i in BenchPlaces.slots(key).size():
			check(seen.has("%s.%d" % [key, i]), "No phantom server seats at " + key)


func _test_network() -> void:
	var server := NetTestSupport.start_server(self)
	var clients: Array = []
	for branch in ["A", "B"]:
		var client: Dictionary = NetTestSupport.make_client(self, "Client" + branch)
		clients.append(client)
		(client.net as NetClient).connect_to(NetTestSupport.url(server))
	check(await _wait(func() -> bool: return clients.all(func(c: Dictionary) -> bool: return (c.net as NetClient).is_online())), "Two clients connect")
	for i in clients.size():
		check(await NetTestSupport.login(self, clients[i], ["An", "Binh"][i]), "Client %d logs in" % i)
		(clients[i].net as NetClient).join(["An", "Binh"][i], RoomRules.PUBLIC_CODE)
	var net_a := clients[0].net as NetClient
	var net_b := clients[1].net as NetClient
	var peer_a := str(net_a.api.get_unique_id())
	check(await _wait(func() -> bool: return net_b.room != null and net_b.room.players.get_node_or_null(peer_a) != null), "B sees A")
	var a_on_b := net_b.room.players.get_node(peer_a) as RemotePlayer
	var id := "campus/Benches_Item_000.0"
	var at := NetServer.BENCHES.position_of(&"", id)
	var answers_a := record(net_a.bench_answered)
	var answers_b := record(net_b.bench_answered)
	net_a.request_seat(id)
	check(await _wait(func() -> bool: return answers_a.size() == 1) and answers_a[0][1] != "", "Cannot sit from the gate")
	for client: Dictionary in clients:
		(client.player as Node2D).position = at
		check(await NetTestSupport.walk_on_server(self, server, (client.net as NetClient).api.get_unique_id(), at), "Walk to the bench")
	net_a.request_seat("campus/Benches_Item_000.2")
	check(await _wait(func() -> bool: return answers_a.size() == 2) and answers_a[1][1] != "", "No third slot")
	var req_a := net_a.request_seat(id)
	var req_b := net_b.request_seat(id)
	check(await _wait(func() -> bool: return answers_a.size() == 3 and answers_b.size() == 1), "Both receive a decision")
	var a_won: bool = answers_a.back()[1] == ""
	check(a_won != (answers_b.back()[1] == ""), "Exactly one simultaneous claim succeeds")
	if a_won:
		req_b = net_b.request_seat("campus/Benches_Item_000.1")
	else:
		req_a = net_a.request_seat("campus/Benches_Item_000.1")
	var b_on_a := net_a.room.player_node(net_b.api.get_unique_id())
	check(await _wait(func() -> bool: return a_on_b.on_bench and b_on_a.on_bench), "Both can sit side by side")
	check(a_on_b.paperdoll().sitting and a_on_b.paperdoll().position.y == -BenchSeats.RAISE, "A's drawing sits on the seat")
	var other := NetTestSupport.make_client(self, "OtherRoom")
	clients.append(other)
	var net_c := other.net as NetClient
	net_c.connect_to(NetTestSupport.url(server))
	check(await _wait(net_c.is_online) and await NetTestSupport.login(self, other, "Chi"), "Third player logs in")
	net_c.create_room("Chi", false)
	check(await _wait(func() -> bool: return net_c.room != null), "Separate room created")
	(other.player as Node2D).position = at
	check(await NetTestSupport.walk_on_server(self, server, net_c.api.get_unique_id(), at, &"", net_c.room_code), "Reach the same bench")
	net_c.request_seat(id)
	check(await _wait(func() -> bool: return server.lobby.room(net_c.room_code).player_node(net_c.api.get_unique_id()).on_bench), "Same seat in an independent room")
	net_a.release_seat(req_a - 1)
	await ticks(6)
	check(a_on_b.on_bench, "A stale release cannot clear the current claim")
	net_a.release_seat(req_a)
	check(await _wait(func() -> bool: return not a_on_b.on_bench and not a_on_b.paperdoll().sitting), "A gets up: B sees it")
	net_b.release_seat(req_b)
	var room := server.lobby.room(RoomRules.PUBLIC_CODE)
	for i in 2:
		var net := clients[i].net as NetClient
		var level := StringName("level_toa_c_f%d" % (i + 2))
		var spot := String(level) + "/StudySet1.0"
		var point := NetServer.BENCHES.position_of(level, spot)
		net.set_level(level)
		(clients[i].player as Node2D).position = point
		check(await NetTestSupport.walk_on_server(self, server, net.api.get_unique_id(), point, level), "Reach the study area")
		net.request_seat(spot)
	check(await _wait(func() -> bool: return a_on_b.on_bench and b_on_a.on_bench and a_on_b.net_position == b_on_a.net_position), "Same point on different floors")
	net_a.set_level(&"level_toa_a")
	check(await _wait(func() -> bool: return not a_on_b.on_bench), "Changing floors releases the seat")
	var b_id := net_b.api.get_unique_id()
	net_b.disconnect_from_server()
	check(await _wait(func() -> bool: return room.player_node(b_id) == null), "Disconnect removes B's claim")
	net_b.connect_to(NetTestSupport.url(server))
	check(await _wait(net_b.is_online) and await NetTestSupport.login(self, clients[1], "Binh"), "B reconnects")
	net_b.join("Binh", RoomRules.PUBLIC_CODE)
	check(await _wait(func() -> bool: return net_b.room != null and room.player_node(net_b.api.get_unique_id()) != null), "B rejoins")
	check(not room.player_node(net_b.api.get_unique_id()).on_bench, "No stale claim after reconnect")
	NetTestSupport.cleanup(server, clients)


func _test_longer_bubble() -> void:
	var holder := Node2D.new()
	root.add_child(holder)
	var overhead := (load(OVERHEAD) as PackedScene).instantiate() as OverheadLabels
	overhead.bubble_seconds = 0.2
	holder.add_child(overhead)
	await ticks(1)
	overhead.say("ngồi đây đi", 2.0)
	await create_timer(0.3).timeout
	check_eq(overhead.bubble_text(), "ngồi đây đi", "A bubble said at a bench lasts twice as long")
	await create_timer(0.2).timeout
	await ticks(1)
	check_eq(overhead.bubble_text(), "", "and then goes")
	holder.free()


func _wait(condition: Callable) -> bool:
	return await NetTestSupport.wait_until(self, condition)
