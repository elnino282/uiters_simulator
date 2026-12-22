extends SceneTreeTest
## godot --headless --path game --script res://tests/piano_core_test.gd
## G7, PD-051: the piano core without nodes. PianoChart reads the beatmaps and refuses bad text; PianoJudge
## grades presses by song time (Perfect, Good, Miss by time, nearest note of the lane, stray presses, too early or too late), keeps the
## combo and the score; PianoRules gives letters, the score bounds and the server's summary check, with the notes a
## play sent (SEC-02: matched_notes, PianoScoreGame.fits_play); PianoClock follows
## the monotonic clock, pauses, and is steered by the audio clock. PianoLibrary finds and orders the songs of the list and
## keeps the favourites and the letters.

const PARAMS: PianoParams = preload("res://data/minigames/piano/piano.tres")


func run_tests() -> void:
	_test_charts()
	_test_bad_charts()
	_test_every_song_can_be_played()
	_test_judge()
	_test_stray_timing()
	_test_easy()
	_test_combo_and_score()
	_test_rules()
	_test_sent_notes()
	_test_clock()
	_test_library()


func _test_charts() -> void:
	var files := Array(DirAccess.get_files_at(PianoChart.SONG_DIR)).map(func(file: String) -> StringName: return StringName(file.get_basename()))
	var ids := Array(PianoChart.SONG_IDS)
	check(files.size() == ids.size() and files.all(func(file: StringName) -> bool: return file in ids), "The menu's songs are the beatmaps on disk")
	for id in PianoChart.SONG_IDS:
		var chart := PianoChart.load_song(id)
		check(chart != null and chart.song_id == id, "%s parses" % id)
		if chart == null:
			continue
		check(not chart.title.is_empty() and not chart.composer.is_empty(), "%s has a title and a composer" % id)
		check(not chart.source.is_empty() and not chart.license.is_empty() and not chart.credit.is_empty(), "%s names its source, its licence and the line the player sees" % id)
		var counts: Array[int] = []
		for difficulty in PianoChart.DIFFICULTIES:
			var notes := chart.notes(difficulty)
			counts.append(notes.size())
			var ok := not notes.is_empty()
			for index in notes.size():
				var note := notes[index]
				ok = ok and note.y >= 0 and note.y < PianoChart.LANES and note.x <= chart.duration_ms \
						and (index == 0 or note.x >= notes[index - 1].x)
			check(ok, "%s %s: lanes 0..3, in time order, inside the song" % [id, difficulty])
			check(_steps_by_one(notes), "%s %s: the tune moves one key at a time" % [id, difficulty])
			check(chart.backing(difficulty).size() > 0, "%s %s plays the rest by itself" % [id, difficulty])
		check(counts[0] < counts[1] and counts[1] < counts[2], "%s: each difficulty has more notes" % id)
	var ode := PianoChart.load_song(&"song_ode_to_joy_v2")
	check(ode != null and ode.beat_ms == 600 and ode.phrases == [Vector2i(0, 9600), Vector2i(9600, 19200), Vector2i(19200, 28800), Vector2i(28800, 38400)],
			"Ode, arranged by hand, has four phrases of four bars at 600 ms a beat")
	if ode != null:
		check(ode.phrase_of(0) == 0 and ode.phrase_of(9599) == 0 and ode.phrase_of(9600) == 1 and ode.phrase_of(38399) == 3 and ode.phrase_of(38400) == -1,
				"phrase_of finds the phrase of a time")
		var widest := {}
		for difficulty in PianoChart.DIFFICULTIES:
			var at_once := {}
			for note in ode.notes(difficulty):
				at_once[note.x] = int(at_once.get(note.x, 0)) + 1
			widest[difficulty] = at_once.values().max()
		check(widest[&"easy"] == 1 and widest[&"normal"] == 1 and widest[&"hard"] == 3, "Dễ and Thường play one key at a time, Khó chords of up to three")
		check(PianoDuet.can_share(ode), "and can be shared")
	check_eq(PianoChart.board_key(&"song_x", &"hard"), "song_x:hard", "One board per song and difficulty")
	check(PianoChart.load_song(&"song_missing") == null, "A missing song is null")


## A player who hits every note on time, through the real judge: every song and difficulty is all Perfect, the server takes
## the result with the notes the play sent, and a song that starts its preview later has notes there.
func _test_every_song_can_be_played() -> void:
	var game := PianoScoreGame.new()
	for id in PianoChart.SONG_IDS:
		var chart := PianoChart.load_song(id)
		for difficulty in PianoChart.DIFFICULTIES:
			var params := PianoScreen.EASY_PARAMS if difficulty == &"easy" else PARAMS
			var judge := PianoJudge.new(chart.notes(difficulty), params)
			for note in chart.notes(difficulty):
				judge.advance(note.x)
				judge.press(note.y, note.x)
			judge.advance(chart.duration_ms + params.good_ms + 1)
			var summary := judge.summary()
			check(judge.is_done() and summary.perfect == chart.note_count(difficulty) and summary.miss == 0 and summary.stray == 0,
					"%s %s: every note can be a Perfect" % [id, difficulty])
			check(PianoRules.is_possible(summary, chart.note_count(difficulty), params), "%s %s: and the server takes it" % [id, difficulty])
			var sent := PackedInt32Array()
			for note in chart.notes(difficulty):
				sent.append_array([note.x, note.z])
			check(game.fits_play(summary, PianoChart.board_key(id, difficulty), {"notes": sent}), "%s %s: with the notes it sent" % [id, difficulty])
		var from := chart.preview_ms
		check(chart.notes(PianoChart.DIFFICULTIES[-1]).any(func(note: Vector3i) -> bool: return note.x >= from and note.x < from + PianoPreview.LENGTH_MS),
				"%s: the preview has something to play" % id)


## Whether the top note of each instant is at most one lane from the one before.
func _steps_by_one(notes: Array[Vector3i]) -> bool:
	var tune: Array[Vector3i] = []
	for note in notes:
		if tune.is_empty() or tune[-1].x != note.x:
			tune.append(note)
		elif note.z > tune[-1].z:
			tune[-1] = note
	for index in range(1, tune.size()):
		if absi(tune[index].y - tune[index - 1].y) > 1:
			return false
	return true


func _test_bad_charts() -> void:
	var good := '{"format":1,"song_id":"s","title":"t","composer":"c","source":"x","license":"Public Domain","lead_in_ms":0,"duration_ms":1000,' \
			+ '"difficulties":{"easy":{"notes":[[0,0,60]],"backing":[]},"normal":{"notes":[[0,0,60]],"backing":[]},"hard":{"notes":[[0,0,60],[10,3,62]],"backing":[[5,48,60]]}}}'
	check(PianoChart.parse(good) != null, "A minimal chart parses")
	var plain := PianoChart.parse(good)
	check(plain.phrases.is_empty() and plain.beat_ms == PianoChart.DEFAULT_BEAT_MS and plain.phrase_of(0) == -1 and not PianoDuet.can_share(plain),
			"Without phrases there is nothing to practise or to share")
	check(PianoChart.parse("") == null and PianoChart.parse("[1]") == null, "Text that is not a chart is refused")
	check(PianoChart.parse(good.replace('"format":1', '"format":2')) == null, "Another format is refused")
	check(PianoChart.parse(good.replace("[10,3,62]", "[10,4,62]")) == null, "A lane outside 0..3 is refused")
	check(PianoChart.parse(good.replace("[[0,0,60],[10,3,62]]", "[[10,0,60],[0,3,62]]")) == null, "Notes out of order are refused")
	check(PianoChart.parse(good.replace('"hard":', '"expert":')) == null, "A missing difficulty is refused")
	check(PianoChart.parse(good.replace("[10,3,62]", "[10,3]")) == null, "A short row is refused")
	var phrased := good.replace('"duration_ms":1000,', '"duration_ms":1000,"beat_ms":250,"phrases":[[0,500],[500,1000]],')
	check(PianoChart.parse(phrased) != null and PianoChart.parse(phrased).phrases.size() == 2 and PianoChart.parse(phrased).beat_ms == 250, "Phrases and the beat are read")
	check(PianoChart.parse(phrased.replace("[[0,500],[500,1000]]", "[[0,600],[500,1000]]")) == null, "Overlapping phrases are refused")
	check(PianoChart.parse(phrased.replace("[500,1000]", "[500,1200]")) == null, "A phrase past the end is refused")
	var lasting := good.replace('"duration_ms":1000,', '"duration_ms":1000,"lengths":[[0,60,250]],')
	check(PianoChart.parse(lasting) != null and PianoChart.parse(lasting).length_ms(0, 60) == 250 and PianoChart.parse(lasting).length_ms(10, 62) == 0,
			"A note's length is read; without one it rings out")
	check(PianoChart.parse(lasting.replace("[0,60,250]", "[0,60,0]")) == null and PianoChart.parse(lasting.replace("[0,60,250]", "[0,60]")) == null, "A bad length is refused")
	check(PianoChart.parse(phrased.replace('"beat_ms":250', '"beat_ms":0')) == null, "A beat of 0 is refused")
	var later := good.replace('"duration_ms":1000,', '"duration_ms":1000,"preview_ms":400,')
	check(PianoChart.parse(later) != null and PianoChart.parse(later).preview_ms == 400 and plain.preview_ms == 0, "Where the preview starts is read; without it, at the start")
	check(PianoChart.parse(later.replace('"preview_ms":400', '"preview_ms":1000')) == null, "A preview past the end is refused")


func _notes(rows: Array) -> Array[Vector3i]:
	var result: Array[Vector3i] = []
	for row: Array in rows:
		result.append(Vector3i(row[0], row[1], 60))
	return result


func _test_judge() -> void:
	var judge := PianoJudge.new(_notes([[1000, 0], [2000, 1], [3000, 2], [3050, 2], [5000, 3]]), PARAMS)
	var judged := record(judge.judged)
	check_eq(judge.press(0, 1000 + PARAMS.perfect_ms), PianoJudge.Grade.PERFECT, "The edge of the Perfect window is Perfect")
	check_eq(judge.press(1, 2000 - PARAMS.perfect_ms - 1), PianoJudge.Grade.GOOD, "Just outside it is Good, early too")
	check_eq(judge.press(4, 2000), PianoJudge.Grade.NONE, "A press in an empty lane hits nothing")
	check(judge.stray == 1 and judge.combo == 0, "and breaks the combo")
	check_eq(judge.score, PARAMS.perfect_points + PARAMS.good_points - PARAMS.stray_points, "and takes points off")
	check_eq(judge.accuracy(), 1.5 / (5 + PARAMS.stray_weight), "and counts against the accuracy")
	check_eq(judge.press(2, 3040), PianoJudge.Grade.PERFECT, "Of two notes in reach the nearest is taken")
	check(judge.grade_of(3) == PianoJudge.Grade.PERFECT and judge.grade_of(2) == PianoJudge.Grade.NONE, "(the second one here)")
	check_eq(judge.press(2, 3041), PianoJudge.Grade.PERFECT, "The other is still open for the next press")
	check_eq(judge.press(2, 3042), PianoJudge.Grade.NONE, "A judged note cannot be hit twice")
	check_eq(judge.press(3, 5000 + PARAMS.good_ms + 1), PianoJudge.Grade.NONE, "Beyond the Good window nothing is hit")
	judge.advance(5000 + PARAMS.good_ms)
	check_eq(judge.miss, 0, "A note is open until the Good window has passed")
	judge.advance(5000 + PARAMS.good_ms + 1)
	check(judge.miss == 1 and judge.grade_of(4) == PianoJudge.Grade.MISS and judge.is_done(), "then it is a Miss, and the play is done")
	check_eq(judged.size(), 5, "Every note is announced once")
	check_eq(judged.back(), [4, PianoJudge.Grade.MISS], "the miss last")
	var summary := judge.summary()
	check(summary.total == 5 and summary.perfect == 3 and summary.good == 1 and summary.miss == 1, "The summary counts the grades")
	check(summary.stray == 3 and is_equal_approx(summary.accuracy, 3.5 / (5.0 + 3 * PARAMS.stray_weight)), "Accuracy: Perfect whole, Good half, out of the notes and the weight of the three stray presses")

	var late := PianoJudge.new(_notes([[1000, 0], [1010, 0]]), PARAMS)
	late.advance(1000 + PARAMS.good_ms + 5)
	check(late.miss == 1 and late.grade_of(1) == PianoJudge.Grade.NONE, "Only the notes out of reach are missed")
	check_eq(late.press(0, 1000 + PARAMS.good_ms + 5), PianoJudge.Grade.GOOD, "The later note can still be hit")


## PX-03: a press that hits nothing tells whether it was too early or too late, when that is known.
func _test_stray_timing() -> void:
	var good := PARAMS.good_ms
	var judge := PianoJudge.new(_notes([[1000, 0], [2000, 1], [3000, 2], [3600, 3], [3620, 1]]), PARAMS)
	judge.press(0, 1000 - good - 20)
	check(judge.stray_timing == PianoJudge.Timing.EARLY and judge.was_early(0), "A press before the Good window is early")
	judge.press(0, 1000 - PianoJudge.TIMING_REACH * good - 1)
	check_eq(judge.stray_timing, PianoJudge.Timing.UNKNOWN, "One with no note near says nothing")
	judge.press(1, 1000)
	check_eq(judge.stray_timing, PianoJudge.Timing.UNKNOWN, "nor does the key of another lane")
	check_eq(judge.press(0, 1000), PianoJudge.Grade.PERFECT, "The note itself can still be hit")
	judge.press(0, 1000 + good + 20)
	check_eq(judge.stray_timing, PianoJudge.Timing.UNKNOWN, "and pressed again it is neither early nor late")
	judge.advance(2000 + good + 1)
	judge.press(1, 2000 + good + 20)
	check(judge.stray_timing == PianoJudge.Timing.LATE and not judge.was_early(1), "A press after the Good window is late")
	judge.advance(2000 + PianoJudge.TIMING_REACH * good + 5)
	judge.press(1, 2000 + PianoJudge.TIMING_REACH * good + 5)
	check_eq(judge.stray_timing, PianoJudge.Timing.UNKNOWN, "but not long after it")
	judge.press(1, 3490)
	check_eq(judge.stray_timing, PianoJudge.Timing.UNKNOWN, "Next to a nearer note of another lane it may be the wrong key")
	check(judge.miss == 1 and judge.stray == 7, "None of it changes what is counted")


func _test_easy() -> void:
	var easy := PianoScreen.EASY_PARAMS
	var normal := PianoScreen.PARAMS
	var rows := _notes([[1000, 0]])
	check_eq(PianoJudge.new(rows, easy).press(0, 1140), PianoJudge.Grade.GOOD, "Dễ still takes a press 140 ms late")
	check_eq(PianoJudge.new(rows, normal).press(0, 1140), PianoJudge.Grade.NONE, "Thường and Khó do not")
	check(easy.fall_ms > normal.fall_ms, "The notes of Dễ fall slower")
	check(easy.perfect_points == normal.perfect_points and easy.good_points == normal.good_points and easy.stray_points == normal.stray_points
			and easy.stray_weight == normal.stray_weight and easy.grade_floors == normal.grade_floors, "Its points are those the server checks with")


func _test_combo_and_score() -> void:
	var rows: Array = []
	for index in 25:
		rows.append([1000 * (index + 1), index % PianoChart.LANES])
	var judge := PianoJudge.new(_notes(rows), PARAMS)
	var expected := 0
	for index in 25:
		judge.press(index % PianoChart.LANES, 1000 * (index + 1))
		expected += PARAMS.perfect_points * (100 + mini((index + 1) / PARAMS.combo_step, PARAMS.combo_cap) * PARAMS.combo_bonus_percent) / 100
	check(judge.combo == 25 and judge.max_combo == 25, "A full combo counts every hit")
	check_eq(judge.score, expected, "The combo bonus grows every %d hits" % PARAMS.combo_step)
	check_eq(judge.score, PianoRules.best_score(25, 0, PARAMS), "which is the best score of 25 Perfects")
	check(PianoRules.hit_points(PianoJudge.Grade.GOOD, 1, PARAMS) == PARAMS.good_points
			and PianoRules.hit_points(PianoJudge.Grade.PERFECT, 10_000, PARAMS)
			== PARAMS.perfect_points * (100 + PARAMS.combo_cap * PARAMS.combo_bonus_percent) / 100, "The bonus starts at none and stops at the cap")
	check(PianoRules.is_possible(judge.summary(), 25, PARAMS), "A real full combo is possible")

	var broken := PianoJudge.new(_notes(rows), PARAMS)
	for index in 25:
		if index == 12:
			broken.advance(1000 * 14 - 1)
		else:
			broken.press(index % PianoChart.LANES, 1000 * (index + 1) + (60 if index % 2 == 0 else 0))
	check(broken.miss == 1 and broken.max_combo == 12 and broken.combo == 12, "A miss breaks the combo")
	check(broken.score < judge.score and PianoRules.is_possible(broken.summary(), 25, PARAMS), "A broken play scores less and is still possible")


func _test_rules() -> void:
	# A variable, not the constant: the editor folds PARAMS.grade_floors while parsing, where a non-@tool resource reads null.
	var params: PianoParams = PARAMS
	var floors := params.grade_floors
	check_eq(PianoRules.letter(1.0, PARAMS), "S", "Full accuracy is S")
	check_eq(PianoRules.letter(floors[1], PARAMS), "A", "A floor belongs to its letter")
	check_eq(PianoRules.letter(floors[3] - 0.01, PARAMS), "D", "Below the last floor is D")
	check(PianoRules.unlocks_headphones(floors[1], PARAMS) and PianoRules.unlocks_headphones(1.0, PARAMS)
			and not PianoRules.unlocks_headphones(floors[1] - 0.01, PARAMS), "A and S unlock the headphones, B does not")
	# 6 Perfects and 2 Goods with a longest combo of 5: no combo bonus is reached, so the score is the base points.
	var fair := {"total": 10, "perfect": 6, "good": 2, "miss": 2, "stray": 0, "max_combo": 5, "score": 700, "accuracy": 0.7}
	check(PianoRules.is_possible(fair, 10, PARAMS), "A fair summary is possible")
	# Three stray presses: 3 × stray_points off at most, and the accuracy out of 10 notes + 3 × stray_weight.
	var strayed := fair.merged({"stray": 3, "score": 700 - 3 * PARAMS.stray_points, "accuracy": 7.0 / (10 + 3 * PARAMS.stray_weight)}, true)
	check(PianoRules.is_possible(strayed, 10, PARAMS), "A summary with stray presses is possible")
	check(PianoRules.is_possible(strayed.merged({"score": 700}, true), 10, PARAMS), "(a stray press before the first hit costs nothing: the score never goes below zero)")
	# Pressing every key all the time: every note is hit, but each hit drowns in strays.
	var notes: Array[Vector3i] = []
	for index in 60:
		notes.append(Vector3i(1000 + index * 500, index % 7, 60))
	var masher := PianoJudge.new(notes, PARAMS)
	for at in range(0, 31500, 130):
		for lane in 7:
			masher.press(lane, at)
		masher.advance(at)
	check(masher.perfect + masher.good == 60 and masher.max_combo == 1, "Mashing all seven keys hits every note, one at a time")
	check(masher.score <= PARAMS.perfect_points and PianoRules.letter(masher.accuracy(), PARAMS) == "D", "but scores next to nothing and grades D (%d points, %.1f%%)" % [masher.score, masher.accuracy() * 100.0])
	check(PianoRules.is_possible(masher.summary(), 60, PARAMS), "The server takes that summary")
	var cases := {
		"another note count": [fair, 11],
		"counts that do not add up": [fair.merged({"miss": 3}, true), 10],
		"a combo longer than the hits": [fair.merged({"max_combo": 9}, true), 10],
		"hits without a combo": [fair.merged({"max_combo": 0}, true), 10],
		"a score above what its combo allows": [fair.merged({"score": 701}, true), 10],
		"a bonus a short combo cannot earn": [{"total": 40, "perfect": 30, "good": 0, "miss": 10, "stray": 0, "max_combo": 9, "score": 3100, "accuracy": 0.75}, 40],
		"a score below the base points": [fair.merged({"score": 699}, true), 10],
		"a score below what its stray presses cost": [strayed.merged({"score": 700 - 3 * PARAMS.stray_points - 1}, true), 10],
		"an accuracy that leaves the stray presses out": [strayed.merged({"accuracy": 0.7}, true), 10],
		"no stray count": [{"total": 10, "perfect": 6, "good": 2, "miss": 2, "max_combo": 5, "score": 700, "accuracy": 0.7}, 10],
		"an accuracy that does not match": [fair.merged({"accuracy": 0.9}, true), 10],
		"a missing field": [{"total": 10, "perfect": 6}, 10],
		"a negative count": [fair.merged({"miss": -1, "perfect": 9}, true), 10],
		"a fraction": [fair.merged({"perfect": 6.5}, true), 10],
		"text": [fair.merged({"score": "720"}, true), 10],
	}
	for label: String in cases:
		check(not PianoRules.is_possible(cases[label][0], cases[label][1], PARAMS), "Refused: %s" % label)


## SEC-02 (audit 2026-12-11): the hits of a summary must be notes the client sent during the play (PianoScreen sends one
## for every hit, at the song time before the latency offset is taken off). A real play with an offset and uneven
## timing is taken; a full combo with no notes, with notes out of time, on other keys, or one note short is refused.
func _test_sent_notes() -> void:
	var game := PianoScoreGame.new()
	var id := &"song_ode_to_joy_v2"
	var chart := PianoChart.load_song(id)
	for difficulty: StringName in [&"easy", &"hard"]:
		var key := PianoChart.board_key(id, difficulty)
		var params := PianoScreen.EASY_PARAMS if difficulty == &"easy" else PARAMS
		var notes := chart.notes(difficulty)
		# A good player 250 ms behind the speakers (the offset), up to 90 ms off each note, missing every 15th note.
		var offset := 250
		var judge := PianoJudge.new(notes, params)
		var sent := PackedInt32Array()
		judge.judged.connect(func(index: int, grade: PianoJudge.Grade) -> void:
			if grade != PianoJudge.Grade.MISS:
				sent.append_array([notes[index].x + offset + ((index * 37) % 181 - 90), notes[index].z]))
		for index in notes.size():
			if index % 15 == 7:
				continue
			var at := notes[index].x + (index * 37) % 181 - 90
			judge.advance(at)
			judge.press(notes[index].y, at)
		judge.advance(chart.duration_ms + params.good_ms + 1)
		var real := judge.summary()
		check(real.perfect > 0 and real.good > 0 and real.miss > 0, "%s: the play has Perfects, Goods and misses (%s)" % [key, real])
		check(game.is_possible(real, key) and game.fits_play(real, key, {"notes": sent}), "%s: the server takes a real play with its notes" % key)
		var full := {"total": notes.size(), "perfect": notes.size(), "good": 0, "miss": 0, "stray": 0, "max_combo": notes.size(),
				"score": PianoRules.best_score(notes.size(), 0, PARAMS), "accuracy": 1.0}
		check(game.is_possible(full, key), "%s: 100%% Perfect fits the numbers" % key)
		var exact := PackedInt32Array()
		for note in notes:
			exact.append_array([note.x, note.z])
		check(game.fits_play(full, key, {"notes": exact}), "and is taken with every note sent")
		check(not game.fits_play(full, key, {"notes": PackedInt32Array()}) and not game.fits_play(full, key, {}), "but refused with no notes")
		check(not game.fits_play(full, key, {"notes": sent}), "or with the notes of a play that missed some")
		check(not game.fits_play(full, key, {"notes": exact.slice(0, exact.size() - 2)}), "or one note short")
		var late := exact.duplicate()
		var other_key := exact.duplicate()
		for index in range(0, late.size(), 2):
			late[index] += 2000
			other_key[index + 1] += 1
		check(not game.fits_play(full, key, {"notes": late}), "or with every note 2 s late")
		check(not game.fits_play(full, key, {"notes": other_key}), "or a semitone off")
		var twice := exact.slice(0, exact.size() / 2)
		twice.append_array(exact.slice(0, exact.size() / 2))
		check(not game.fits_play(full, key, {"notes": twice}), "or with the first half sent twice: a chart note counts once")
	# The window: the Good window and the largest offset.
	var song: Array[Vector3i] = [Vector3i(1000, 0, 60), Vector3i(1200, 1, 62), Vector3i(1400, 0, 60)]
	check_eq(PianoRules.matched_notes(PackedInt32Array([1000, 60, 1200, 62, 1400, 60]), song, 100), 3, "Notes on time each take one")
	check_eq(PianoRules.matched_notes(PackedInt32Array([1450, 60, 1460, 60]), song, 100), 1, "Two presses near one note take only it")
	check_eq(PianoRules.matched_notes(PackedInt32Array([1350, 60, 1050, 60]), song, 400), 2, "Sent out of order, both still find a note")
	check_eq(PianoRules.matched_notes(PackedInt32Array([1000, 61, 1601, 60]), song, 100), 0, "Another key or too far finds none")
	check_eq(PianoRules.matched_notes(PackedInt32Array([1000, 60, 1200]), song, 100), 1, "A note without its key is left out")


func _test_clock() -> void:
	var clock := PianoClock.new()
	clock.start(5_000_000, -2000)
	check_eq(clock.song_ms(5_000_000), -2000, "The clock starts in the lead-in")
	check_eq(clock.song_ms(8_500_000), 1500, "and follows the monotonic clock")
	clock.pause(8_500_000)
	check(clock.is_paused() and clock.song_ms(60_000_000) == 1500, "A paused clock stands still")
	clock.resume(61_000_000, 500)
	check(not clock.is_paused() and clock.song_ms(61_250_000) == 750, "It continues from the time it is given")

	clock.start(0, 0)
	clock.sync(1_000_000, -1.0)
	check_eq(clock.song_ms(1_000_000), 1000, "Without an audio clock nothing changes")
	clock.sync(1_000_000, 700.0)
	check_eq(clock.song_ms(1_000_000), 700, "A large difference to the audio clock is taken over at once")
	clock.sync(2_000_000, 1720.0)
	var after := clock.song_ms(2_000_000)
	check(after >= 1700 and after < 1705, "A small one is closed gradually (%d)" % after)
	for step in 240:
		clock.sync(2_000_000, 1720.0)
	check(absi(clock.song_ms(2_000_000) - 1720) <= 1, "until the clocks agree")
	clock.pause(2_000_000)
	clock.sync(2_000_000, 5000.0)
	check_eq(clock.song_ms(9_000_000), clock.song_ms(2_000_000), "A paused clock ignores the audio clock")
	clock.start(0, 0)
	check(is_equal_approx(clock.exact_ms(1_000_400), 1000.4), "The time to draw has its fraction of a millisecond")
	# An audio position that jumps 10 ms either way from one frame to the next (60 frames a second).
	var worst := 0.0
	var last := clock.exact_ms(0)
	for frame in range(1, 301):
		var now := frame * 16_667
		clock.sync(now, now / 1000.0 + (10.0 if frame % 2 == 0 else -10.0))
		worst = maxf(worst, absf(clock.exact_ms(now) - last - 16.667))
		last = clock.exact_ms(now)
	check(worst < 0.5, "An uneven audio clock does not shake the notes (%.2f ms)" % worst)


func _song(id: StringName, title: String, composer: String) -> PianoChart:
	var chart := PianoChart.new()
	chart.song_id = id
	chart.title = title
	chart.composer = composer
	return chart


func _test_library() -> void:
	check_eq(PianoLibrary.fold("Nơi Này Có Anh, ĐƯỜNG Für"), "noi nay co anh, duong fur", "A search does not mind marks or case")
	check_eq(PianoLibrary.fold("No\u031bi"), "noi", "nor marks typed apart from their letter")
	var charts: Array[PianoChart] = [_song(&"a", "Sông Đáy", "Phú Quang"), _song(&"b", "Canon", "Chưa rõ"), _song(&"c", "Ánh Sao", "Đàn Bầu")]
	var library := PianoLibrary.new()
	var found := func(query: String, favourites_only: bool = false) -> Array:
		return Array(library.find(charts, query, favourites_only))
	check_eq(found.call(""), [0, 1, 2], "Without a search every song is listed, in the game's order")
	check_eq(found.call("  song day "), [0], "A search finds a title without its marks")
	check_eq(found.call("ĐÀN"), [2], "or a composer")
	check_eq(found.call("quang song"), [0], "with every word of it, in any order")
	check(found.call("song canon").is_empty() and found.call("chua ro").is_empty(), "A song that holds only one of them is not listed, and an unknown composer is nobody")
	library.order = PianoLibrary.Order.NEWEST
	check_eq(found.call(""), [2, 1, 0], "Mới thêm starts with the song added last")
	library.order = PianoLibrary.Order.TITLE
	check_eq(found.call(""), [2, 1, 0], "Tên A–Z reads Á as A")
	library.order = PianoLibrary.Order.DEFAULT
	var changes := record(library.favourites_changed)
	library.set_favourite(&"c", true)
	library.set_favourite(&"c", true)
	check(changes.size() == 1 and library.is_favourite(&"c"), "A favourite is kept once")
	check(found.call("", true) == [2] and found.call("canon", true).is_empty(), "Yêu thích lists the favourites, and the search looks only in them")
	library.set_favourite(&"c", false)
	check(found.call("", true).is_empty() and changes.size() == 2, "until it is one no more")
	# L10N-03: the title keeps its ü (the font has it); the song id, and so its scores, did not change.
	var titles := Array(PianoChart.SONG_IDS).map(func(id: StringName) -> String: return PianoChart.load_song(id).title)
	check(not titles.has("Fur Elise"), "No song title drops the ü of Für Elise")
	var elise: Array[PianoChart] = [_song(&"e", "Für Elise", "L. v. Beethoven")]
	check_eq(Array(library.find(elise, "fur", false)), [0], "Typing 'fur' finds Für Elise")
	library.note_play("a:easy", "B")
	library.note_play("a:easy", "C")
	check_eq(library.letters["a:easy"], "B", "A worse play keeps the best letter")
	library.note_play("a:easy", "S")
	check_eq(library.letters["a:easy"], "S", "a better one replaces it")
