extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/piano_duet_test.gd
## Song tấu (PD-095), with real clients: who plays which phrase; opening, joining, refusing and giving up a duet; both
## screens say whose turn it is; only one's own phrases are judged; the partner's notes sound, and reach the people
## nearby as one play; a partner who leaves or disconnects is replaced by the game and nobody is stuck; nothing is
## scored; a pause does not stop the song.

const LEVEL := &"level_toa_a"
const PLACE := &"loc_piano_toa_a"
const KEY := "song_ode_to_joy_v2:easy"
const SONG := &"song_ode_to_joy_v2"
const AT_PIANO := Vector2(664, 512)
const AWAY := Vector2(1000, 600)
const PARAMS: PianoParams = preload("res://data/minigames/piano/piano.tres")

var server: NetServer
var clients: Array = []
var nets: Array[NetClient] = []
## The clients' piano flows (A and B).
var wirings: Array[PianoWiring] = []
var now: int = 0


func run_tests() -> void:
	_test_parts()
	await _start()
	await _test_lobby()
	await _test_play()
	await _test_leave()
	await _test_disconnect()
	for wiring in wirings:
		wiring.host.free()
	for index in 2:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://piano_duet_test_%d.cfg" % index))
	NetTestSupport.cleanup(server, clients)
	await ticks(2)


func _test_parts() -> void:
	var ode := PianoChart.load_song(SONG)
	var first := PianoRun.duet(ode, &"normal", 0)
	var second := PianoRun.duet(ode, &"normal", 1)
	check(first.notes.all(func(note: Vector3i) -> bool: return ode.phrase_of(note.x) in [0, 2]), "The first part has phrases 1 and 3")
	check(second.notes.all(func(note: Vector3i) -> bool: return ode.phrase_of(note.x) in [1, 3]), "the second part 2 and 4")
	check(first.notes == second.others and second.notes == first.others and first.notes.size() + second.notes.size() == ode.note_count(&"normal"),
			"Together they are the whole song, and each sees the other's notes")
	check(not first.is_ranked() and first.backing == ode.backing(&"normal"), "A duet is not ranked")
	check_eq(first.start_ms(), -PianoDuet.LEAD_BEATS * ode.beat_ms, "It starts some beats before the song")
	check(first.is_mine(ode.phrases[0].x) and not first.is_mine(ode.phrases[1].x) and first.is_mine(ode.phrases[1].x + 50, 100), "is_mine knows the turns, with some slack")
	check(PianoDuet.chart_of("x:easy") == null and PianoDuet.chart_of(SONG + ":expert") == null
			and PianoDuet.chart_of(KEY) != null, "Only a song of the game can be shared")


func _start() -> void:
	server = NetTestSupport.start_server(self)
	server.piano_duet._limit = RateLimit.new(1000.0, 1000.0)
	var names := ["Minh Khoa", "Bao Ngoc", "Gia Huy"]
	for branch: String in ["A", "B", "C"]:
		var client: Dictionary = NetTestSupport.make_client(self, branch)
		clients.append(client)
		nets.append(client.net as NetClient)
		nets.back().connect_to(NetTestSupport.url(server))
	await NetTestSupport.wait_until(self, func() -> bool: return nets.all(func(net: NetClient) -> bool: return net.is_online()))
	for index in 3:
		check(await NetTestSupport.login(self, clients[index], names[index]), "%s logs in" % names[index])
		nets[index].join(names[index], RoomRules.PUBLIC_CODE)
	check(await NetTestSupport.wait_until(self, func() -> bool: return nets.all(func(net: NetClient) -> bool:
		return net.room != null and _room().player_node(net.api.get_unique_id()) != null)), "Three clients are in the room")
	for index in 2:
		var cfg := "user://piano_duet_test_%d.cfg" % index
		DirAccess.remove_absolute(ProjectSettings.globalize_path(cfg))
		var wiring := PianoWiring.new(ModeController.new(), Control.new())
		wiring.settings = LocalSettings.new(cfg)
		wiring.host.size = Vector2(640, 360)
		root.add_child(wiring.host)
		wiring.bind_net(nets[index])
		wiring.now_usec = func() -> int: return now
		wirings.append(wiring)
	var hearing := PianoListener.new()
	hearing.name = "PianoListener"
	hearing.bind(nets[2])
	nets[2].add_child(hearing)
	for index in 3:
		await _enter(index, AT_PIANO if index == 0 else AWAY)


func _room() -> NetRoom:
	return server.lobby.room(RoomRules.PUBLIC_CODE)


func _id(index: int) -> int:
	return nets[index].api.get_unique_id()


## Puts a client inside Tòa A at `at`, as the shell does through the door.
func _enter(index: int, at: Vector2) -> void:
	var node := _room().player_node(_id(index))
	var player := clients[index].player as Node2D
	player.position = (load("res://data/net/shared_levels.tres") as SharedLevels).entry(LEVEL)
	nets[index].set_level(LEVEL)
	await NetTestSupport.wait_until(self, func() -> bool: return node.level_id == LEVEL)
	player.position = at
	await NetTestSupport.wait_until(self, func() -> bool: return node.net_position.distance_to(at) < 2.0)


func _until(condition: Callable) -> bool:
	return await NetTestSupport.wait_until(self, condition)


func _open(index: int) -> PianoMenu:
	if not wirings[index].is_open():
		wirings[index].open(PLACE)
	return wirings[index].screen as PianoMenu


func _duet_button(index: int) -> Button:
	return wirings[index].screen.get_node("%Duet") as Button


func _screen(index: int) -> PianoScreen:
	return wirings[index].screen as PianoScreen


## A opens a duet and B joins it; true when both play.
func _begin() -> bool:
	_open(0)
	_duet_button(0).pressed.emit()
	await _until(func() -> bool: return wirings[1].duet.has_offer())
	_open(1)
	_duet_button(1).pressed.emit()
	return await _until(func() -> bool: return _screen(0) != null and _screen(1) != null)


## Both clocks to song time `at_ms`.
func _seek(at_ms: int) -> void:
	now += (at_ms - _screen(0).song_ms()) * 1000
	await ticks(2)


## Client `index` presses `lane` now (the other's screen would take the same key event).
func _press(index: int, lane: int) -> void:
	for other in wirings:
		if other.screen != null:
			other.screen.set_process_input(other == wirings[index])
			other.screen.set_process_unhandled_input(other == wirings[index])
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = PianoScreen.ACTIONS[lane]
		event.pressed = pressed
		Input.parse_input_event(event)
		await ticks(1)
	for other in wirings:
		if other.screen != null:
			other.screen.set_process_input(true)
			other.screen.set_process_unhandled_input(true)


func _test_lobby() -> void:
	var told_c := record(nets[2].piano_duet_received)
	var notices := record(wirings[1].notice)
	nets[2].send_piano_duet(PianoDuet.Ask.OPEN, KEY)
	check(await _until(func() -> bool: return told_c.size() == 1) and told_c[0][0] == PianoDuet.Tell.REFUSED, "A duet is opened only at the piano")
	nets[0].send_piano_duet(PianoDuet.Ask.OPEN, "song_missing:easy")
	await ticks(15)
	check(not server.piano_duet.is_waiting(_id(0)), "and only of a song of the game")

	var menu := _open(0)
	check(menu != null and not _duet_button(0).disabled and _duet_button(0).text == PianoMenu.DUET_OPEN, "The song list offers Song tấu")
	menu.duet_requested.emit(SONG, &"easy")
	var lobby := wirings[0].screen as PianoDuetLobby
	check(lobby != null and str(lobby.get_node("%Song").get(&"text")) == "Ode an die Freude · Dễ" and str(lobby.get_node("%Status").get(&"text")) == PianoDuetLobby.WAITING,
			"A waits for a partner")
	check(await _until(func() -> bool: return wirings[1].duet.has_offer()), "B, in the level, is told")
	check_eq(notices, [["Minh Khoa chờ người chơi cùng ở đàn"]], "in a notice, without leaving the walk")
	check(not wirings[1].is_open(), "and stays out of the piano")
	_open(1)
	check(_duet_button(1).text == PianoMenu.DUET_JOIN and not _duet_button(1).disabled, "B's song list says Vào song tấu")
	_duet_button(1).pressed.emit()
	var refused := func() -> bool:
		return wirings[1].screen is PianoDuetLobby and str(wirings[1].screen.get_node("%Status").get(&"text")) == PianoDuetLobby.REFUSED
	check(await _until(refused), "B is not at the piano: not yet, and reads why")
	(wirings[1].screen.get_node("%Cancel") as Button).pressed.emit()
	check(wirings[1].screen is PianoMenu, "and goes back to the song list")
	check(server.piano_duet.is_waiting(_id(0)), "A still waits")
	server.piano_duet.blocked = func(_a: int, _b: int) -> bool: return true
	await _enter(1, AT_PIANO + Vector2(4, 0))
	_duet_button(1).pressed.emit()
	check(await _until(refused) and server.piano_duet.is_waiting(_id(0)), "Nobody joins across a block")
	(wirings[1].screen.get_node("%Cancel") as Button).pressed.emit()
	server.piano_duet.blocked = server.moderation.is_blocked

	(wirings[0].screen.get_node("%Cancel") as Button).pressed.emit()
	check(wirings[0].screen is PianoMenu, "Hủy goes back to the song list")
	check(await _until(func() -> bool: return not wirings[1].duet.has_offer()), "and the offer goes")
	check(_duet_button(1).text == PianoMenu.DUET_OPEN, "B's song list says Song tấu again")
	told_c.clear()
	_duet_button(0).pressed.emit()
	await _until(func() -> bool: return wirings[1].duet.has_offer())
	nets[2].set_level(&"")
	await _until(func() -> bool: return _room().player_node(_id(2)).level_id == &"")
	told_c.clear()
	await _enter(2, AWAY)
	check(await _until(func() -> bool: return not told_c.is_empty() and told_c[0][0] == PianoDuet.Tell.OFFER and told_c[0][1] == _id(0)), "Someone who walks in is told of the duet waiting")
	wirings[0].close()
	check(await _until(func() -> bool: return not wirings[1].duet.has_offer()), "Leaving the piano gives it up too")
	wirings[1].close()


func _test_play() -> void:
	var saved := record(server.scores.round_saved)
	var hearing := nets[2].get_node("PianoListener") as PianoListener
	# An earlier play of A's, still on its way as after a lost connection: B and C hear only the duet (counted below).
	for i in NetRoom.PIANO_BATCH_NOTES * 60:
		nets[0].send_piano_note(i, 50)
	check(await _begin(), "A opens and B joins: both play")
	if _screen(0) == null or _screen(1) == null:
		return
	var a := _screen(0)
	var b := _screen(1)
	var ode := a.chart
	check(a.run.part == 0 and b.run.part == 1 and a.partner_name == "Bao Ngoc" and b.partner_name == "Minh Khoa", "A has the odd phrases, B the even ones")
	check(a.song_ms() == a.run.start_ms() and b.song_ms() == b.run.start_ms(), "The song starts for both, some beats ahead")
	check(await _until(func() -> bool: return hearing.is_hearing(_id(0))), "C hears the duet")
	check(not hearing.is_hearing(_id(1)), "as one play")
	check(not (wirings[1].listener as PianoListener).is_hearing(_id(0)), "B does not hear A's play a second time")
	await _seek(-2000)
	check(str(a.get_node("%Turn").get(&"text")) == "Lượt của bạn" and str(b.get_node("%Turn").get(&"text")) == "Lượt của Minh Khoa", "Both know whose turn it is")

	# Câu 1: A plays, B listens.
	var notes_a := record(nets[0].piano_notes_received)
	var notes_b := record(nets[1].piano_notes_received)
	var notes_c := record(nets[2].piano_notes_received)
	var first := a.run.notes[0]
	await _seek(first.x)
	await _press(0, first.y)
	check(a.judge.perfect == 1, "A's note is judged")
	check(await _until(func() -> bool: return notes_b.size() == 1 and notes_c.size() == 1), "and reaches B and C")
	check(notes_b[0][0] == _id(0) and Array(notes_b[0][1]) == [first.x, first.z], "as a note of A's")
	check_eq(b._partner_notes.size(), 1, "B's screen has it waiting")
	await _press(1, 0)
	check(b.judge.stray == 0 and b.judge.miss == 0, "B's keys rest during A's phrase, and A's notes are not B's misses")
	await _seek(first.x + PianoDuet.PARTNER_DELAY_MS + 10)
	check(b._partner_notes.is_empty(), "and it sounds a moment later")
	await _seek(ode.phrases[1].x - 3 * ode.beat_ms + 20)
	check_eq(str(b.get_node("%Popup").get(&"text")), "3", "The beats before B's turn are counted")

	# Câu 2: B plays; a pause does not stop the song.
	var second := b.run.notes[0]
	await _seek(second.x)
	check(str(b.get_node("%Turn").get(&"text")) == "Lượt của bạn" and str(a.get_node("%Turn").get(&"text")) == "Lượt của Bao Ngoc", "The turn changes for both")
	await _press(1, second.y)
	check(b.judge.perfect == 1, "B's note is judged")
	check(await _until(func() -> bool: return notes_a.size() == 1 and notes_c.size() == 2), "and reaches A and C")
	check(notes_a[0][0] == _id(1) and notes_c[1][0] == _id(0), "for C as part of the same play")
	b.pause()
	await _seek(second.x + 1000)
	check(b.is_paused() and b.song_ms() == a.song_ms(), "B's pause leaves the song running")
	check(not (b.get_node("%Pause/%Replay") as Control).visible, "and offers no Chơi lại")
	b.resume()
	check(not b.is_paused() and not b._counting_in, "Tiếp tục goes on at once")
	b.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(not b.is_paused(), "A lost focus does not pause a duet")

	await _seek(ode.duration_ms + PianoScreen.PRACTICE_TAIL_MS + PARAMS.good_ms)
	await ticks(3)
	var end := wirings[0].screen as PianoPracticeEnd
	check(end != null and wirings[1].screen is PianoPracticeEnd, "The song ends for both")
	if end == null:
		return
	check_eq(str(end.get_node("%Title").get(&"text")), PianoPracticeEnd.DUET_TITLE, "on the end of the duet")
	check(str(end.get_node("%Note").get(&"text")).contains("Bao Ngoc") and (end.get_node("%Again") as Button).text == PianoPracticeEnd.DUET_AGAIN
			and not (end.get_node("%Full") as Control).visible, "naming the partner")
	check(await _until(func() -> bool: return not hearing.is_hearing(_id(0))), "C hears it end")
	await ticks(20)
	check(saved.is_empty() and wirings[0].best_scores.is_empty() and not wirings[0].duet.partner_gone, "Nothing is scored, and an end is no leaving")
	(end.get_node("%Again") as Button).pressed.emit()
	check(wirings[0].screen is PianoDuetLobby and await _until(func() -> bool: return wirings[1].duet.has_offer()), "Song tấu tiếp opens another one")
	(wirings[1].screen.get_node("%Again") as Button).pressed.emit()
	check(await _until(func() -> bool: return _screen(0) != null and _screen(1) != null), "which the partner's Song tấu tiếp joins")
	for wiring in wirings:
		wiring.close()
	await ticks(20)


func _test_leave() -> void:
	check(await _begin(), "Another duet")
	var a := _screen(0)
	if a == null:
		return
	var ode := a.chart
	await _seek(ode.phrases[0].x + 100)
	wirings[1].close()
	check(await _until(func() -> bool: return a.partner_auto), "B leaves: A is told")
	var sounded := record(a.note_played)
	await _seek(ode.phrases[1].x + 300)
	check_eq(str(a.get_node("%Turn").get(&"text")), "Bao Ngoc đã rời, đàn tự đỡ", "The game plays B's phrases")
	for note in a.run.others:
		if note.x < ode.phrases[1].y:
			await _seek(note.x + 5)
	check_eq(sounded.size(), a.run.others.filter(func(note: Vector3i) -> bool: return note.x < ode.phrases[1].y).size(), "all of them")
	await _seek(a.run.notes.filter(func(note: Vector3i) -> bool: return note.x >= ode.phrases[2].x)[0].x)
	var third: Vector3i = a.run.notes.filter(func(note: Vector3i) -> bool: return note.x >= ode.phrases[2].x)[0]
	await _press(0, third.y)
	check(a.judge.perfect == 1, "A plays on")
	await _seek(ode.duration_ms + PianoScreen.PRACTICE_TAIL_MS + PARAMS.good_ms)
	await ticks(3)
	var end := wirings[0].screen as PianoPracticeEnd
	check(end != null and str(end.get_node("%Note").get(&"text")) == "Bao Ngoc đã rời, đàn tự đỡ phần còn lại.", "to the end")
	wirings[0].close()
	await ticks(20)
	check(server.piano_duet._partners.is_empty() and server.piano_duet._waiting.is_empty() and server.piano._guests.is_empty(), "The server keeps nothing of it")


func _test_disconnect() -> void:
	check(await _begin(), "A last duet")
	var b := _screen(1)
	if b == null:
		return
	await _seek(500)
	nets[0].disconnect_from_server()
	check(await _until(func() -> bool: return b.partner_auto), "A disconnects: B is told and the game takes A's phrases")
	check(wirings[0].screen is PianoScreen and (wirings[0].screen as PianoScreen).partner_auto, "and A, offline, can finish alone too")
	now += (b.chart.duration_ms + 5000) * 1000
	await ticks(4)
	check(wirings[1].screen is PianoPracticeEnd and wirings[0].screen is PianoPracticeEnd, "Nobody is stuck")
	for wiring in wirings:
		wiring.close()
	await ticks(20)
	check(server.piano_duet._partners.is_empty() and server.piano._sessions.is_empty(), "The server keeps nothing of it")
