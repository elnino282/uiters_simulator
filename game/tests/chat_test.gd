extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/chat_test.gd
## G2c chat (PD-047): ChatRules, then a real server and three clients in one process: messages reach the sender's room
## only (the sender included), too long and too fast messages are refused with a line to the sender, blocked words are
## masked, a message sent again under its number is confirmed again but said once (PD-097), system lines announce joins and leaves, and names reach the other players' nodes.
## A line that greets a member is told to that member once a day, under the same limits (PX-27).

var server: NetServer
var clients: Array = []


func run_tests() -> void:
	_test_rules()
	await _test_chat()
	await _test_greetings()


func _test_rules() -> void:
	check_eq(ChatRules.clean("  xin \t chào\n bạn  "), "xin chào bạn", "Clean drops control characters and extra spaces")
	check(ChatRules.is_graduation_line(ChatRules.GRADUATION_FORMAT % "Minh Khoa"), "A graduation is known by its line")
	check(not ChatRules.is_graduation_line("Máy chủ cập nhật sau 60 giây.") and not ChatRules.is_graduation_line(""), "other announcements are not one")
	check_eq(ChatRules.check(""), ChatRules.Refusal.EMPTY, "An empty message is refused")
	check_eq(ChatRules.check("a".repeat(120)), ChatRules.Refusal.NONE, "120 characters pass")
	check_eq(ChatRules.check("a".repeat(121)), ChatRules.Refusal.TOO_LONG, "121 characters are too long")
	check_eq(ChatRules.clean("đi 👩\u200d"), "đi 👩", "A joiner with nothing after it is dropped")
	check_eq(ChatRules.fit("abcdef", 4), "abcd", "Text is cut to what fits")
	for emoji: String in ["❤️", "👍🏽", "👩\u200d🎓", "🇻🇳"]:
		var whole := "ab" + emoji
		check_eq(ChatRules.fit(whole, whole.length()), whole, "%s fits whole" % emoji)
		for limit in range(2, whole.length()):
			check_eq(ChatRules.fit(whole, limit), "ab", "%s is not cut in two at %d" % [emoji, limit])
	check_eq(ChatRules.fit("🇻🇳🇻🇳", 3), "🇻🇳", "Two flags are cut between them")
	# The rate (owner, 2026-12-01): three at once, then one a second on average (ServerChat's bucket).
	var rate := RateLimit.new(ChatRules.RATE_PER_SECOND, ChatRules.BURST)
	check(rate.allow(1, 0.0) and rate.allow(1, 0.1) and rate.allow(1, 0.2), "Three messages at once pass")
	check(not rate.allow(1, 0.3), "a fourth right after is too fast")
	check(rate.allow(1, 1.3), "and one more passes a second later")
	var words := PackedStringArray(["vl", "đm"])
	check_eq(ChatRules.filter("vl thật", words), "*** thật", "A blocked word is masked")
	check_eq(ChatRules.filter("ĐM, thôi!", words), "***, thôi!", "Case is ignored and punctuation kept")
	check_eq(ChatRules.filter("vlog đmx vl", words), "vlog đmx ***", "Only whole words are masked")
	check_eq(ChatRules.filter("không có gì", PackedStringArray()), "không có gì", "No list, no change")
	var list := ChatRules.load_words()
	check(not list.is_empty(), "The blocked word list loads (%d words)" % list.size())
	check(Array(list).all(func(w: String) -> bool: return w == w.to_lower() and not w.begins_with("#")), "Words are lower case, comments skipped")
	_test_hidden_tricks(list)
	_test_unicode_gaps(list)
	for reason in [ChatRules.Refusal.TOO_LONG, ChatRules.Refusal.TOO_FAST]:
		check(not ChatRules.refusal_text(reason).is_empty(), "Refusal %d has a message" % reason)


## SEC-03: combining marks, hidden characters, look-alike letters, dots and stretched letters do not get a blocked word
## past the filter, while ordinary Vietnamese lines and joined emoji stay as they are.
func _test_hidden_tricks(list: PackedStringArray) -> void:
	check_eq(ChatRules.clean("lo\u0302\u0300n LO\u0323\u0302"), "lồn LỘ", "Clean composes Vietnamese letters typed as marks")
	check_eq(ChatRules.clean("a\u200bb\u200dc\u2060d\ufeffe\u202af"), "abcdef", "Clean drops hidden characters")
	check_eq(ChatRules.clean("\u202ekcuf\u202c ok"), "fuck ok", "Clean writes a right-to-left override out as drawn")
	for emoji: String in ["👩\u200d🎓", "👨\u200d👩\u200d👧", "❤️\u200d🔥", "🏳️\u200d🌈", "👍🏽"]:
		check_eq(ChatRules.clean("ok " + emoji), "ok " + emoji, "%s keeps its joiner" % emoji)
	var tricks := {
		"lo\u0302\u0300n": "***", "LÔ\u0300N": "***", "đ\u200bm": "***", "\u202ekcuf": "***", "fu\u0441k": "***",
		"f.u.c.k": "***", "đ.m": "***", "v.l thật": "*** thật", "fuuuck": "***", "đmmm": "***", "ĐMM": "***",
		"clm": "***", "S.H.I.T!": "***!", "ồ thôi...vl": "ồ thôi...***", "ok đéo": "ok ***", "lồồn": "***",
		"l\u043e\u0302\u0300n": "***",
	}
	for raw: String in tricks:
		check_eq(ChatRules.filter(ChatRules.clean(raw), list), tricks[raw], "%s is masked" % raw.c_escape())
	var ordinary := [
		"Chào các bạn, mình là sinh viên năm nhất", "Đi học buổi sáng mệt quá", "Tối nay đi uống lon bia không?",
		"Nhớ đeo khẩu trang khi vào lớp nha", "Cái đĩa này của ai vậy?", "Thầy dạy môn IT001 hay lắm",
		"Điểm giữa kỳ được 8.5, vui ghê", "Mai thi cuối kỳ rồi, ôn bài chưa?", "CLB bóng rổ tập lúc 5 giờ chiều",
		"Vào uit.edu.vn xem lịch thi nhé", "Đứng ở cổng A chờ mình xíu", "Căn tin hôm nay có cơm gà",
		"Đội mình thắng rồi 🎉", "Ủa sao đông người vậy trời", "Lát nữa đánh cầu lông không?", "Ê, đợi tao với!",
		"Đếm thử coi có bao nhiêu người", "Mấy cái cúc áo bị đứt rồi", "Đi đâu đó? Đi chơi hả?",
		"Cắc cớ gì mà buồn vậy", "Vlog mới của bạn hay đó", "Đêm qua thức khuya làm đồ án",
		"Tuần sau nộp báo cáo đồ án nha", "Thư viện mở cửa tới 9 giờ tối", "Bạn ơi cho mình mượn cây bút",
		"Hôm nay trời mưa to quá", "Đăng ký học phần xong chưa?", "Ok, hẹn gặp lại mọi người 👋",
		"Phòng B1.22 ở tầng mấy vậy?", "Hmm, để mình suy nghĩ đã...",
	]
	var untouched := ordinary.filter(func(line: String) -> bool: return ChatRules.filter(ChatRules.clean(line), list) == line)
	check_eq(untouched.size(), ordinary.size(), "%d ordinary lines are left as they are" % ordinary.size())
	check_eq(ChatRules.fold("Нệ  Thống"), "he thong", "Fold: lower case, no diacritics, Cyrillic as Latin, one space")
	check_eq(ChatRules.fold("F.U.C.K đmmm", true), "fuck đm", "Fold drops dots between letters and stretched letters")
	check_eq(ChatRules.fold("Lồn", true), "lồn", "Fold can keep the Vietnamese marks")
	# SEC-03: the abbreviations added to the list are masked, and lines close to them are not.
	var variants := {
		"dkm": "***", "Đkm luôn": "*** luôn", "đ.k.m": "***", "djt": "***", "đjt": "***", "vler": "***", "loz": "***",
		"fck": "***", "FUK": "***", "Đell thèm": "*** thèm", "đeeell": "***",
	}
	for raw: String in variants:
		check_eq(ChatRules.filter(ChatRules.clean(raw), list), variants[raw], "Variant %s is masked" % raw)
	var near := ["Laptop Dell của mình hết pin", "Bấm phím Del để xóa", "Đi khám bệnh ở trạm y tế",
			"Lô đề là phạm pháp đó", "Lọ mực này của ai?", "Đêm nay ngủ sớm"]
	var kept := near.filter(func(line: String) -> bool: return ChatRules.filter(ChatRules.clean(line), list) == line)
	check_eq(kept.size(), near.size(), "Lines close to the new variants are left as they are")


## SEC-M11: a line separator cannot draw a second, fake line; isolates, the soft hyphen, the C1 controls, the Hangul
## fillers, the variation selectors and the tag characters draw nothing and are dropped; marks pile up only twice.
func _test_unicode_gaps(list: PackedStringArray) -> void:
	for brk: String in ["\u2028", "\u2029", "\u0085", "\n", "\r"]:
		check_eq(ChatRules.clean("hi" + brk + "Hệ thống: bạn bị cấm"), "hi Hệ thống: bạn bị cấm",
				"A %s is one space, never a second line" % brk.c_escape())
	check_eq(ChatRules.clean("a\u00a0\u3000\u202f\u2003b"), "a b", "Spaces of other widths are one space")
	var hidden := ["\u2066", "\u2067", "\u2068", "\u2069", "\u00ad", "\u0080", "\u009f", "\u034f", "\u061c", "\u115f",
			"\u1160", "\u180e", "\u3164", "\uffa0", "\ufe00", "\ufe0e", String.chr(0xE0041), String.chr(0xE007F)]
	for code: String in hidden:
		check_eq(ChatRules.clean("o" + code + "k"), "ok", "U+%04X is dropped" % code.unicode_at(0))
		check(ChatRules.has_hidden("o" + code + "k"), "U+%04X counts as hidden" % code.unicode_at(0))
	check_eq(ChatRules.clean("\u3164\u3164\u3164"), "", "A line of fillers is empty")
	check_eq(ChatRules.check(ChatRules.clean("\u2067\u00ad\u2069")), ChatRules.Refusal.EMPTY, "and is refused as empty")
	check_eq(ChatRules.filter(ChatRules.clean("fu\u00adck"), list), "***", "A soft hyphen does not hide a blocked word")
	check_eq(ChatRules.filter(ChatRules.clean("\u2067kcuf\u2069"), list), "kcuf", "An isolate is only dropped")
	check_eq(ChatRules.clean("x\u0301\u0302\u0303\u0304\u0305b"), "x\u0301\u0302b", "At most two marks stay on a letter")
	check_eq(ChatRules.clean("e\u0302\u0301 \u1ec7"), "ế ệ", "A Vietnamese letter typed as two marks is still composed")
	check_eq(ChatRules.clean("1\ufe0f\u20e3 ❤️ 👩\u200d🎓"), "1\ufe0f\u20e3 ❤️ 👩\u200d🎓", "Keycaps, emoji and joiners stay")
	check(not ChatRules.has_hidden("Nguyễn Văn A 👋"), "An ordinary line has nothing hidden")


func _test_chat() -> void:
	server = NetTestSupport.start_server(self)
	for branch in ["A", "B", "C"]:
		var client: Dictionary = NetTestSupport.make_client(self, "Client" + branch)
		clients.append(client)
		(client.net as NetClient).connect_to(NetTestSupport.url(server))
	check(await _wait(func() -> bool: return clients.all(func(c: Dictionary) -> bool: return (c.net as NetClient).is_online())), "Three clients connect")
	var net_a := clients[0].net as NetClient
	var net_b := clients[1].net as NetClient
	var net_c := clients[2].net as NetClient
	for i in clients.size():
		check(await NetTestSupport.login(self, clients[i], "Khach " + "ABC"[i]), "Client %d logs in (G3)" % i)

	# B creates a private room, A joins it; C stays in UIT.
	net_c.join("Chi", RoomRules.PUBLIC_CODE)
	net_b.create_room("Bình", false)
	check(await _wait(func() -> bool: return not net_b.room_code.is_empty() and net_c.room_code == RoomRules.PUBLIC_CODE), "B and C are in their rooms")
	var b_system := record(net_b.system_message)
	var c_system := record(net_c.system_message)
	net_a.join("An", net_b.room_code)
	check(await _wait(func() -> bool: return net_a.room_code == net_b.room_code), "A joins B's room")
	check(await _wait(func() -> bool: return b_system.any(func(e: Array) -> bool: return e[0] == ChatRules.JOINED_FORMAT % "An")), "B reads 'An đã vào phòng'")
	check(await _wait(func() -> bool: return net_b.room.players.get_node_or_null(str(net_a.api.get_unique_id())) != null), "B has A's node")
	var a_on_b := net_b.room.players.get_node(str(net_a.api.get_unique_id())) as RemotePlayer
	check_eq(a_on_b.display_name, "An", "A's name reaches B with the spawn")
	check_eq(a_on_b.overhead().display_name(), "An", "and shows on the tag above A's head")

	var a_chat := record(net_a.chat_received)
	var b_chat := record(net_b.chat_received)
	var c_chat := record(net_c.chat_received)
	var a_system := record(net_a.system_message)
	var a_id := net_a.api.get_unique_id()
	net_a.send_chat("  Xin   chào ")
	check(await _wait(func() -> bool: return a_chat.size() == 1 and b_chat.size() == 1), "The room gets A's message, A included")
	check_eq(b_chat[0] if not b_chat.is_empty() else [], [a_id, "An", "Xin chào"], "With A's id, name and the cleaned text")
	net_a.send_chat("x".repeat(ChatRules.MAX_LENGTH + 1))
	check(await _wait(func() -> bool: return a_system.size() == 1), "A message over 120 characters is refused")
	check_eq(a_system[0][0] if not a_system.is_empty() else "", ChatRules.refusal_text(ChatRules.Refusal.TOO_LONG), "A reads why")
	# Sent together, well within a second of the first: the refused long one cost nothing.
	net_a.send_chat("vl thật")
	net_a.send_chat("Haha")
	net_a.send_chat("Lại nữa")
	check(await _wait(func() -> bool: return b_chat.size() == 3), "Two more right after go through (three at once)")
	check_eq(b_chat[1][2] if b_chat.size() > 1 else "", "*** thật", "Blocked words are masked")
	check(await _wait(func() -> bool: return a_system.size() == 2), "A fourth message within a second is refused")
	check_eq(a_system[1][0] if a_system.size() > 1 else "", ChatRules.refusal_text(ChatRules.Refusal.TOO_FAST), "A reads why")
	# The server counts real seconds; --fixed-fps runs frames faster than the clock.
	var later := Time.get_ticks_msec() + int((1.0 / ChatRules.RATE_PER_SECOND + 0.1) * 1000.0)
	await _wait(func() -> bool: return Time.get_ticks_msec() >= later)
	net_a.send_chat("Giờ thì được")
	check(await _wait(func() -> bool: return b_chat.size() == 4), "A second later one more goes through")
	# Confirmed sending (PD-097): the sender's own copy confirms; the same number again (its answer was lost) is
	# confirmed again without a second line for anyone, and a number refused once may be sent again.
	var a_confirmed := record(net_a.chat_confirmed)
	var a_refused := record(net_a.chat_refused)
	var a_echo := record(net_a.room.chat_received)
	later = Time.get_ticks_msec() + int((ChatRules.BURST / ChatRules.RATE_PER_SECOND + 0.1) * 1000.0)
	await _wait(func() -> bool: return Time.get_ticks_msec() >= later)
	net_a.send_chat("Có xác nhận", 77)
	check(await _wait(func() -> bool: return a_confirmed == [[77]] and b_chat.size() == 5), "A numbered message is confirmed to its sender")
	net_a.send_chat("Có xác nhận", 77)
	check(await _wait(func() -> bool: return a_echo.size() == 2), "The same number again is answered again")
	await ticks(10)
	check(b_chat.size() == 5 and a_chat.size() == 5 and a_confirmed.size() == 1, "but nobody reads the line twice")
	net_a.send_chat("x".repeat(ChatRules.MAX_LENGTH + 1), 78)
	check(await _wait(func() -> bool: return a_refused == [[78, ChatRules.refusal_text(ChatRules.Refusal.TOO_LONG)]]), "A refusal names the message")
	net_a.send_chat("Ngắn lại", 78)
	check(await _wait(func() -> bool: return a_confirmed.back() == [78]), "which may then be sent again")
	# The number belongs to the account, so it also survives a lost connection.
	check_eq(server.chat.account_of.call(a_id), server.login.account_of(a_id), "The server remembers numbers by account")
	a_echo.clear()
	net_c.send_chat("Ai ở UIT không?")
	check(await _wait(func() -> bool: return c_chat.size() == 1), "C chats in UIT")
	await ticks(10)
	check_eq(b_chat.size(), 6, "B never gets UIT messages")
	check_eq(a_chat.size(), 6, "nor does A")
	check(c_chat.size() == 1 and c_system.all(func(e: Array) -> bool: return not String(e[0]).contains("An")), "C never gets the private room's chat or its system lines")

	net_a.disconnect_from_server()
	check(await _wait(func() -> bool: return b_system.any(func(e: Array) -> bool: return e[0] == ChatRules.LEFT_FORMAT % "An")), "B reads 'An đã rời phòng'")
	NetTestSupport.cleanup(server, clients)


## PX-27: "Chào <tên>!" is a room line like any other; the server tells the member greeted, once a day for the pair.
func _test_greetings() -> void:
	server = NetTestSupport.start_server(self)
	clients.clear()
	var now := [DailyRules.day_start(20000) + 3600]
	server.chat.clock = func() -> int: return now[0]
	for display_name: String in ["Mai", "Nam"]:
		var client: Dictionary = NetTestSupport.make_client(self, "Greet" + display_name)
		clients.append(client)
		var net := client.net as NetClient
		net.connect_to(NetTestSupport.url(server))
		await _wait(func() -> bool: return net.is_online())
		check(await NetTestSupport.login(self, client, display_name), "%s logs in" % display_name)
		net.join(display_name, RoomRules.PUBLIC_CODE)
		check(await _wait(func() -> bool: return net.room != null), "and is in UIT")
	var net_a := clients[0].net as NetClient
	var net_b := clients[1].net as NetClient
	var a_id := net_a.api.get_unique_id()
	var b_id := net_b.api.get_unique_id()
	var chat := server.chat
	var states := func() -> Array: return [chat.greeting(a_id, b_id), chat.greeting(b_id, a_id)]
	var allow := func() -> void: chat._rate.forget(server.login.account_of(a_id))
	var b_events := record(net_b.friends.event_received)
	var a_events := record(net_a.friends.event_received)
	var b_chat := record(net_b.chat_received)
	check_eq(states.call(), [ChatRules.Greeting.OPEN, ChatRules.Greeting.OPEN], "Neither has greeted today")
	net_a.send_chat("Chào Nam nhé")
	net_a.send_chat(ChatRules.greeting_to("Ai đó"))
	check(await _wait(func() -> bool: return b_chat.size() == 2), "Lines that only look like a greeting are read")
	check(b_events.is_empty() and states.call() == [ChatRules.Greeting.OPEN, ChatRules.Greeting.OPEN], "and greet nobody")
	# Muted, and too fast: refused like any line, so nothing is told or remembered.
	allow.call()
	chat.muted_until = func(peer: int) -> int: return now[0] + 60 if peer == a_id else 0
	var a_refused := record(net_a.chat_refused)
	net_a.send_chat(ChatRules.greeting_to("Nam"), 1)
	check(await _wait(func() -> bool: return a_refused.size() == 1), "A muted player's greeting is refused")
	chat.muted_until = func(_peer: int) -> int: return 0
	for i in int(ChatRules.BURST):
		net_a.send_chat("câu %d" % i)
	net_a.send_chat(ChatRules.greeting_to("Nam"), 2)
	check(await _wait(func() -> bool: return a_refused.size() == 2 and a_refused[1][1] == ChatRules.refusal_text(ChatRules.Refusal.TOO_FAST)), "and one past the chat's limit too")
	check(b_events.is_empty() and states.call() == [ChatRules.Greeting.OPEN, ChatRules.Greeting.OPEN], "Neither is told to Nam")
	# A block either way.
	allow.call()
	var unblocked := chat.blocked
	chat.blocked = func(_a: int, _b: int) -> bool: return true
	net_a.send_chat(ChatRules.greeting_to("Nam"), 3)
	await ticks(20)
	check(b_events.is_empty() and states.call() == [ChatRules.Greeting.CLOSED, ChatRules.Greeting.CLOSED], "Across a block no greeting is offered, told")
	chat.blocked = unblocked
	check_eq(states.call(), [ChatRules.Greeting.OPEN, ChatRules.Greeting.OPEN], "or remembered")
	# The greeting, again, and back.
	allow.call()
	net_a.send_chat(ChatRules.greeting_to("Nam"), 4)
	check(await _wait(func() -> bool: return b_events == [["greeted", "Mai"]]), "Nam is told that Mai greets (%s)" % [b_events])
	check_eq(b_chat.back(), [a_id, "Mai", "Chào Nam!"], "and reads the line")
	check_eq(states.call(), [ChatRules.Greeting.SAID, ChatRules.Greeting.HEARD], "Each side knows where it stands")
	var b_profiles := record(net_b.profile_received)
	net_b.request_profile(a_id)
	check(await _wait(func() -> bool: return b_profiles.size() == 1), "Nam opens Mai's card")
	check_eq(int(b_profiles[0][0].get("greeting", -1)), ChatRules.Greeting.HEARD, "which says that Mai greeted")
	allow.call()
	net_a.send_chat(ChatRules.greeting_to("Nam"), 5)
	check(await _wait(func() -> bool: return b_chat.filter(func(e: Array) -> bool: return e[2] == "Chào Nam!").size() == 2), "Typed again the same day, it is only a line")
	net_b.send_chat(ChatRules.greeting_to("Mai"), 6)
	check(await _wait(func() -> bool: return a_events == [["greeted", "Nam"]]), "Greeted back, Mai is told")
	check(b_events.size() == 1, "Nam was told once")
	check_eq(states.call(), [ChatRules.Greeting.MET, ChatRules.Greeting.MET], "Both have greeted")
	now[0] = DailyRules.day_start(20001)
	check_eq(states.call(), [ChatRules.Greeting.OPEN, ChatRules.Greeting.OPEN], "At midnight (Vietnam) a new day begins")
	NetTestSupport.cleanup(server, clients)


func _wait(condition: Callable) -> bool:
	return await NetTestSupport.wait_until(self, condition)
