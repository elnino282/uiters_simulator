class_name VersusResult
extends Control
## 19 · Kết quả trận + Elo (G8; v2 G8R, Figma 109:642, half scale). Left: "Thắng!" or "Thua!", the score between the
## two teams' chips, the statistics of the player and of the opponent side by side (Điểm, Ném vào / ném, Ném 3 điểm,
## Úp rổ, Siêu ném, Cướp, Chặn). The bottom row spans both columns, with Đấu lại on the left and Leave on the right.
## Each chip has its side's athlete head beside it (AthleteFace, show_faces; character sync S4), the winner's with a star.
## Right, for a rated match (G9): the Elo change, the player's rank and the top five of the Elo leaderboard with the
## player's own row lit (below the five when outside them). A match against the computer is not rated: the right side
## is hidden and one line says so. Esc leaves. A view only: VersusWiring listens to its signals.
## Under the table a RewardStrip tells what the match brought, or why it was not saved (`follow`, PX-21); it is hidden
## for someone who only watched. Đấu lại never waits for it.
## After a match against the computer (MatchEntry.offer_next) one line says what went well and what to try, and a third
## button leads to another level or a short practice.

signal rematch_requested
signal leave_requested

const WON := "Thắng!"
const LOST := "Thua!"
## A drawn match (winner −1), which head football allows.
const DRAWN := "Hòa!"
## For someone who only watched (my_team −1).
const SIDE_WON: Array[String] = ["Đội Đỏ thắng!", "Đội Xanh lá thắng!"]
## A rated match the server could not save.
const UNSAVED := "Chưa lưu xếp hạng · Elo không đổi"
const SCORE_FORMAT := "%d – %d"
const SHOTS_FORMAT := "%d/%d"
const ELO_CHANGE_FORMAT := "%+d"
const RANK_FORMAT := "Hạng %d"
const WAITING := "…"
## The tallest card with its frame on the screen.
const CARD_ROOM := 352.0
const MORE := "···"
const YOU := "Bạn"
const OPPONENT := "Đối thủ"
## The statistics: the row's node prefix and how its value reads from a stats dictionary.
const STAT_ROWS: Array[String] = ["Points", "Shots", "Threes", "Dunks", "Supers", "Steals", "Blocks"]
const GOOD := Color("365b3d")
## Elo gained and lost, on the ink box.
const ELO_UP := Color("a4bb72")
const ELO_DOWN := Color("c46c56")
## The "→" of the Elo line, which Uiters Pixel has no glyph for: one character is one pixel.
const ARROW: PackedStringArray = [
	".....#....",
	".....##...",
	"########..",
	"#########.",
	"########..",
	".....##...",
	".....#....",
]
## Top of the arrow inside its 16 px line, so it sits at the digits' middle.
const ARROW_TOP := 5

## The `stat_keys` entry for the side's score.
const SCORE_KEY := "score"
## Basketball's keys, the default of `stat_keys`. Both lists are typed Arrays with constant defaults, and no key is "":
## the Godot 4.7.2 Web export dropped the football and badminton results' PackedStringArray overrides (a 7-entry list
## like the default, or one holding ""), so their tables fell back to basketball's keys and showed zeros.
const STAT_KEYS: Array[String] = [SCORE_KEY, "makes/shots", "threes", "dunks", "supers", "steals", "blocks"]

## How each `stat_rows` row reads from a stats dictionary: SCORE_KEY is the side's score, "a/b" reads "a/b", any other
## key its count. Another minigame's result (head football, PD-066) sets its own keys and row names in its inherited scene.
@export var stat_keys: Array[String] = STAT_KEYS
## The table's rows (node prefixes, one per `stat_keys` entry). An inherited scene that adds a row lists it here.
@export var stat_rows: Array[String] = STAT_ROWS

var _elo_colour := ELO_UP
## The scene's own line for a match that is not rated (head football, never rated, has none).
var _unrated: String = ""
var _row_padding := StyleBoxEmpty.new()


func _ready() -> void:
	var panel := $Center as PanelContainer
	UiTextSize.fit_card(self, panel, CARD_ROOM, $Center/Card/Columns/Left/Table as Control)
	_unrated = (%Unrated as Label).text
	(%RedFace as Control).hide()
	(%GreenFace as Control).hide()
	(%Level as Button).hide()
	(%Advice as Label).hide()
	panel.minimum_size_changed.connect(_center_panel)
	_center_panel()
	(%Rematch as Button).pressed.connect(rematch_requested.emit)
	(%Leave as Button).pressed.connect(leave_requested.emit)
	for side: Side in [SIDE_LEFT, SIDE_RIGHT]:
		_row_padding.set_content_margin(side, 5.0)
	for side: Side in [SIDE_TOP, SIDE_BOTTOM]:
		_row_padding.set_content_margin(side, 1.0)
	var arrow := %EloArrow as Control
	arrow.draw.connect(func() -> void:
		for y in ARROW.size():
			for x in ARROW[y].length():
				if ARROW[y][x] == "#":
					arrow.draw_rect(Rect2(x, ARROW_TOP + y, 1, 1), _elo_colour))


## Establish the slide's resting position immediately and refit when Elo, rewards or advice change.
func _center_panel() -> void:
	var panel := $Center as PanelContainer
	panel.reset_size()
	panel.position = ((size - panel.size) * 0.5).round()


## Keyboard focus on Đấu lại (the wiring calls it when the result opens in the game).
func focus_default() -> void:
	(%Rematch as Button).grab_focus()


## Enlarges the action buttons to >= 44 px tall on touch screens while preserving desktop 33 px.
func set_touch_enabled(on: bool) -> void:
	for path: String in ["%Rematch", "%Level", "%Leave"]:
		TouchUi.apply_min_height(get_node_or_null(path) as Control, on)
	(%Rewards as RewardStrip).set_touch_enabled(on)


## Shows a match summary: {"winner": 0 red / 1 green, "my_team", "score": [red, green], "stats": {"shots", "makes",
## "threes", "dunks", "supers", "steals", "blocks"} of the player, "opponent_stats" and "opponent" (the other side's
## statistics and name, when known), "rated"}. A rated match waits for show_elo().
func show_result(summary: Dictionary) -> void:
	var my_team := int(summary.my_team)
	var score: Array = summary.score
	var me := maxi(my_team, 0)
	var heading := %Heading as Label
	for team in 2:
		(get_node("%RedFace" if team == 0 else "%GreenFace") as AthleteFace).star = int(summary.winner) == team
	if my_team < 0 and int(summary.winner) >= 0:
		heading.text = SIDE_WON[int(summary.winner)]
		heading.remove_theme_color_override(&"font_color")
	elif int(summary.winner) == my_team:
		heading.text = WON
		heading.add_theme_color_override(&"font_color", GOOD)
	else:
		heading.text = DRAWN if int(summary.winner) < 0 else LOST
		heading.remove_theme_color_override(&"font_color")
	(%Score as Label).text = SCORE_FORMAT % [int(score[0]), int(score[1])]
	(%Opponent as Label).text = str(summary.get("opponent", OPPONENT))
	var mine := _stat_values(summary.get("stats", {}), int(score[me]))
	var theirs := _stat_values(summary.get("opponent_stats", {}), int(score[1 - me]))
	for i in stat_rows.size():
		(get_node("%%%sValue" % stat_rows[i]) as Label).text = mine[i]
		(get_node("%%%sTheirs" % stat_rows[i]) as Label).text = theirs[i]
	var rated := bool(summary.get("rated", false))
	(%EloColumn as Control).visible = rated and my_team >= 0
	(%Unrated as Label).visible = not rated and not _unrated.is_empty()
	(%Unrated as Label).text = _unrated
	(%EloBefore as Label).text = ""
	(%EloChange as Label).text = WAITING
	(%EloArrow as Control).hide()
	(%EloAfter as Label).hide()
	(%EloRank as Label).hide()
	_clear_rows()


## The server could not save this rated match (P0 04): no Elo, and a line that says so.
func show_unsaved() -> void:
	(%EloColumn as Control).hide()
	(%Unrated as Label).text = UNSAVED
	(%Unrated as Label).show()


## One line under the table ("" hides it), in the place of the line about Elo: with both the card is too tall.
func show_advice(text: String) -> void:
	(%Advice as Label).text = text
	(%Advice as Label).visible = not text.is_empty()
	if not text.is_empty():
		(%Unrated as Label).hide()


## The third button, between Đấu lại and Rời sân: named `label`, it calls `action`.
func offer(label: String, action: Callable) -> void:
	var button := %Level as Button
	button.text = label
	button.pressed.connect(action)
	button.show()


## The strip under the table tells what `report`'s match brought.
func follow(report: GameReport) -> void:
	(%Rewards as RewardStrip).follow(report)
	(%Rewards as Control).show()


## The two sides' looks [red, green] as the match showed them: their heads beside the chips. Until then (or for a
## side with no look) the head is hidden.
func show_faces(looks: Array) -> void:
	for team in 2:
		var face := get_node("%RedFace" if team == 0 else "%GreenFace") as AthleteFace
		var look: AvatarLook = looks[team] if team < looks.size() and looks[team] is AvatarLook else null
		face.show_look(look, team)
		face.visible = look != null


## The server's answer for a rated match (G9): the player's Elo before and after, and the Elo leaderboard
## {"top": [{"rank", "name", "score", "mine"}], "own": {"rank", "score"}}.
func show_elo(before: int, after: int, board: Dictionary) -> void:
	_elo_colour = ELO_DOWN if after < before else ELO_UP
	var change := %EloChange as Label
	var result := %EloAfter as Label
	(%EloBefore as Label).text = str(before)
	change.text = ELO_CHANGE_FORMAT % (after - before)
	result.text = str(after)
	for label: Label in [change, result]:
		label.add_theme_color_override(&"font_color", _elo_colour)
	result.show()
	(%EloArrow as Control).show()
	(%EloArrow as Control).queue_redraw()
	var own: Dictionary = board.get("own", {})
	var own_rank := int(own.get("rank", 0))
	(%EloRank as Label).text = RANK_FORMAT % own_rank
	(%EloRank as Label).visible = own_rank > 0
	_clear_rows()
	var rows := %BoardRows as VBoxContainer
	var top: Array = board.get("top", [])
	for entry: Dictionary in top:
		rows.add_child(_row(int(entry.rank), str(entry.name), int(entry.score), bool(entry.get("mine", false))))
	if own_rank > top.size() and int(own.get("score", -1)) >= 0:
		var more := Label.new()
		more.text = MORE
		more.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rows.add_child(more)
		rows.add_child(_row(own_rank, YOU, int(own.score), true))


## One column of the statistics, in `stat_rows` order.
func _stat_values(stats: Dictionary, points: int) -> PackedStringArray:
	var values := PackedStringArray()
	for key in stat_keys:
		if key == SCORE_KEY:
			values.append(str(points))
		elif "/" in key:
			var pair := key.split("/")
			values.append(SHOTS_FORMAT % [int(stats.get(pair[0], 0)), int(stats.get(pair[1], 0))])
		else:
			values.append(str(int(stats.get(key, 0))))
	return values


func row_count() -> int:
	return (%BoardRows as Control).get_child_count()


func _clear_rows() -> void:
	var rows := %BoardRows as VBoxContainer
	for child in rows.get_children():
		rows.remove_child(child)
		child.queue_free()


## One leaderboard line (rank, name, score); the player's own line sits on a lit chip.
func _row(rank: int, display_name: String, score: int, mine: bool) -> Control:
	var line := HBoxContainer.new()
	line.mouse_filter = MOUSE_FILTER_IGNORE
	for part: Array in [[str(rank), 18.0, false], [display_name, 0.0, true], [str(score), 0.0, false]]:
		var label := Label.new()
		label.text = part[0]
		label.custom_minimum_size.x = part[1]
		label.size_flags_horizontal = SIZE_EXPAND_FILL if part[2] else SIZE_SHRINK_END
		label.clip_text = part[2]
		label.theme_type_variation = &"OnlineTitle" if mine else &""
		line.add_child(label)
	var chip := PanelContainer.new()
	chip.mouse_filter = MOUSE_FILTER_IGNORE
	if mine:
		chip.theme_type_variation = &"ScoreChip"
	else:
		chip.add_theme_stylebox_override(&"panel", _row_padding)
	chip.add_child(line)
	return chip


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and not event.is_echo() and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		leave_requested.emit()
