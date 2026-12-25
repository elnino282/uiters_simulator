class_name GameReport
extends RefCounted
## What a game just played brought, in the server's words (PX-21). Each game's wiring has one: `begin`, then `send` with
## the summary of a round or a match against the computer; or, for a game the server runs itself (a match with a friend,
## a lesson), `begin_online`, then `ended`. The result screen's RewardStrip shows it. The server answers a round with its
## round_result, then the ĐRL state, then the day's challenges; `lines()` puts them in at most three: a record or new
## stars, the challenge, the ĐRL with the nearest milestone. Nothing is guessed here.
## Only the answer to the last summary sent counts: they come in the order the summaries went. With none after
## CONFIRM_SECONDS the saving is not confirmed (UI-06): a later answer still counts, and `retry` sends the same summary
## again, which the server saves once (ServerScores).

signal changed

enum Saving { OFFLINE, WAITING, UNCONFIRMED, SAVED, REFUSED }

const CONFIRM_SECONDS := 6.0
const SAVING_LINES := {Saving.OFFLINE: "Ngoại tuyến · kết quả không lưu", Saving.WAITING: "Đang lưu…",
		Saving.UNCONFIRMED: "Chưa xác nhận lưu"}
## Why the server did not save the round (ServerScores.Refusal), short.
const REFUSED := {ServerScores.Refusal.NOT_LOGGED_IN: "Không lưu: chưa đăng nhập",
		ServerScores.Refusal.NO_ROUND: "Không lưu: mất kết nối giữa lượt",
		ServerScores.Refusal.NOT_SAVED: "Chưa lưu được: máy chủ bị lỗi"}
## The round was refused when it opened: played away from the court (while a friend was awaited, PX-26).
const REFUSED_AWAY := "Không lưu: bạn không đứng ở sân"
const REFUSED_OTHER := "Không lưu: lượt không hợp lệ"
## A match the server ran and could not save.
const UNSAVED := "Máy chủ chưa lưu được trận này"
const STARS_FORMAT := "Sao mới ở mức %s: %s"
const RECORD_FORMAT := "Kỷ lục mới ở mức %s: %d %s"
## What a score counts, for the games whose best score is a record worth telling here. Badminton, pool and table tennis
## end at a fixed score; Ném bóng, the piano and the classroom mark theirs beside the score.
const SCORE_UNITS := {NpcMatchScoreGame.BASKETBALL: "điểm", NpcMatchScoreGame.FOOTBALL: "bàn"}
const CHALLENGE_FORMAT := "Thử thách: %d/%d%s"
const CHALLENGE_DONE_FORMAT := "Xong thử thách · %d/%d hôm nay"
const CHALLENGES_DONE_FORMAT := "Xong %d thử thách · %d/%d hôm nay"
## A challenge's unit by its metric (DailyChallenge.metric); `score` takes SCORE_UNITS.
const CHALLENGE_UNITS := {&"makes": " quả", &"best_streak": " quả liên tiếp", &"rounds": " lượt", &"accuracy": "%",
		&"completed": " lượt", &"correct": " câu"}
const GAINED_FORMAT := "+%d ĐRL"
const GOAL_FORMAT := "còn %d nữa: %s"
const GOAL_ALONE_FORMAT := "Còn %d ĐRL nữa: %s"
const CAPPED := "Đủ ĐRL minigame hôm nay"
const DAILY_POOL: DailyChallengeList = preload("res://data/daily/daily_challenges.tres")
const EVENTS: SeasonalEventList = preload("res://data/events/events.tres")

## The ScoreGame ID of this wiring's rounds.
var game: String
var saving := Saving.OFFLINE
## The server's answer to the summary on show ({} until it comes, and for a match the server ran).
var answer: Dictionary = {}
var _net: NetClient
var _summary: Dictionary = {}
var _refusal: String = ""
## Why the server will not take the summary, known before it answers ("": it should).
var _known_refusal: String = ""
## The server refused to open the round of the game being played.
var _not_at_court: bool = false
## Whether the ĐRL that comes now is this game's to tell.
var _telling: bool = false
## Summaries sent on this connection and not answered yet, and how many were ever sent.
var _unanswered: int = 0
var _sent: int = 0
## The stars held at this level when the game began (StarRules' bits), and what the server said the account holds at each
## level; it has not said anything while `_knows_marks` is false.
var held: int = 0
var _marks: Dictionary = {}
var _knows_marks: bool = false
## Today's challenges as last sent ({id, progress, target, done}), and as they were before the game.
var _challenges: Array = []
var _before: Array = []
var _drl: Dictionary = {}
var _gained: int = 0
## Whether the challenges and the ĐRL came since the game began.
var _heard_challenges: bool = false
var _heard_drl: bool = false


func _init(game_id: String) -> void:
	game = game_id


func bind_net(net: NetClient) -> void:
	_net = net
	if net.round_result.is_connected(_on_round_result):
		return
	net.round_result.connect(_on_round_result)
	net.daily_received.connect(_on_daily)
	net.drl_received.connect(_on_drl)
	net.connected.connect(func() -> void: _unanswered = 0)
	net.disconnected.connect(func() -> void: _knows_marks = false)


## The server told the stars the account holds.
func knows_marks() -> bool:
	return _knows_marks


func marks_at(level: StringName) -> int:
	return int(_marks.get(String(level), 0))


## A game begins on this device; `marks` are the stars held at its level (MatchEntry.marks).
func begin(marks: int = 0) -> void:
	held = marks
	_telling = false
	_not_at_court = false


## A game the server runs begins. What it brings may come before its result does.
func begin_online() -> void:
	begin()
	_summary = {}
	_known_refusal = ""
	_forget()


## Sends the summary of the game that ended; offline nothing is saved. `refusal`: why it will not count, when that is
## known already.
func send(summary: Dictionary, refusal: String = "") -> void:
	_summary = summary
	_known_refusal = refusal
	_forget()
	if _net == null or not _net.is_online():
		_set_saving(Saving.OFFLINE)
		return
	_unanswered += 1
	_ask()


## The server ran the game itself and says whether it kept the result; `refusal` is what is said when it did not.
func ended(saved: bool, refusal: String = UNSAVED) -> void:
	_refusal = refusal
	_set_saving(Saving.SAVED if saved else Saving.REFUSED)


## An answer is still awaited.
func is_waiting() -> bool:
	return _unanswered > 0


## Whether the result on show, or about to be, tells the ĐRL that comes now: the "+N ĐRL" notice then stays away.
func tells_gains() -> bool:
	return _telling and not is_waiting()


## Whether sending the summary again can help: no answer came, or the server could not write it.
func can_retry() -> bool:
	return not _summary.is_empty() and _known_refusal.is_empty() and (saving == Saving.UNCONFIRMED
			or saving == Saving.REFUSED and int(answer.get("reason", -1)) == ServerScores.Refusal.NOT_SAVED)


func retry() -> void:
	if can_retry() and _net.is_online():
		_unanswered = 1
		_ask()


## What to say of the saving; "" once it is saved.
func problem() -> String:
	if not _known_refusal.is_empty():
		return _known_refusal
	return _refusal if saving == Saving.REFUSED else str(SAVING_LINES.get(saving, ""))


## What the game brought: [text, whether it was gained just now], the most telling first; [] until it is saved.
func lines(tells_record: bool = true) -> Array:
	if saving != Saving.SAVED:
		return []
	var record := _record_line() if tells_record else ""
	return [[record, true], _challenge_line(), [_drl_line(), _gained > 0]].filter(func(line: Array) -> bool: return line[0] != "")


## The daily challenges of `game_id` (the pool's and the seasonal events'), by ID.
static func challenges_of(game_id: String) -> Dictionary:
	var out := {}
	var all: Array[DailyChallenge] = DAILY_POOL.challenges.duplicate()
	for event: SeasonalEvent in EVENTS.events:
		if event.challenge != null:
			all.append(event.challenge)
	for challenge in all:
		if challenge.game == game_id:
			out[String(challenge.challenge_id)] = challenge
	return out


func _record_line() -> String:
	var level := str(_summary.get("difficulty", ""))
	if not StringName(level) in MatchEntry.LEVELS:
		return ""
	var level_name: String = MatchEntry.LEVEL_NAMES[StringName(level)]
	var marks := StarRules.marks(StarRules.section_of(game), _summary)
	if marks & ~held:
		return STARS_FORMAT % [level_name, StarRules.COUNT_FORMAT % StarRules.count(marks | held)]
	# The first game at a level is no record to tell.
	var played_before: bool = answer.get("previous") is Dictionary and not (answer.previous as Dictionary).is_empty()
	if SCORE_UNITS.has(game) and played_before and bool(answer.get("new_record", false)):
		return RECORD_FORMAT % [level_name, int(answer.score), SCORE_UNITS[game]]
	return ""


## The challenges this game finished, else how far the first one of this minigame still open is.
func _challenge_line() -> Array:
	if not _heard_challenges:
		return ["", false]
	var done_before := _before.filter(func(row: Dictionary) -> bool: return bool(row.get("done", false))) \
			.map(func(row: Dictionary) -> String: return str(row.get("id", "")))
	var mine := challenges_of(game)
	var finished := 0
	var done := 0
	var open := ""
	for row: Dictionary in _challenges:
		var id := str(row.get("id", ""))
		if bool(row.get("done", false)):
			done += 1
			finished += int(not id in done_before)
		elif open.is_empty() and (mine.has(id) or str(row.get("game", "")) == game):
			# The server's row says what it counts; an older server's does not.
			var metric := StringName(str(row.get("metric", (mine[id] as DailyChallenge).metric if mine.has(id) else &"")))
			open = CHALLENGE_FORMAT % [int(row.get("progress", 0)), int(row.get("target", 0)),
					CHALLENGE_UNITS.get(metric, " " + SCORE_UNITS.get(game, "bi" if game == PoolRules.NPC_GAME_ID else "điểm"))]
	if finished == 0:
		return [open, false]
	return [CHALLENGE_DONE_FORMAT % [done, _challenges.size()] if finished == 1
			else CHALLENGES_DONE_FORMAT % [finished, done, _challenges.size()], true]


func _drl_line() -> String:
	if not _heard_drl:
		return ""
	var next := int(_drl.get("next_milestone", -1))
	var left := next - int(_drl.get("drl", 0))
	# "Lên Năm 2 · áo CLB, áo Đoàn" and "Danh hiệu “Qua môn”" in short.
	var prize := str(_drl.get("next_label", "")).get_slice(" · ", 0).trim_prefix("Danh hiệu ")
	if _gained > 0:
		return GAINED_FORMAT % _gained + ("" if next < 0 else " · " + GOAL_FORMAT % [left, prize])
	if int(_drl.get("minigame_today", 0)) >= int(_drl.get("minigame_cap", 1)):
		return CAPPED
	return "" if next < 0 else GOAL_ALONE_FORMAT % [left, prize]


func _forget() -> void:
	_telling = true
	answer = {}
	_gained = 0
	_before = _challenges
	_heard_challenges = false
	_heard_drl = false


func _ask() -> void:
	_sent += 1
	var mine := _sent
	_set_saving(Saving.WAITING)
	_net.finish_round(game, _summary)
	(Engine.get_main_loop() as SceneTree).create_timer(CONFIRM_SECONDS).timeout.connect(func() -> void:
		if mine == _sent and saving == Saving.WAITING:
			_set_saving(Saving.UNCONFIRMED))


func _set_saving(state: Saving) -> void:
	saving = state
	changed.emit()


## The answer to a round of this game. A round refused when it was opened is told by the answer to its summary.
func _on_round_result(result: Dictionary) -> void:
	if str(result.get("game", "")) != game:
		return
	if int(result.get("reason", -1)) in ServerScores.OPENING_REFUSALS:
		_not_at_court = true
		return
	if _unanswered == 0:
		return
	_unanswered -= 1
	if _unanswered > 0:
		return
	answer = result
	_refusal = REFUSED_AWAY if _not_at_court and int(result.get("reason", -1)) == ServerScores.Refusal.NO_ROUND \
			else REFUSED.get(int(result.get("reason", -1)), REFUSED_OTHER)
	_set_saving(Saving.SAVED if bool(result.get("saved", false)) else Saving.REFUSED)


## While an answer is awaited what comes is of an earlier game: the one on show starts from there.
func _on_daily(state: Dictionary) -> void:
	var list: Variant = state.get("challenges", [])
	_challenges = (list as Array).filter(func(row: Variant) -> bool: return row is Dictionary) if list is Array else []
	if state.get("stars") is Dictionary:
		_knows_marks = true
		_marks = state.stars.get(game, {})
	if is_waiting():
		_before = _challenges
		return
	_heard_challenges = true
	changed.emit()


func _on_drl(state: Dictionary) -> void:
	_drl = state
	if is_waiting():
		return
	_gained += int(state.get("gained", 0))
	_heard_drl = true
	changed.emit()
