class_name PianoResult
extends Control
## 06 · Kết quả piano (G7, Figma 59:49, half scale) under "Hoàn thành!". Left, the play: the letter, the song and
## difficulty, the score, "Kỷ lục mới!", accuracy, the longest combo, Perfect / Good / Miss, the headphones line
## (unlocked by a play graded A), and Chơi lại, Tập câu N (the phrase missed most, when there is one), Chọn bài khác, Rời đàn. Right, the leaderboard of this song and
## difficulty with a status line while the server saves and loads, or when the play was not saved. A play below
## PianoParams.min_counted_accuracy does not count (MG-piano-01): "Chưa xong, thử lại" instead of "Hoàn thành!", no
## "Kỷ lục mới!", and the status says why. With the player's look (show_player; character sync S8b) their portrait
## stands before the letter.

signal replay_requested
## Tập câu: practise phrase `index`, the one missed most.
signal practise_requested(index: int)
signal songs_requested
signal leave_requested

const SONG_FORMAT := "%s · %s"
const PRACTISE_FORMAT := "Tập câu %d"
const CLAPS_FORMAT := "%s vỗ tay"
const CLAPS_MORE_FORMAT := "%s và %d người nữa vỗ tay"
const CLAPS_SHOWN := 3
const PERCENT_FORMAT := "%.1f%%"
const UNLOCKED := "Đã mở khóa: Tai nghe (đạt hạng A)"
const LOCKED := "Tai nghe: đạt hạng A để mở khóa"
const OWNED := "Tai nghe: đã có"
## Why the server did not save the play (ServerScores.Refusal), short.
const REFUSED := {ServerScores.Refusal.NOT_LOGGED_IN: "Không lưu: chưa đăng nhập",
		ServerScores.Refusal.NOT_AT_COURT: "Không lưu: bạn không đứng ở đàn",
		ServerScores.Refusal.NO_ROUND: "Không lưu: mất kết nối giữa lượt",
		ServerScores.Refusal.NOT_SAVED: "Không lưu: máy chủ bị lỗi"}
const REFUSED_OTHER := "Không lưu: lượt không hợp lệ"
const DONE_TITLE := "Hoàn thành!"
const NOT_COUNTED_TITLE := "Chưa xong, thử lại"
## Why a play that does not count is not saved (the server refuses it too); the percent is the floor.
const NOT_COUNTED_FORMAT := "Không tính: dưới %d%% chính xác"
const BOX := Color("e5ac69")
const INK := Color("222034")

var _practise_phrase: int = -1
var _counted: bool = true

@onready var _board: PianoBoard = %Board


func _ready() -> void:
	(%Replay as Button).pressed.connect(replay_requested.emit)
	(%Practise as Button).pressed.connect(func() -> void: practise_requested.emit(_practise_phrase))
	(%Songs as Button).pressed.connect(songs_requested.emit)
	(%Leave as Button).pressed.connect(leave_requested.emit)
	var box := %LetterBox as Control
	box.draw.connect(func() -> void:
		box.draw_rect(Rect2(Vector2.ZERO, box.size), INK)
		box.draw_rect(Rect2(Vector2(2, 2), box.size - Vector2(4, 4)), BOX))
	box.move_child(%Letter, -1)


func set_touch_enabled(on: bool) -> void:
	for target: Control in [%Replay, %Practise, %Songs, %Leave]:
		TouchUi.apply_min_height(target, on)


## The player's portrait (LookPortrait, as they look on campus) before the letter.
func show_player(look: AvatarLook) -> void:
	(%Portrait as LookPortrait).show_look(look)
	(%Portrait as Control).show()


## Offers to practise phrase `index` (-1: nothing to practise).
func show_practise(index: int) -> void:
	_practise_phrase = index
	(%Practise as Button).text = PRACTISE_FORMAT % (index + 1)
	(%Practise as Control).visible = index >= 0


## Who clapped for the play (PD-094).
func show_claps(names: PackedStringArray) -> void:
	var shown := ", ".join(names.slice(0, CLAPS_SHOWN))
	(%Claps as Label).text = (CLAPS_FORMAT % shown) if names.size() <= CLAPS_SHOWN \
			else CLAPS_MORE_FORMAT % [shown, names.size() - CLAPS_SHOWN]
	(%Claps as Control).visible = not names.is_empty()


## Keyboard focus on Chơi lại (the wiring calls it when the result opens in the game).
func focus_default() -> void:
	(%Replay as Button).grab_focus()


## Shows a PianoScreen summary; `new_record` when the play beat the best (offline: the session's), and
## `has_headphones` when the player owns the headphones already.
func show_summary(title: String, difficulty_name: String, summary: Dictionary, new_record: bool, has_headphones: bool, online: bool) -> void:
	_counted = PianoRules.counts(float(summary.accuracy), PianoScreen.PARAMS)
	($TitleFrame/Heading as Label).text = DONE_TITLE if _counted else NOT_COUNTED_TITLE
	(%Letter as Label).text = str(summary.letter)
	(%SongLabel as Label).text = SONG_FORMAT % [title, difficulty_name]
	(%ScoreLabel as Label).text = PianoScreen._spaced(int(summary.score))
	(%NewRecord as Control).visible = new_record and _counted
	(%AccuracyValue as Label).text = PERCENT_FORMAT % (float(summary.accuracy) * 100.0)
	(%ComboValue as Label).text = str(int(summary.max_combo))
	(%PerfectValue as Label).text = str(int(summary.perfect))
	(%GoodValue as Label).text = str(int(summary.good))
	(%MissValue as Label).text = str(int(summary.miss))
	var earned := PianoRules.unlocks_headphones(float(summary.accuracy), PianoScreen.PARAMS)
	(%Unlock as Label).text = OWNED if has_headphones else (UNLOCKED if earned and online else LOCKED)
	_board.show_song(title, difficulty_name, online)
	if not _counted:
		_board.show_refused(NOT_COUNTED_FORMAT % roundi(PianoScreen.PARAMS.min_counted_accuracy * 100.0))
	elif online:
		_board.show_status(PianoBoard.SAVING)


## The server's answer for this play (ServerScores.finish_round).
func show_saved(answer: Dictionary) -> void:
	if not bool(answer.get("saved", false)):
		if _counted:
			_board.show_refused(REFUSED.get(int(answer.get("reason", -1)), REFUSED_OTHER))
		if (%Unlock as Label).text == UNLOCKED:
			(%Unlock as Label).text = LOCKED  # shown before the server answered; no item came
		return
	(%NewRecord as Control).visible = bool(answer.get("new_record", false))
	_board.show_status(PianoBoard.LOADING)
	if (answer.get("items", []) as Array).has(String(PianoRules.HEADPHONES_ITEM)):
		(%Unlock as Label).text = UNLOCKED


func show_board(board: Dictionary) -> void:
	_board.show_board(board)


func board() -> PianoBoard:
	return _board


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and not event.is_echo() and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		songs_requested.emit()
