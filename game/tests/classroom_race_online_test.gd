extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/classroom_race_online_test.gd
## Four WebSocket clients. Only the classroom clock is stepped, so all eighteen questions fit the suite.
const A := ClassRules.Action
const ROOM := RoomRules.PUBLIC_CODE
const PLACES := ServerClassroom.PLACES
const NAMES := ["Lan", "Minh", "Binh", "Huy"]
var now: int = 100
var server: NetServer
var clients: Array[Dictionary] = []
var channels: Array[NetClassroom] = []
var states: Array[Dictionary] = [{}, {}, {}, {}]
var session: ClassSession
## The fourth client uses the real classroom screen for entry, answering and withdrawal.
var host := Control.new()
var wiring := ClassroomWiring.new(ModeController.new(), host)


func run_tests() -> void:
	server = NetTestSupport.start_server(self)
	server.classroom.clock = func() -> int: return now
	root.add_child(host)
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await _contest()
	wiring.close()
	host.queue_free()
	NetTestSupport.cleanup(server, clients)
	await ticks(2)


func _receive(kind: StringName, data: Dictionary, index: int) -> void:
	if kind == &"state":
		states[index] = data


func _seat(index: int) -> bool:
	var client := NetTestSupport.make_client(self, "Quiz%d" % index)
	clients.append(client)
	var net := client.net as NetClient
	net.connect_to(NetTestSupport.url(server))
	if not await NetTestSupport.wait_until(self, net.is_online) or not await NetTestSupport.login(self, client, NAMES[index]):
		return false
	if index == 3:
		wiring.bind_net(net)
	net.join(NAMES[index], ROOM)
	if not await NetTestSupport.wait_until(self, func() -> bool: return net.room != null):
		return false
	var channel := net.room.classroom
	channels.append(channel)
	channel.received.connect(_receive.bind(index))
	var at := PLACES.seats[index] + PLACES.stand_offset
	(client.player as Node2D).position = at
	net.set_level(PLACES.level_id)
	if not await NetTestSupport.walk_on_server(self, server, net.api.get_unique_id(), at, PLACES.level_id):
		return false
	if index == 3:
		if not wiring.open(ClassroomPlaces.seat_id(index)):
			return false
	else:
		channel.sit(index)
	return await NetTestSupport.wait_until(self, func() -> bool: return states[index].has("race_run"))


func _contest() -> void:
	for i in 4:
		if not await _seat(i):
			check(false, "Client %d reaches a classroom seat" % i)
			return
		if i == 3:
			await _tap_button("Đấu kiến thức")
		else:
			channels[i].act(int(states[i].race_run), 0, A.RACE_JOIN, -1)
		if not await NetTestSupport.wait_until(self, func() -> bool: return states[i].has("race")):
			check(false, "Client %d joins the group" % i)
			return
	session = server.classroom.session(ROOM)
	check_eq(session.race.players, [0, 1, 2, 3], "All four clients seated in join order")
	check_eq(states[3].race.rows.size(), 4, "Last joiner sees the full group")
	_act(0, A.RACE_START)
	if not await _reached("intro", 0, 4):
		check(false, "All four receive the intro")
		return
	check_eq(server.classroom.lessons(), 1, "Draining sees the match")
	now = session.race.deadline
	check(await _reached("question", 1, 4), "All clients see the first question")
	var wrong := (session.race.current_question().answer + 1) % 4
	await tap_action(StringName("cl_answer_%d" % (wrong + 1)))
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return states[3].race.choice == wrong), "Answer travelled from keypress to server and back")
	check_eq(states[0].race.choice, -1, "Private choice stays private")
	await _tap_button("Xin dừng")
	await _tap_button("Xác nhận dừng")
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return not states[3].has("race") and states[0].race.rows.size() == 3), "Fourth player withdraws")
	check_eq(states[3].race_count, -1, "Cannot re-enter midmatch")
	check(wiring.seat == 3 and wiring.is_open() and not wiring.screen.state.has("race"), "Back at the same classroom seat")
	for i in 15:
		if not await _reached("question", i + 1):
			check(false, "Question %d reached by all remaining clients" % (i + 1))
			return
		check_eq(states[0].race.choices, states[2].race.choices, "Same options on the wire")
		var scorer := i % 2 if i < 12 else 2
		_act(scorer, A.RACE_ANSWER, session.race.current_question().answer)
		if not await _reached("reveal", i + 1):
			check(false, "Reveal %d" % (i + 1))
			return
		check_eq(states[1].race.scorer, NAMES[scorer], "Server chose scorer")
		now = session.race.deadline
	check(await _reached("question", 16), "Two tied leaders after 6–6–3")
	check(not states[2].race.can_answer and states[0].race.can_answer, "Only the tied leaders may answer")
	for extra in [16, 17]:
		now = session.race.deadline
		check(await _reached("reveal", extra), "Playoff timeout")
		now = session.race.deadline
		check(await _reached("question", extra + 1), "Another playoff")
	_act(1, A.RACE_ANSWER, session.race.current_question().answer)
	check(await _reached("reveal", 18), "Finalist answers third playoff")
	now = session.race.deadline
	check(await _reached("result", 18), "All three see the result")
	for i in 3:
		check_eq(states[i].race.winner, NAMES[1], "Everyone sees Minh win")
		check_eq(states[i].race.rows[1].score, 7, "Winning point included")
	now = session.race.deadline
	check(await NetTestSupport.wait_until(self, func() -> bool: return states[0].get("race_count") == 0), "Lobby reopens")
	check_eq(server.classroom.lessons(), 0, "Server is idle after the result")


func _act(index: int, action: int, value: int = -1) -> void:
	var race: Dictionary = states[index].race
	channels[index].act(int(race.run), int(race.number), action, value)


func _reached(phase: String, number: int, count: int = 3) -> bool:
	return await NetTestSupport.wait_until(self, func() -> bool:
		for i in count:
			var race: Dictionary = states[i].get("race", {})
			if race.get("phase") != phase or race.get("number") != number:
				return false
		return true)


func _tap_button(title: String) -> void:
	await ticks(1)
	for node in wiring.screen._body.get_children():
		if node is Button and node.text.begins_with(title):
			await tap_gui(node.get_global_rect().get_center())
			return
	check(false, "Missing button " + title)
