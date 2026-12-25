extends SceneTreeTest
## godot --headless --path game --script res://tests/fuzz_rules_test.gd
## Random inputs for the parsers, rules, score games and match state machines outside the live server. Each target runs a
## fixed number of seeded cases and is one check: no case may end in a script error or break the target's invariant.
## The objects of a case must be free again after it. A failure prints its target, seed, case number and input. More cases,
## another seed or some targets only:
##   … --script res://tests/fuzz_rules_test.gd -- --fuzz-rounds=50 --fuzz-seed=7 --fuzz-only=piano

const MAX_REPORTS := 12
const CATALOG: AvatarCatalog = preload("res://data/avatar/avatar_catalog.tres")
const QUEST: QuestDefinition = preload("res://data/quests/quest_orientation_day.tres")
const SONG := "song_ode_to_joy_v2"

var _gen := FuzzGen.new()
var _watcher := FuzzGen.Watcher.new()
var _scale := 1.0
var _seed := 1
var _only := ""
var _digits := RegEx.create_from_string("[0-9]+")
var _cases := 0
var _words := ChatRules.load_words()
var _settings_path := OS.get_user_data_dir().path_join("fuzz_settings_%d.cfg" % OS.get_process_id())
var _song_text := FileAccess.get_file_as_string("res://data/minigames/piano/songs/%s.json" % SONG)


func run_tests() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--fuzz-rounds="):
			_scale = float(argument.get_slice("=", 1))
		elif argument.begins_with("--fuzz-seed="):
			_seed = int(argument.get_slice("=", 1))
		elif argument.begins_with("--fuzz-only="):
			_only = argument.get_slice("=", 1)
	for refused: String in ["CryptoCore::b64_decode", "Condition \"ret.is_empty()\" is true"]:
		allow_error(refused, "Marshalls reports base64 it cannot read, and encoding nothing; which cases hit it follows the seed")
	allow_error("(ustring.cpp:2281, from net_config.gd:", "a --port with too many digits: the operator's own argument, and the default port is used")
	allow_error("(ustring.cpp:2281, from admin_rules.gd:", "a number of 20 digits in the text of a challenge: only the admin writes it, and the warning stays right")
	OS.add_logger(_watcher)
	_text_targets()
	_request_targets()
	_json_targets()
	_score_targets()
	_client_targets()
	_match_targets()
	OS.remove_logger(_watcher)
	if FileAccess.file_exists(_settings_path):
		DirAccess.remove_absolute(_settings_path)
	if not _only.is_empty():
		check(_cases > 0, "--fuzz-only=%s matches a target" % _only)
	print("fuzz: %d cases, seed %d" % [_cases, _seed])


## Runs `body` (FuzzGen → "" or what went wrong) `rounds` times; one check.
func _target(name: String, rounds: int, body: Callable) -> void:
	if not _only.is_empty() and not name.contains(_only):
		return
	var found := {}
	var count := maxi(roundi(rounds * _scale), 1)
	var began := Time.get_ticks_msec()
	var objects := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	for index in count:
		_gen.restart(hash([name, _seed, index]))
		_watcher.errors.clear()
		var problem: Variant = body.call(_gen)
		var problems := Array(_watcher.errors)
		if problem is String and not problem.is_empty():
			problems.append(problem)
		for each: String in problems:
			var kind := _digits.sub(each.get_slice(" [", 0), "0", true)
			if not found.has(kind) and found.size() < MAX_REPORTS:
				print("fuzz %s, seed %d, case %d: %s\n    input: %s" % [name, _seed, index, each, var_to_str(_gen.input).left(1200)])
			found[kind] = int(found.get(kind, 0)) + 1
	_cases += count
	var left := int(Performance.get_monitor(Performance.OBJECT_COUNT)) - objects
	if left >= count:
		print("fuzz %s: %d objects are never freed" % [name, left])
		found["leak"] = left
	if _scale != 1.0:
		print("fuzz %s: %d cases, %d ms, %d kinds of failure, %d objects left" % [name, count, Time.get_ticks_msec() - began, found.size(), left])
	check(found.is_empty(), "%s: %d cases hold (%d kinds of failure, printed above)" % [name, count, found.size()])


# --- text and numbers ---

func _text_targets() -> void:
	_target("chat text", 400, func(gen: FuzzGen) -> String:
		var text := gen.text(60)
		var limit := gen.rng.randi_range(-2, 40)
		gen.input = [text, limit]
		var clean := ChatRules.clean(text)
		var cut := ChatRules.fit(clean, limit)
		ChatRules.fold(text, gen.chance(0.5), gen.chance(0.5))
		ChatRules.check(text)
		ChatRules.is_presence_line(text)
		if ChatRules.clean(clean) != clean:
			return "cleaning twice changes the text [%s]" % clean
		if ChatRules.has_hidden(clean) and not ChatRules.has_hidden(text):
			return "cleaning brings in a hidden character"
		if cut.length() > maxi(limit, 0) or not clean.begins_with(cut):
			return "fit() is too long or not the start"
		var word: String = gen.pick(_words)
		var masked := ChatRules.filter(clean + " " + word, _words)
		return "a blocked word comes through [%s]" % word if (" " + masked + " ").contains(" " + word + " ") else "")
	_target("room rules", 500, func(gen: FuzzGen) -> String:
		var text := gen.text(20)
		gen.input = text
		var code := RoomRules.filter_code(text)
		var name := RoomRules.clean_name(text)
		RoomRules.is_allowed_name(text, _words)
		RoomRules.is_taken(text, PackedStringArray([gen.text(8), text]))
		RoomRules.name_refusal_text(text)
		RoomRules.check_join(text, gen.chance(0.5), gen.whole())
		if code.length() == 6 and not RoomRules.is_private_code(code):
			return "a full filtered code is no private code [%s]" % code
		if RoomRules.is_private_code(text) and RoomRules.is_public(text):
			return "a code is private and public"
		var shared := RoomRules.public_number(text)
		if shared > 0 and RoomRules.public_code(shared) != text:
			return "a shared room has two codes"
		return "a valid name is changed again" if RoomRules.is_valid_name(text) and RoomRules.clean_name(name) != name else "")
	_target("login rules", 300, func(gen: FuzzGen) -> String:
		var claims := {"name": gen.text(40), "family_name": gen.text(20), "given_name": gen.text(20), "email": gen.text(12) + "@gm.uit.edu.vn"}
		if gen.chance(0.5):
			claims.erase(gen.pick(claims.keys()))
		gen.input = claims
		var name := LoginRules.name_from_claims(claims)
		LoginRules.default_name(gen.text(60), gen.text(20), gen.text(20))
		var mssv := LoginRules.mssv_from_email(gen.damaged("23520001@gm.uit.edu.vn"))
		LoginRules.cohort(mssv, gen.damaged("2026-12-25 10:00:00"))
		LoginRules.is_guest_mssv(gen.text(10))
		if not mssv.is_empty() and not mssv.is_valid_int():
			return "a student number is no number"
		return "the first name offered is not allowed as a name [%s]" % name if not name.is_empty() and not RoomRules.is_valid_name(name) else "")
	_target("meeting places", 200, func(gen: FuzzGen) -> String:
		var spot: String = gen.pick(MeetRules.SPOTS.keys()) if gen.chance(0.5) else gen.text(12)
		var level := gen.text(12)
		gen.input = [spot, level]
		MeetRules.spot_of(spot)
		MeetRules.level_of(spot)
		MeetRules.label(spot)
		var known := MeetRules.is_spot(spot)
		return "" if MeetRules.invite_text(gen.text(16), spot, level).is_empty() != known \
				and MeetRules.place_text(spot, gen.text(16), level).is_empty() != known else "an unknown place has a text")
	_target("movement", 500, func(gen: FuzzGen) -> String:
		var from := Vector2(gen.rng.randf_range(0, 3000), gen.rng.randf_range(0, 3000))
		var to := gen.point()
		var budget := gen.rng.randf_range(0.0, NetMovementRules.MAX_BUDGET)
		gen.input = [from, to, budget]
		if NetMovementRules.is_valid(to) != to.is_finite():
			return "is_valid() takes an endless position"
		if not to.is_finite():
			return ""
		var filled := NetMovementRules.refill(budget, gen.number())
		if is_nan(filled) or filled > NetMovementRules.MAX_BUDGET:
			return "the budget is over its limit"
		var at := NetMovementRules.reach(from, to, budget)
		if not at.is_finite() or from.distance_to(at) > budget + 0.01:
			return "a move goes further than its budget"
		var first := NetMovementRules.place(to, PackedVector2Array([from, Vector2.ZERO]), budget)
		if not first.is_finite() or minf(first.distance_to(from), first.length()) > budget + 0.01:
			return "a first position is too far from every entry"
		return "" if NetMovementRules.CAMPUS_AREA.grow(0.01).has_point(NetMovementRules.clamp_to_campus(to)) else "the clamp leaves the campus")
	_target("position stamps", 200, func(gen: FuzzGen) -> String:
		var stamp := PositionStamp.new()
		var now := gen.rng.randf_range(0.0, 1e6)
		var last := -INF
		var sent: Array = []
		gen.input = sent
		for index in 30:
			now += gen.rng.randf_range(0.0, 0.3)
			var at := gen.number() if gen.chance(0.2) else now + gen.rng.randf_range(-1.0, 1.0)
			sent.append([at, now])
			var given := stamp.take(at, now)
			if not is_finite(given) or given < last or given > now + PositionStamp.MAX_SKEW + 0.001:
				return "a stamp goes back or too far ahead"
			last = given
		return "")
	_target("piano letters and duets", 200, func(gen: FuzzGen) -> String:
		var notes := gen.ints(70)
		var key := gen.damaged(SONG + ":easy", 2)
		gen.input = [notes, key]
		PianoLetter.age_text(gen.whole())
		var chart := PianoDuet.chart_of(key)
		if chart != null and String(chart.song_id) != key.get_slice(":", 0):
			return "a duet opens another song"
		return "" if not PianoLetter.is_valid(notes) or notes.size() <= PianoLetter.MAX_NOTES * 2 else "a letter is too long")
	_target("options and links", 300, func(gen: FuzzGen) -> String:
		var args := PackedStringArray()
		for index in gen.below(4):
			args.append(gen.damaged(gen.pick(["--port=9080", "--port", "--server=ws://127.0.0.1:9999", "--http-port=1", "--admin-port=70000"]), 2))
		var fragment := gen.damaged(gen.pick(["#match=ABC234", "#room=ABC234"]), 2)
		gen.input = [args, fragment]
		NetConfig.pick_url(args, gen.damaged("?server=wss://example.test/ws"), gen.text(20))
		NetConfig.resolve_same_origin(gen.damaged(NetConfig.SAME_ORIGIN_PATH), gen.pick(["https:", "http:", ""]), gen.text(12))
		NetConfig.admin_config({"ADMIN_TOKEN": gen.text(40)}, args, gen.chance(0.5))
		var port := NetConfig.pick_port(args)
		if port < 0 or port > 65535:
			return "a port is out of range [%d]" % port
		for kind: String in [WebShare.MATCH, WebShare.ROOM]:
			var code := WebShare.code_from(fragment, kind)
			if not code.is_empty() and WebShare.link("https://example.test/", kind, code) != "https://example.test/" + kind + code:
				return "a link's code gives no link"
		return "")


# --- requests and tokens ---

func _request_targets() -> void:
	const HEAD := "GET %s HTTP/1.1\r\nHost: example.test\r\nX-Real-IP: 10.0.0.1\r\nCookie: a=b; c=d\r\nOrigin: https://example.test"
	const FORM := "POST %s HTTP/1.1\r\nHost: example.test\r\nContent-Type: application/x-www-form-urlencoded\r\nContent-Length: 12"
	const JSON_HEAD := "POST %s HTTP/1.1\r\nContent-Type: application/json\r\nAuthorization: Bearer x\r\nContent-Length: 12"
	_target("callback requests", 500, func(gen: FuzzGen) -> String:
		var path: String = gen.pick([HttpCallbackServer.CALLBACK_PATH + "?code=a%20b&state=x", HttpCallbackServer.START_PATH + "?t=abc", HttpCallbackServer.HEALTH_PATH])
		var head: String = gen.damaged(gen.pick([HEAD, FORM]).replace("%s", path if gen.chance(0.7) else HttpCallbackServer.START_PATH))
		gen.input = head
		var request := HttpCallbackServer.parse_request(head, "127.0.0.1")
		if request.status not in [200, 400, 405] or request.content_length < 0 or request.content_length > HttpCallbackServer.MAX_BODY:
			return "a status or a length out of range"
		var body := gen.damaged("t=a%C3%A9b", 3).to_utf8_buffer()
		for index in gen.below(3):
			body.append(gen.below(256))
		var form := HttpCallbackServer.with_body(request, body)
		return "" if form.status in [200, 400, 405] else "a form's status out of range")
	_target("query strings", 500, func(gen: FuzzGen) -> String:
		var query := gen.damaged("code=a%20b+c&state=%C4%91&iss=https%3A%2F%2Fdiscord.com")
		gen.input = query
		var pairs: Variant = HttpCallbackServer.parse_query(query)
		if pairs is Dictionary:
			for key: Variant in pairs:
				if key not in HttpCallbackServer.QUERY_KEYS or not pairs[key] is String or pairs[key].length() > 512:
					return "a parameter that is not one of the known"
		var plain := gen.text(20).replace("\uFEFF", "")  # the engine takes a byte order mark off
		return "" if HttpCallbackServer.decode(plain.uri_encode()) == plain else "decode() does not undo the encoding [%s]" % plain)
	_target("admin requests", 400, func(gen: FuzzGen) -> String:
		var head := gen.damaged(JSON_HEAD.replace("%s", AdminHttpServer.PREFIX + "content"))
		gen.input = head
		var request := AdminHttpServer.parse_head(head)
		return "" if request.status in [200, 400, 404, 405, 413, 415] and request.content_length >= 0 \
				and request.content_length <= AdminHttpServer.MAX_BODY else "a status or a length out of range")
	var token := ".".join(PackedStringArray([_part({"alg": "RS256", "kid": "k1", "typ": "JWT"}), _part({"iss": "https://accounts.google.com", "aud": "app",
			"exp": 9e9, "iat": 1.0, "sub": "1", "email": "23520001@gm.uit.edu.vn", "email_verified": true, "hd": "gm.uit.edu.vn", "nonce": "n"}), "c2ln"]))
	var crypto := Crypto.new()
	var keys := {"k1": crypto.generate_rsa(1024)}
	_target("google tokens", 30, func(gen: FuzzGen) -> String:
		var given := token
		if gen.chance(0.5):  # other values under a proper encoding, else the text itself is damaged
			given = _part(gen.mutated({"alg": "RS256", "kid": "k1"})) + "." + token.get_slice(".", 1) + "." + GoogleIdToken.base64url_encode(gen.text(20).to_utf8_buffer())
		else:
			given = token.get_slice(".", 0) + "." + gen.damaged(token.get_slice(".", 1), 2).uri_encode() + gen.pick(["", ".", ".."]) + gen.text(8).uri_encode()
		gen.input = given
		GoogleIdToken.key_id(given)
		var result := GoogleIdToken.verify(given, keys, "app", 2.0, "n")
		if result.get("ok", false):
			return "a token with no good signature is taken"
		var bytes := PackedByteArray()
		for index in gen.below(12):
			bytes.append(gen.below(256))
		return "" if GoogleIdToken.base64url_decode(GoogleIdToken.base64url_encode(bytes)) == bytes else "base64url loses bytes")
	_target("discord answers", 300, func(gen: FuzzGen) -> String:
		var body := gen.json_text({"id": "80351110224678912", "username": "nelly", "global_name": "Nelly", "retry_after": 1.5}, 3, 0.2)
		gen.input = body
		var profile := DiscordOAuth.profile_of(body)
		if profile.refusal == DiscordRules.Refusal.NONE and (not DiscordRules.is_user_id(profile.id) or str(profile.username).length() > 32):
			return "a profile that is none is taken"
		DiscordOAuth._has_scopes(gen.mutated({"access_token": "a", "scope": "identify role_connections.write"}), "identify")
		DiscordOAuth.refusal_of({"result": gen.below(14), "code": gen.pick([0, 200, 400, 403, 429, 500])}, gen.chance(0.5))
		var wait := DiscordOAuth.retry_after({"code": 429, "body": body})
		if is_nan(wait):
			return "a wait is no number"
		var line := DiscordFeedRules.plain(gen.text(20))
		DiscordFeedRules.is_webhook_url(gen.text(30))
		return "a mention goes out" if line.replace("\\@", "").contains("@") else "")


func _part(data: Variant) -> String:
	return GoogleIdToken.base64url_encode(JSON.stringify(data).to_utf8_buffer())


# --- JSON data ---

func _json_targets() -> void:
	_target("character looks", 500, func(gen: FuzzGen) -> String:
		var look := AvatarLook.random(CATALOG, gen.rng)
		look.lanyard = gen.chance(0.5)
		var text := gen.json_text(JSON.parse_string(look.to_json()), 3, 0.1)
		gen.input = text
		var strict := AvatarLook.from_json(text, CATALOG, true)
		if strict != null:
			for kind in AvatarCatalog.KINDS:
				var id := strict.get_id(kind)
				if CATALOG.find(kind, id) == null and not (id.is_empty() and AvatarCatalog.OPTIONAL_KINDS.has(kind)):
					return "a strict look wears what does not exist [%s]" % id
		var drawn := AvatarLook.from_json(text, CATALOG)
		return "" if drawn != null and drawn.equals(AvatarLook.from_json(drawn.to_json(), CATALOG)) else "a look changes when it is saved")
	var short_song: Dictionary = JSON.parse_string(_song_text)
	for difficulty: String in short_song.difficulties:
		for part: String in ["notes", "backing"]:
			short_song.difficulties[difficulty][part] = short_song.difficulties[difficulty][part].slice(0, 6)
	short_song.lengths = short_song.difficulties.easy.notes.map(func(note: Array) -> Array: return [note[0], note[2], 300])  # the kept song has none
	_target("piano songs", 500, func(gen: FuzzGen) -> String:
		var text := gen.json_text(short_song, 3, 0.1)
		gen.input = text
		var chart := PianoChart.parse(text)
		if chart == null:
			return ""
		for difficulty in PianoChart.DIFFICULTIES:
			var last := 0
			chart.backing(difficulty)
			for note in chart.notes(difficulty):
				if note.x < last or note.x > chart.duration_ms or note.y < 0 or note.y >= PianoChart.LANES:
					return "a song's note is out of order or range"
				last = note.x
		return "" if chart.beat_ms > 0 and chart.duration_ms > 0 else "a song has no length")
	var lesson: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(QuestionBank.DIR + "ai.json"))
	lesson.questions = lesson.questions.slice(0, 4)
	lesson.questions[0].hidden = true
	var clip := {"kind": "binary_search", "numbers": [3, 8, 12, 19, 25, 31, 40], "target": 31}
	lesson.questions[1].merge({"kind": "clip", "clip": clip, "choices": ["Bên phải", "Bên trái", "A", "B"], "answer": 0}, true)
	check_eq(QuestionBank.parse(JSON.stringify(lesson), &"ai").size(), 3, "The questions the fuzzer starts from are good")
	_target("questions", 600, func(gen: FuzzGen) -> String:
		var data: Dictionary = lesson.duplicate(true)
		data.questions = data.questions.slice(0, 1 + gen.below(4))
		var text := gen.json_text(data, 3, 0.1)
		gen.input = text
		for question in QuestionBank.parse(text, &"ai"):
			if question.choices.size() != 4 or question.answer < 0 or question.answer > 3 or question.difficulty < 1 or question.difficulty > 15:
				return "a question breaks its own rules"
			question.shuffled(gen.rng)
		return "")
	_target("projector clips", 400, func(gen: FuzzGen) -> String:
		var data: Variant = gen.mutated(clip)
		gen.input = data
		if not ProjectorClip.is_valid(data):
			return ""
		ProjectorClip.answer(data)
		for beat: int in [1, 2]:
			var frame := ProjectorClip.frame(data, beat, gen.rng.randi_range(0, ProjectorClip.length_ms(data, beat) + 2000))
			if not is_finite(frame.at) or frame.low > frame.high or frame.shown > data.numbers.size():
				return "a frame is out of the row"
		return "")
	_target("admin content", 400, func(gen: FuzzGen) -> String:
		var pool: Array = []
		for index in 3:
			var row: Variant = gen.mutated({"id": "d%d" % index, "text": "Ném vào 5 quả", "game": gen.pick(AdminRules.METRICS.keys()), "metric": "rounds",
					"target": 2, "total": true, "min_accuracy": 0, "reward": 2, "enabled": true})
			if row is Dictionary:
				row.merge({"id": "", "min_accuracy": 0})  # ServerContent.merged_rows gives every row both
			pool.append(row)
		var question: Variant = gen.mutated(lesson.questions[2])
		gen.input = [pool, question]
		if question is Dictionary:
			AdminRules.question_errors(question)
		JSON.stringify(AdminRules.tidy(pool))
		AdminRules.line(gen.json_value(), 20)
		if AdminRules.pool_errors(pool).is_empty():
			for row: Dictionary in pool:
				AdminRules.challenge_warnings(row)
			AdminRules.challenges(pool)
		return "")
	_target("maintenance notice", 300, func(gen: FuzzGen) -> String:
		var text := gen.json_text({"at": 5000, "text": "Bảo trì"})
		gen.input = text
		var notice := ServerMaintenance.parse(text, 1000)
		return "" if notice.is_empty() or (notice.at > 1000 and notice.text is String) else "a notice from the past")
	_target("measuring", 300, func(gen: FuzzGen) -> String:
		var measure := ServerMeasure.new("unused")
		measure.opened(5)
		var text := gen.json_text({"load": 1200, "link": "room", "fps": 60, "ping": 30, "ping95": 80}, 4, 0.1)
		gen.input = text
		measure.report(5, NetLobby.MEASURE, text)
		var line: Dictionary = measure._visits[5].line
		for key: String in ["load", "fps", "ping", "ping95"]:
			if line.has(key) and (not line[key] is int or line[key] < 0):
				return "a measure below 0 [%s]" % key
		return "")
	var saved := GameState.new()
	saved.items.append(GameState.STUDENT_CARD)
	saved.set_flag(&"map_unlocked")
	saved.mark_visited(&"loc_library")
	saved.quest_status[QUEST.quest_id] = GameState.QuestStatus.ACTIVE
	saved.quest_step[QUEST.quest_id] = 2
	var progress: Dictionary = JSON.parse_string(saved.to_progress_json())
	_target("saved progress", 400, func(gen: FuzzGen) -> String:
		var text := gen.json_text(progress)
		gen.input = text
		var state := GameState.new()
		state.apply_progress_json(text)
		var items: Array[ItemDefinition] = []
		var tracker := QuestTracker.new(state, [QUEST] as Array[QuestDefinition], InventorySystem.new(state, items))
		tracker.active_objective()
		for index in 4:
			tracker.record_event(gen.pick([&"talk", &"visit", &"interact"]), gen.pick([&"npc_librarian", &"loc_library", &"x"]))
			tracker.active_objective()
		tracker.dialogue_for(&"npc_librarian")
		for id in state.quest_status:
			if state.status_of(id) < 0 or state.status_of(id) > GameState.QuestStatus.COMPLETED or state.step_of(id) < 0:
				return "a quest's step or status is out of range"
			if state.step_of(id) > 1 << 53:
				return ""  # JSON does not hold such a number exactly
		var again := GameState.new()
		again.apply_progress_json(state.to_progress_json())
		return "" if again.to_progress_json() == state.to_progress_json() else "progress changes when it is saved")


# --- score games ---

func _score_targets() -> void:
	var npc := {"score": [11, 5], "my_team": 0, "winner": 0, "difficulty": "normal", "seconds": 60, "stats": {"shots": 12, "makes": 5},
			"opponent_stats": {"shots": 9}}
	for game: ScoreGame in [NpcMatchScoreGame.basketball(), NpcMatchScoreGame.football(), BadmintonScoreGame.new(), PoolScoreGame.new(), PingpongScoreGame.new()]:
		var valid := npc.duplicate(true)
		if game is PoolScoreGame:
			valid.score = [8, 5]
		_score_target(game, "normal", valid, 300)
	var shootout := ShootoutScoreGame.new()
	shootout.log_line = func(_line: String) -> void: pass
	var throws := ShootoutThrows.round_of(shootout.params, [ShootoutRules.Grade.SWISH, ShootoutRules.Grade.MISS, ShootoutRules.Grade.RIM_IN])
	_score_target(shootout, "", {"mode": "arcade", "makes": 2, "attempts": 3, "points": 5, "best_streak": 1, "bonus_points": 0, "clean_makes": 1,
			"perfect_makes": 0, "throws": throws}, 200)
	var piano := PianoScoreGame.new()
	var chart := PianoChart.load_song(SONG)
	var total := chart.note_count(&"easy")
	_score_target(piano, SONG + ":easy", {"total": total, "perfect": total, "good": 0, "miss": 0, "stray": 0, "max_combo": total,
			"score": PianoRules.best_score(total, 0, piano.params), "accuracy": 100.0}, 300)


## What ServerScores does with a finished round: the summary's JSON text, then the game's own checks in their order.
func _score_target(game: ScoreGame, variant: String, valid: Dictionary, rounds: int) -> void:
	_target("%s summaries" % game.game_id(), rounds, func(gen: FuzzGen) -> String:
		var summary: Variant = gen.mutated(valid, 0 if gen.chance(0.05) else 3, gen.chance(0.5))
		gen.input = summary
		if not game.is_possible(summary, variant):
			return ""
		var notes := PackedInt32Array()
		if game is PianoScoreGame:
			for note in PianoChart.load_song(SONG).notes(&"easy"):
				notes.append_array([note.x + gen.rng.randi_range(-100, 100), note.z])
			notes.append_array(gen.ints(5))
			PianoScoreGame.notes_on_time(notes, gen.below(100))
		var played := {"seconds": gen.rng.randi_range(0, 200), "notes": notes}
		if not game.fits_play(summary, variant, played):
			return ""
		var kept := game.recount(summary, variant, played)
		if kept.is_empty():
			return ""
		var accuracy := game.accuracy(kept)
		if game.score(kept) < 0 or not is_finite(accuracy) or accuracy < 0.0 or accuracy > 100.0:
			return "a score or an accuracy out of range"
		game.rewards(kept)
		var detail := JSON.stringify(game.detail(kept))
		return "" if not detail.contains(":null") and not detail.contains("e99999") else "a detail that is no number [%s]" % detail)


# --- this device ---

func _client_targets() -> void:
	_target("saved settings", 60, func(gen: FuzzGen) -> String:
		var values: Array = [true, 5, -1, 0.5, "x", "", [], {}, [1, [2]], {"a": 1}, Vector2.ONE, null, PackedStringArray(["a"]), &"on"]
		var file := ConfigFile.new()
		for place: Array in [[SettingsPage.SECTION, SettingsPage.TIPS], [SettingsPage.SECTION, SettingsPage.NET_STATS], [SettingsPage.SECTION, SettingsPage.VIBRATION],
				[SettingsPage.SECTION, SettingsPage.CHAT_LARGE], [SettingsPage.SECTION, SettingsPage.FOOTBALL_REDUCED], [TouchSettings.SECTION, TouchSettings.KEY],
				["football", MatchEntry.LEVEL_KEY], ["football", MatchEntry.DRILLED_KEY], ["football", MatchEntry.MARKS_KEY % "easy"], ["piano", "offset_ms"],
				["player", "display_name"]]:
			file.set_value(place[0], place[1], gen.pick(values))
		for bus: StringName in SettingsPage.BUSES:
			file.set_value(SettingsPage.SECTION, SettingsPage.BUSES[bus], gen.pick(values))
		file.save(_settings_path)
		gen.input = file.encode_to_text()
		var local := LocalSettings.new(_settings_path)
		local.display_name()
		TouchSettings.mode_of(local)
		SettingsPage.shows_tips(local)
		SettingsPage.shows_net_stats(local)
		SettingsPage.vibrates(local)
		SettingsPage.apply_saved(local)
		MatchEntry.is_new_to_drill(local, "football")
		MatchEntry.marks(local, "football", &"easy")
		var feel := GameFeel.new()
		feel.follow(local)
		root.add_child(feel)
		feel.free()
		if Array(local.value("football", MatchEntry.DRILLED_KEY, [])).size() < 0 or not local.value("football", MatchEntry.DRILLED_KEY, {}) is Dictionary:
			return "a setting of another kind comes back"
		return "" if MatchEntry.last_level(local, "football") in MatchEntry.LEVELS and local.piano_offset_ms() is int else "a level that does not exist")
	var memory_file := {"talks": {"npc_librarian": 1000}, "heard": {"npc_librarian": [1, 2, 3]},
			"match": {"game": "football", "result": "won", "close": true, "opponent": "Nam", "at": 1000}}
	_target("what a character remembers", 80, func(gen: FuzzGen) -> String:
		var local := LocalSettings.new(_settings_path)
		var kept: Variant = gen.mutated(memory_file)
		gen.input = kept
		local.set_value(NpcMemory.SECTION, NpcMemory.KEY_FORMAT % "23520001".sha256_text().left(16), kept)
		var memory := NpcMemory.new()
		memory.settings = local
		memory.clock = func() -> int: return 1500
		memory.use_account("23520001")
		memory.facts_for(&"npc_librarian")
		var keys: Array[int] = [1, 5]
		if memory.pick(&"npc_librarian", keys) not in [0, 1]:
			return "no line to say"
		memory.note_talk(&"npc_librarian", keys)
		memory.note_match(&"football", {"my_team": gen.below(2), "winner": gen.below(3) - 1, "score": [gen.below(5), gen.below(5)], "mode": gen.text(8)})
		memory.facts_for(&"npc_librarian")
		return "")
	var client := NetClient.new()
	for handler: String in ["_on_round_result", "_on_daily", "_on_profile", "_on_discord_status", "_on_drl", "_on_board"]:
		_target("client%s" % handler, 60, func(gen: FuzzGen) -> String:
			var text := gen.json_text({"game": "piano", "score": 5, "best": [1, 2], "week": {"rank": 1}}, 4)
			if gen.chance(0.3):
				text = JSON.stringify(gen.json_value())
			gen.input = text
			client.call(handler, text)
			return "")
	client.free()
	# The server's own payloads: fields may be missing or new (another version of the server), not of another kind.
	_target("payloads of another version", 300, func(gen: FuzzGen) -> String:
		var board: Dictionary = gen.mutated({"best": 5, "rival": {"name": "Lan", "score": 9}}, 2, false)
		var status: Dictionary = gen.mutated({"enabled": true, "linked": true, "roles": true, "username": "a", "display_name": "b", "visible": true,
				"event": "linked", "op": 3, "refusal": 0, "pending": false}, 3, false)
		var drl: Dictionary = gen.mutated({"awards": {"daily": 1}, "daily_rewards": [2, 2, 3], "daily_left": 4, "card_stamps": 1, "minigame_today": 3}, 3, false)
		gen.input = [board, status, drl]
		BoardRival.text(board)
		DrlTable.rows(drl)
		var link := DiscordLinkState.new()
		link.state = gen.below(DiscordLinkState.State.size()) as DiscordLinkState.State
		link.op = gen.below(4)
		link.on_status(status)
		link.press(DiscordLinkState.ACTION_CONNECT)
		link.on_status(status)
		link.profile_view()
		link.view()
		return "")


# --- match state machines ---

func _match_targets() -> void:
	_target("basketball matches", 10, FuzzMatches.basketball)
	_target("badminton matches", 10, FuzzMatches.badminton)
	_target("football matches", 14, FuzzMatches.football)
	_target("pool games", 10, FuzzMatches.pool)
	_target("table tennis matches", 10, FuzzMatches.pingpong)
	var bank := QuestionBank.load_bank([&"practice"])
	_target("class sessions", 60, FuzzMatches.lesson.bind(bank))
	var lobbies := FuzzMatches.Lobbies.new()
	root.add_child(lobbies)
	_target("match lobbies", 25, lobbies.run)
	check(lobbies.team_starts > 0, "match lobbies: five-a-side matches start too")
	lobbies.free()
