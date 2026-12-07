extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/piano_mail_test.gd
## Hộp thư giai điệu (PD-096). PianoLetter: what a melody may be. AccountStore: letters kept, heard, dropped, gone with a
## block, and a schema 7 file opened at schema 8. A real server and clients: only friends, no block, the rate, the full
## mailbox, two weeks. The flow at the piano: record in Đàn tự do, hear it again, send it to a friend who is offline; the
## friend is told on coming online, hears it at the piano and answers.

const PLACE := &"loc_piano_toa_a"
const V7_DB := "user://piano_mail_test_v7.db"
const DAY := 86400

var server: NetServer
var clients: Dictionary[String, Dictionary] = {}
var wirings: Dictionary[String, PianoWiring] = {}
var events: Dictionary[String, Array] = {}
var now: int = 0
var unix := [1_800_000_000]
var uptime := [1000.0]


func run_tests() -> void:
	_test_rules()
	_test_store()
	_test_migration()
	server = NetTestSupport.start_server(self)
	server.piano_mail.clock = func() -> int: return unix[0]
	server.piano_mail.uptime = func() -> float: return uptime[0]
	check(await _connect("A", "Minh Khoa") and await _connect("B", "Bao Ngoc") and await _connect("C", "Gia Huy"), "Three clients are in the room")
	var accounts := server.accounts
	accounts.add_friend_request(_account("A"), _account("B"), 1)
	accounts.accept_friend(_account("A"), _account("B"))
	await _test_limits()
	await _test_flow()
	for wiring: PianoWiring in wirings.values():
		wiring.host.free()
	NetTestSupport.cleanup(server, clients.values())
	await ticks(2)


func _test_rules() -> void:
	check(PianoLetter.is_valid([0, 0, 500, 4, 500, 2, 8000, 1]), "Notes on the five keys within 8 seconds are a melody")
	check(not PianoLetter.is_valid([]), "no notes are not")
	check(not PianoLetter.is_valid([0, 0, 500]), "nor is half a note")
	check(not PianoLetter.is_valid([0, 5]) and not PianoLetter.is_valid([0, -1]), "nor another key")
	check(not PianoLetter.is_valid([-1, 0]) and not PianoLetter.is_valid([8001, 0]), "nor a note outside the 8 seconds")
	check(not PianoLetter.is_valid([500, 0, 400, 0]), "nor notes out of order")
	var long := PackedInt32Array()
	for index in PianoLetter.MAX_NOTES:
		long.append_array([index, 0])
	check(PianoLetter.is_valid(long), "32 notes are allowed")
	long.append_array([100, 0])
	check(not PianoLetter.is_valid(long), "33 are not")
	check_eq(PianoLetter.KEYS, PianoJam.ACTIONS.size(), "The keys are those of Đàn tự do")
	for reason: int in PianoLetter.Refusal.values():
		check((PianoLetter.result_text(reason) == PianoLetter.SENT) == (reason == PianoLetter.Refusal.NONE), "Refusal %d has a text" % reason)
	check_eq([PianoLetter.age_text(5), PianoLetter.age_text(130), PianoLetter.age_text(7300), PianoLetter.age_text(3 * DAY)],
			["vừa xong", "2 phút trước", "2 giờ trước", "3 ngày trước"], "Ages read well")


func _test_store() -> void:
	var store := AccountStore.new()
	store.open(AccountStore.MEMORY)
	var a := int(store.find_or_create("t:a", "An").id)
	var b := int(store.find_or_create("t:b", "Binh").id)
	var first := store.add_letter(a, b, "[0,1]", 0, 100)
	var second := store.add_letter(a, b, "[0,2]", 0, 200)
	check(first > 0 and second > first and store.unheard_letters(b) == 2, "Letters are stored")
	check_eq(store.letters_to(b, 0).map(func(row: Dictionary) -> Array: return [int(row.id), str(row.name)]), [[second, "An"], [first, "An"]], "Newest first, with the sender's name")
	check(store.letters_to(a, 0).is_empty(), "The sender has none")
	store.hear_letter(first, a)
	check_eq(store.unheard_letters(b), 2, "Only the recipient marks a letter heard")
	store.hear_letter(first, b)
	check_eq(store.unheard_letters(b), 1, "and then it is")
	store.drop_letters_before(100)
	check(store.letter(first).is_empty() and not store.letter(second).is_empty(), "Old letters are dropped")
	store.block(b, a, 300)
	check(store.letter(second).is_empty(), "A block takes the letters between the two away")
	store.close()


func _test_migration() -> void:
	var path := ProjectSettings.globalize_path(V7_DB)
	DirAccess.remove_absolute(path)
	var store := AccountStore.new()
	store.open(V7_DB)
	var a := int(store.find_or_create("t:a", "An").id)
	store._exec("DROP TABLE piano_letters")
	store._exec("UPDATE meta SET value = '7' WHERE key = 'schema_version'")
	store.close()
	check(store.open(V7_DB) and store.schema_version() == AccountStore.SCHEMA_VERSION and AccountStore.SCHEMA_VERSION >= 8, "A schema 7 file opens at the current schema")
	check(str(store.player(a).name) == "An" and store.add_letter(a, a, "[0,0]", 0, 1) > 0, "keeping its accounts, with the new table")
	store.close()
	DirAccess.remove_absolute(path)


func _test_limits() -> void:
	var answers := record(_channel("A").letter_answered)
	var melody := PackedInt32Array([0, 0, 400, 2])
	_channel("A").send_letter(_account("C"), melody, 0)
	await _until(func() -> bool: return answers.size() == 1)
	check_eq(answers[0][0], PianoLetter.Refusal.NOT_FRIENDS, "A stranger gets no melody")
	_channel("A").send_letter(_account("B"), PackedInt32Array([0, 9]), 0)
	await _until(func() -> bool: return answers.size() == 2)
	check_eq(answers[1][0], PianoLetter.Refusal.BAD, "Data that is no melody is refused")
	for index in 4:
		_channel("A").send_letter(_account("B"), melody, 999)
	await _until(func() -> bool: return answers.size() == 6)
	check_eq(answers.slice(2).map(func(args: Array) -> int: return args[0]), [PianoLetter.Refusal.NONE, PianoLetter.Refusal.NONE,
			PianoLetter.Refusal.NONE, PianoLetter.Refusal.TOO_FAST], "Three at once, then the sender waits")
	await _until(func() -> bool: return events["B"].size() == 3)
	check_eq(events["B"][0], ["letter", "Minh Khoa"], "The friend, online, is told")
	check(server.accounts.letters_to(_account("B"), 0).all(func(row: Dictionary) -> bool: return int(row.reply_to) == 0), "An answer to a letter one did not get is an ordinary letter")
	while server.accounts.unheard_letters(_account("B")) < PianoLetter.MAX_UNHEARD:
		server.accounts.add_letter(_account("A"), _account("B"), "[0,0]", 0, unix[0])
	uptime[0] += 100.0
	_channel("A").send_letter(_account("B"), melody, 0)
	await _until(func() -> bool: return answers.size() == 7)
	check_eq(answers[6][0], PianoLetter.Refusal.FULL, "20 unheard melodies fill the mailbox")
	unix[0] += 14 * DAY
	_channel("A").send_letter(_account("B"), melody, 0)
	await _until(func() -> bool: return answers.size() == 8)
	check(answers[7][0] == PianoLetter.Refusal.NONE and server.accounts.unheard_letters(_account("B")) == 1, "Two weeks later they are gone")
	server.accounts._exec("INSERT INTO blocks (blocker, blocked, created_at) VALUES (?, ?, 1)", [_account("B"), _account("A")])
	server.moderation.forget(_account("A"))  # its cache of blocks
	_channel("A").send_letter(_account("B"), melody, 0)
	await _until(func() -> bool: return answers.size() == 9)
	check_eq(answers[8][0], PianoLetter.Refusal.NOT_FRIENDS, "Nothing crosses a block")
	server.accounts._exec("DELETE FROM blocks")
	server.moderation.forget(_account("A"))
	server.accounts._exec("DELETE FROM piano_letters")
	uptime[0] += 100.0


func _test_flow() -> void:
	# B goes offline; A records at the piano and sends.
	(clients["B"].net as NetClient).disconnect_from_server()
	await _until(func() -> bool: return server.login.peer_of(_stored("Bao Ngoc")) == 0)
	var a := wirings["A"]
	check(a.open(PLACE), "A opens the piano")
	(a.screen.get_node("%Jam") as Button).pressed.emit()
	var jam := a.screen as PianoJam
	await ticks(2)
	check(_button(jam, "Mail").text == PianoJam.MAIL and not _button(jam, "Mail").disabled, "Đàn tự do has the mailbox")
	check(_button(jam, "Listen").disabled and _button(jam, "Send").disabled, "Before a recording there is nothing to hear or send")
	_button(jam, "Record").pressed.emit()
	check(jam.take_state == PianoJam.Take.RECORDING and _button(jam, "Record").text == PianoJam.STOP, "Ghi starts a recording")
	for note: Array in [[300, &"pn_lane_1", 0], [900, &"pn_lane_3", 2], [1500, &"pn_lane_5", 4]]:
		now += (int(note[0]) - jam._clock.song_ms(now)) * 1000
		await tap_action(note[1])
	check_eq(jam.take, PackedInt32Array([300, 0, 900, 2, 1500, 4]), "The keys are kept with their times")
	now += 8_000_000
	await ticks(2)
	check(jam.take_state == PianoJam.Take.NONE and (jam.get_node("%Note") as Label).text == PianoJam.TAKE_FORMAT % 3, "It ends after 8 seconds")
	await tap_action(&"pn_lane_2")
	check_eq(jam.take.size(), 6, "Keys after it are not recorded")
	var keys := record(jam.key_played)
	_button(jam, "Listen").pressed.emit()
	now += 350_000
	await ticks(2)
	check(jam.take_state == PianoJam.Take.PLAYING and jam._take_index == 2 and jam._lit[0] > 0 and keys.is_empty(), "Nghe lại plays it, lighting the keys")
	now += 1_200_000
	await ticks(2)
	now += 1_200_000
	await ticks(2)
	check_eq(jam.take_state, PianoJam.Take.NONE, "and ends")
	jam.offset_ms = 100
	_button(jam, "Record").pressed.emit()
	now += 400_000
	await tap_action(&"pn_lane_2")
	check_eq(jam.take, PackedInt32Array([300, 1]), "The calibrated latency is taken off")
	_button(jam, "Record").pressed.emit()
	_button(jam, "Send").pressed.emit()
	var list := a.screen as PianoMailbox
	check(list != null and not list.shows_letters, "Gửi asks for whom")
	await _until(func() -> bool: return list.get_node("%List").get_child_count() == 1)
	list.back_requested.emit()
	jam = a.screen as PianoJam
	check(jam != null and jam.take == PackedInt32Array([300, 1]), "Going back keeps the recording")
	_button(jam, "Send").pressed.emit()
	list = a.screen as PianoMailbox
	await _until(func() -> bool: return list.get_node("%List").get_child_count() == 1)
	check_eq((list.get_node("%List").get_child(0) as Button).text, "Bao Ngoc", "The offline friend is in the list")
	(list.get_node("%List").get_child(0) as Button).pressed.emit()
	check(await _until(func() -> bool: return (list.get_node("%Status") as Label).text == PianoLetter.SENT), "The melody is sent")
	a.close()
	# A leaves; B comes online and is told.
	(clients["A"].net as NetClient).disconnect_from_server()
	unix[0] += 2 * 3600
	events["B"].clear()
	check(await _join("B", "Bao Ngoc"), "B comes online later")
	check(await _until(func() -> bool: return events["B"].has(["letter", "Minh Khoa"])), "and is told a melody waits")
	var b := wirings["B"]
	b.open(PLACE)
	var jam_button := b.screen.get_node("%Jam") as Button
	check(await _until(func() -> bool: return jam_button.text == PianoMenu.JAM_FORMAT % 1), "The song list counts it on Đàn tự do")
	jam_button.pressed.emit()
	jam = b.screen as PianoJam
	check(_button(jam, "Mail").text == PianoJam.MAIL_FORMAT % 1, "and Đàn tự do on Hộp thư")
	jam.take = PackedInt32Array([100, 2])
	_button(jam, "Mail").pressed.emit()
	list = b.screen as PianoMailbox
	await ticks(2)
	var row := list.get_node("%List").get_child(0) as Button
	check_eq(row.text, PianoMailbox.NEW_FORMAT % "Minh Khoa · 2 giờ trước", "The mailbox lists it as new")
	row.pressed.emit()
	jam = b.screen as PianoJam
	check(jam != null and jam.take_state == PianoJam.Take.PLAYING and jam.take == PackedInt32Array([300, 1]), "Choosing it plays it")
	check((jam.get_node("%Heading") as Label).text == "Giai điệu của Minh Khoa" and not _button(jam, "Send").visible and _button(jam, "Record").text == PianoJam.REPLY, "with Đáp")
	check(await _until(func() -> bool: return server.accounts.unheard_letters(_account("B")) == 0), "The server knows it was heard")
	_button(jam, "Record").pressed.emit()
	check((jam.get_node("%Heading") as Label).text == "Đáp Minh Khoa" and jam.take.is_empty(), "Đáp records the answer")
	now += 200_000
	await tap_action(&"pn_lane_4")
	_button(jam, "Record").pressed.emit()
	check(_button(jam, "Send").visible and not _button(jam, "Send").disabled, "and it can be sent")
	_button(jam, "Send").pressed.emit()
	check(await _until(func() -> bool: return (jam.get_node("%Note") as Label).text == PianoLetter.SENT), "to the friend at once")
	await tap_action(&"pause")
	check(b.screen is PianoMailbox, "Esc goes back to the mailbox")
	list = b.screen as PianoMailbox
	await ticks(2)
	check(not (list.get_node("%List").get_child(0) as Button).text.begins_with("Mới"), "where the melody is no longer new")
	await tap_action(&"pause")
	jam = b.screen as PianoJam
	check(jam != null and _button(jam, "Mail").text == PianoJam.MAIL and jam.take == PackedInt32Array([100, 2]), "and again to Đàn tự do, which kept its melody")
	await ticks(2)
	await tap_action(&"pause")
	check(b.screen is PianoMenu and (b.screen.get_node("%Jam") as Button).text == PianoMenu.JAM, "and again to the song list")
	b.close()
	# A comes back for the answer.
	events["A"].clear()
	check(await _join("A", "Minh Khoa") and await _until(func() -> bool: return events["A"].has(["letter", "Bao Ngoc"])), "A, back online, is told of the answer")
	check(await _until(func() -> bool: return wirings["A"].mail.letters.size() == 1) and wirings["A"].mail.letters[0].reply, "It is marked as an answer")
	(clients["A"].net as NetClient).disconnect_from_server()
	var sent := record(wirings["A"].mail.sent)
	wirings["A"].mail.send(1, PackedInt32Array([0, 0]))
	check(sent == [[PianoLetter.Refusal.OFFLINE]], "Sending without a connection says so")


func _connect(key: String, display_name: String) -> bool:
	clients[key] = NetTestSupport.make_client(self, key)
	var net := clients[key].net as NetClient
	events[key] = []
	(clients[key].lobby.get_node("Friends") as NetFriends).event_received.connect(func(kind: String, who: String) -> void: events[key].append([kind, who]))
	if not await _join(key, display_name):
		return false
	var wiring := PianoWiring.new(ModeController.new(), Control.new())
	wiring.host.size = Vector2(640, 360)
	root.add_child(wiring.host)
	wiring.now_usec = func() -> int: return now
	wiring.use_audio_clock = false
	wiring.settings = LocalSettings.new("user://piano_mail_test.cfg")
	wiring.settings.set_piano_offset_ms(0)
	wiring.bind_net(net)
	wirings[key] = wiring
	return true


func _join(key: String, display_name: String) -> bool:
	var net := clients[key].net as NetClient
	net.connect_to(NetTestSupport.url(server))
	if not await _until(func() -> bool: return net.is_online()) or not await NetTestSupport.login(self, clients[key], display_name):
		return false
	net.join(display_name, RoomRules.PUBLIC_CODE)
	return await _until(func() -> bool:
		return net.room != null and server.lobby.room(RoomRules.PUBLIC_CODE).player_node(net.api.get_unique_id()) != null)


func _channel(key: String) -> NetFriends:
	return (clients[key].net as NetClient).friends


func _account(key: String) -> int:
	return server.login.account_of((clients[key].net as NetClient).api.get_unique_id())


func _stored(display_name: String) -> int:
	return int(server.accounts._select("SELECT id FROM players WHERE name = ?", [display_name])[0].id)


func _button(jam: PianoJam, named: String) -> Button:
	return jam.get_node("%" + named) as Button


func _until(condition: Callable) -> bool:
	return await NetTestSupport.wait_until(self, condition)
