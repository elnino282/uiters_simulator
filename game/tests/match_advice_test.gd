extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/match_advice_test.gd
## The end of a match against the computer (PX-03, PX-20): the praise comes from the player's own numbers and only from
## one that is not zero, a match not won gets one tip, a win none; the third button leads one level up after a win, one
## down after a loss, to the practice from a loss at Dễ, and is hidden otherwise; every line fits the card of its game,
## with a mouse and on a touch screen. The three stars of a level (StarRules, PX-36).

const RESULTS := {
	"basketball": "res://scenes/minigames/basketball/versus_result.tscn",
	"football": "res://scenes/minigames/head_football/football_result.tscn",
	"badminton": "res://scenes/minigames/badminton/badminton_result.tscn",
	"pool": "res://scenes/minigames/pool/pool_result.tscn",
	"pingpong": "res://scenes/minigames/pingpong/pingpong_result.tscn",
}
const MENUS := {
	"basketball": "res://scenes/minigames/basketball/versus_mode_menu.tscn",
	"football": "res://scenes/minigames/head_football/football_mode_menu.tscn",
	"badminton": "res://scenes/minigames/badminton/badminton_mode_menu.tscn",
	"pool": "res://scenes/minigames/pool/pool_mode_menu.tscn",
	"pingpong": "res://scenes/minigames/pingpong/pingpong_mode_menu.tscn",
}
## Each game's statistics, as its match screen reports them.
const KEYS := {
	"basketball": ["shots", "makes", "threes", "dunks", "steals", "blocks", "supers"],
	"football": ["shots", "on_target", "headers", "volleys", "supers", "saves", "traps", "own_goals"],
	"badminton": ["hits", "perfects", "smashes", "perfect_smashes", "saves", "winners", "errors", "swings", "whiffs", "slides", "tired"],
	"pool": ["shots", "potted", "fouls", "best_run"],
	"pingpong": ["strokes", "winners", "errors", "best_rally"],
}


func run_tests() -> void:
	_test_lines()
	_test_rules()
	_test_stars()
	for game: String in RESULTS:
		await _test_buttons(game)
		await _test_fits(game)


func _summary(won: bool, stats: Dictionary, level: String = "normal") -> Dictionary:
	return {"winner": 0 if won else 1, "my_team": 0, "score": [4, 11], "difficulty": level, "opponent": "Nguyễn Gia Huy",
			"stats": stats, "opponent_stats": {}, "rated": false}


func _test_lines() -> void:
	check_eq(MatchAdvice.line("basketball", _summary(false, {"shots": 9, "makes": 4, "blocks": 3})),
			"Chặn được 3 cú, hay đó! Thử đứng sát trước mặt đối thủ rồi mới cướp bóng.", "A loss: what went well, then what to try")
	check_eq(MatchAdvice.line("basketball", _summary(true, {"shots": 9, "makes": 4, "blocks": 3})), "Chặn được 3 cú, hay đó!", "A win: only the praise")
	var drawn := _summary(false, {"on_target": 4, "shots": 6, "saves": 1})
	drawn.winner = -1
	check_eq(MatchAdvice.line("football", drawn), "Sút trúng đích 4 cú, hay đó! Bóng bay cao thì thử nhảy lên đánh đầu.", "A draw gets both")
	for game: String in KEYS:
		check_eq(MatchAdvice.praise(game, {}), "", "%s: nothing is praised when every number is zero" % game)
		check(not MatchAdvice.line(game, _summary(false, {})).is_empty(), "%s: and a lost match still has a tip" % game)
		for rule: Array in MatchAdvice.PRAISES[game]:
			check(rule[0] in KEYS[game], "%s counts %s" % [game, rule[0]])
	check_eq(MatchAdvice.line("darts", _summary(true, {})), "", "An unknown game says nothing")


func _test_rules() -> void:
	check_eq(MatchAdvice.tip("basketball", {"shots": 12, "makes": 2}, {}), "Thả nút ném đúng lúc chuông kêu thì bóng dễ vào hơn.", "Missed shots come first")
	check_eq(MatchAdvice.tip("football", {"own_goals": 1}, {}), "Thử đứng giữa bóng và khung thành mình rồi mới phá bóng.", "An own goal")
	check_eq(MatchAdvice.tip("badminton", {"hits": 8, "whiffs": 6}, {}), "Thử đợi cầu tới gần vợt rồi mới đánh.", "Swings that met nothing")
	check_eq(MatchAdvice.tip("pool", {"shots": 5, "potted": 4}, {}, PoolRules.Ending.EIGHT_EARLY),
			"Lần tới chừa bi 8 tới khi hết bi của nhóm mình.", "The 8 down too early")
	check_eq(MatchAdvice.tip("pingpong", {"strokes": 30, "best_rally": 7, "errors": 8}, {}), "Thử vung nhẹ hơn một chút để bóng rơi trong bàn.", "Balls out")


## The stars (PX-36): none without the win, each on its own, together all three.
func _test_stars() -> void:
	# [the match's score, the statistics that bring the skill star, those that bring the fine play].
	var fine := {
		"basketball": [[9, 8], {"shots": 6, "makes": 3}, {"shots": 6, "blocks": 1}],
		"football": [[3, 1], {}, {"volleys": 1}],
		"badminton": [[11, 8], {}, {"perfect_smashes": 3}],
		"pool": [[8, 2], {}, {"fouls": 1, "best_run": 3}],
		"pingpong": [[11, 7], {}, {"best_rally": 6}],
	}
	for game: String in fine:
		var won := {"winner": 0, "my_team": 0, "score": fine[game][0], "stats": fine[game][1]}
		check_eq(StarRules.marks(game, won), StarRules.WIN | StarRules.SKILL, "%s: the win and the skill" % game)
		check_eq(StarRules.marks(game, won.merged({"winner": 1}, true)), 0, "%s: nothing for a lost match" % game)
		var close := won.merged({"score": [2, 1], "stats": fine[game][2]}, true)
		check_eq(StarRules.marks(game, close), StarRules.WIN | StarRules.PLAY, "%s: the win and the fine play" % game)
		check_eq(StarRules.section_of(StarRules.GAMES[game].round), game, "%s is found by its saved rounds" % game)
	check_eq([0, 1, 5, 7].map(StarRules.count), [0, 1, 2, 3], "Bits are counted")
	check_eq(StarRules.progress("basketball", 3), "2/3 sao · còn thiếu: một cú chặn", "The line names the star still open")
	check_eq(StarRules.progress("pool", StarRules.ALL), StarRules.FULL, "or says all three are held")
	check_eq(StarRules.marks("darts", {"winner": 0, "my_team": 0}), 0, "An unknown game has none")


func _open(game: String) -> VersusResult:
	var result := (load(RESULTS[game]) as PackedScene).instantiate() as VersusResult
	root.add_child(result)
	return result


func _test_buttons(game: String) -> void:
	var played: Array = []
	var report := GameReport.new(StarRules.GAMES[game].round)
	var play := func(level: StringName) -> void: played.append(level)
	var drill := func() -> void: played.append(&"drill")
	# [won, level, the button ("" hidden), what it plays].
	for row: Array in [[true, "easy", "Lên mức Vừa", &"normal"], [true, "normal", "Lên mức Khó", &"hard"], [true, "hard", "", &""],
			[false, "hard", "Thử mức Vừa", &"normal"], [false, "normal", "Thử mức Dễ", &"easy"], [false, "easy", "Luyện tập", &"drill"]]:
		var result := _open(game)
		var summary := _summary(row[0], {}, row[1])
		result.show_result(summary)
		result.show_faces([AvatarLook.new(), AvatarLook.new()])
		MatchEntry.offer_next(result, game, summary, report, play, drill, "Luyện tập")
		var told := (result.get_node("%Advice") as Label).text
		check(told.contains("/3 sao · còn thiếu: ") == row[0], "%s: only a win says which star is open (%s)" % [game, told])
		var button := result.get_node("%Level") as Button
		check(button.visible == (row[2] != "") and (row[2] == "" or button.text == row[2]), "%s %s: %s" % [game, row.slice(0, 2), row[2]])
		if button.visible:
			await ticks(3)
			_check_centered(result, game)
			played.clear()
			button.pressed.emit()
			check_eq(played, [row[3]], "%s: one press starts it" % game)
		result.queue_free()
	var plain := _open(game)
	var lost := _summary(false, {}, "easy")
	MatchEntry.offer_next(plain, game, lost, report, play)
	check(not (plain.get_node("%Level") as Button).visible, "%s: no practice, no button" % game)
	lost.winner = -1
	MatchEntry.offer_next(plain, game, lost, report, play, drill, "Luyện tập")
	check(not (plain.get_node("%Level") as Button).visible, "%s: a draw offers only Đấu lại" % game)
	plain.queue_free()
	await ticks(1)


func _check_centered(result: VersusResult, game: String) -> void:
	var card := (result.get_node("Center/Card") as Control).get_global_rect()
	var button := result.get_node("%Level") as Button
	var offset := button.get_global_rect().get_center().x - card.get_center().x
	check(absf(offset) <= 0.5, "%s: %s centered on the result card (offset %s px)" % [game, button.text, offset])


## The longest line, all three buttons and the reward strip, with the pointer and with fingers.
func _test_fits(game: String) -> void:
	for at: Array in [[false, false], [true, false], [false, true], [true, true]]:
		var touch: bool = at[0]
		UiTextSize.large = at[1]
		var result := _open(game)
		result.set_touch_enabled(touch)
		var summary := _summary(false, {}, "hard")
		summary.ending = PoolRules.Ending.EIGHT_EARLY
		result.show_result(summary)
		var report := GameReport.new(&"match_advice_test")
		report._summary = summary
		report._set_saving(GameReport.Saving.UNCONFIRMED)  # online: the room of three lines, here with Thử lại
		result.follow(report)
		result.show_advice("Ăn điểm trực tiếp 12 lần, hay đó! Thử kéo chấm đỏ trên bi trắng để xoáy bi cái về chỗ dễ đánh.")
		result.offer("Thử một cú sút", func() -> void: pass)
		await ticks(3)
		_check_centered(result, game)
		var card := (result.get_node("Center/Card") as Control).get_global_rect()
		check(Rect2(0, 0, 640, 360).encloses(card), "%s touch=%s large=%s: the card fits (%s)" % [game, touch, at[1], card])
		for path: String in ["%Advice", "%Rematch", "%Level", "%Leave"]:
			check(card.encloses((result.get_node(path) as Control).get_global_rect()), "%s: %s is inside it" % [game, path])
		result.queue_free()
		# The menu before it: the levels with their stars, and what the picked one asks.
		var menu := (load(MENUS[game]) as PackedScene).instantiate() as VersusModeMenu
		root.add_child(menu)
		menu.set_touch_enabled(touch)
		menu.show_levels(null, game)
		var two_columns := game in ["pingpong", "pool", "badminton"]
		if two_columns:
			menu.set_online_enabled(false, 0, true)
		if game in ["pingpong", "pool"]:
			menu.suggest_drill("Mới chơi? Luyện tập có 3 cú mẫu" if game == "pool" else "Mới chơi? Tập 5 quả, chưa tới 40 giây")
		if menu is FootballModeMenu:
			menu.get_node("%Duel").pressed.emit()
		await ticks(3)
		var cards := (menu.get_node("Cards") as Control).get_global_rect()
		if two_columns:
			var local := (menu.get_node("%Friend1v1") as Button).get_global_rect()
			var matches := (menu.get_node("%Matches") as Button).get_global_rect()
			var drill := (menu.get_node("%Practice" if game == "pool" else "%Drill") as Button).get_global_rect()
			var tutorial := (menu.get_node("%Tutorial") as Button).get_global_rect()
			check(local.size.x == matches.size.x and local.size.x == drill.size.x and local.size.x == tutorial.size.x,
					"%s: all four menu actions have the same width" % game)
			check(local.position.x == drill.position.x and matches.position.x == tutorial.position.x,
					"%s: both rows share the same columns" % game)
		check(Rect2(0, 0, 640, 360).encloses(cards) and cards.encloses((menu.get_node("%Stars") as Control).get_global_rect()),
				"%s touch=%s: the menu fits (%s)" % [game, touch, cards])
		check((menu.get_node("%Stars") as Control).visible, "%s: it says what the stars ask" % game)
		menu.queue_free()
		await ticks(1)
	UiTextSize.large = false
