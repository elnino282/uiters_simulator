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
	seats.occupied = func(at: Vector2) -> bool: return at == made[0].global_position
	check(not seats.sit(made[0]) and not player.is_sitting(), "A seat someone holds is left alone")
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
	check(player.global_position.distance_to(before + BenchSeats.STAND_OFFSET) < 4.0, "in front of the bench (%s)" % player.global_position)
	check_eq(changes.back(), [false], "and tells the room")
	world.free()


func _test_campus() -> void:
	var campus := (load(CAMPUS) as PackedScene).instantiate()
	root.add_child(campus)
	await ticks(2)
	var facade := campus.get_node("LevelFacade") as LevelFacade
	check(facade.bench_seats != null, "The campus has bench seats")
	check(facade.bench_seats.benches.size() >= 19 and facade.bench_seats.seats().size() == facade.bench_seats.benches.size() * 2,
			"two on each of its %d benches" % facade.bench_seats.benches.size())
	campus.free()


func _test_network() -> void:
	var server := NetTestSupport.start_server(self)
	var clients: Array = []
	for branch in ["A", "B"]:
		var client: Dictionary = NetTestSupport.make_client(self, "Client" + branch)
		clients.append(client)
		(client.net as NetClient).connect_to(NetTestSupport.url(server))
	check(await _wait(func() -> bool: return clients.all(func(c: Dictionary) -> bool: return (c.net as NetClient).is_online())), "Two clients connect")
	for i in clients.size():
		await NetTestSupport.login(self, clients[i], ["An", "Binh"][i])
		(clients[i].net as NetClient).join(["An", "Binh"][i], RoomRules.PUBLIC_CODE)
	var net_a := clients[0].net as NetClient
	var net_b := clients[1].net as NetClient
	var peer_a := str(net_a.api.get_unique_id())
	check(await _wait(func() -> bool: return net_b.room != null and net_b.room.players.get_node_or_null(peer_a) != null), "B sees A")
	var a_on_b := net_b.room.players.get_node(peer_a) as RemotePlayer
	net_a.set_on_bench(true)
	check(await _wait(func() -> bool: return a_on_b.on_bench), "A sits on a bench: B sees it")
	check(a_on_b.paperdoll().sitting and a_on_b.paperdoll().position.y == -BenchSeats.RAISE, "A's drawing sits on the seat")
	net_a.set_on_bench(false)
	check(await _wait(func() -> bool: return not a_on_b.on_bench and not a_on_b.paperdoll().sitting), "A gets up: B sees it")
	net_a.set_on_bench(true)
	await _wait(func() -> bool: return a_on_b.on_bench)
	net_a.set_level(&"level_toa_a")
	check(await _wait(func() -> bool: return not a_on_b.on_bench), "Going into a building gets A off the bench")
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
