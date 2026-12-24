class_name NpcMemory
extends RefCounted
## What the NPCs know and remember of the player (PX-32): when each last talked with them, the lines they heard and
## their latest match, kept on this device per account (LocalSettings, never the server), and what the server last said
## of their year and the running event. DialogueRunner reads it as DialogueFacts; NpcTalkWiring feeds it.
## Before the account is known (offline, or its state has not arrived) it is kept for the session only.

const SECTION := "npc"
const KEY_FORMAT := "account_%s"
const NPC_PREFIX := "npc_"
## Heard lines kept per NPC, the oldest dropped first: more than any NPC has lines.
const MAX_HEARD := 64
## The mode of a match against the computer in a match summary.
const COMPUTER_MODE := "npc_1v1"
## What the minigames with matches are called in a line's {game}.
const GAME_NAMES: Dictionary[StringName, String] = {&"basketball": "bóng rổ", &"football": "bóng đá",
		&"badminton": "cầu lông", &"pool": "bida", &"pingpong": "bóng bàn"}
## A win by at most this much was close: one basket, one goal, the two points a rally game must be won by. Pool's score
## does not say how close a rack was.
const CLOSE_MARGIN: Dictionary[StringName, int] = {&"basketball": 3, &"football": 1, &"badminton": 2, &"pingpong": 2}
const DAY_WORDS: PackedStringArray = ["hôm nay", "hôm qua"]

## Unset: nothing outlives the session.
var settings: LocalSettings
## Unix time (the shell gives the HUD clock's, so an NPC and the clock never disagree).
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
## The year badge the server last sent; 0 when not known.
var badge: int = 0
var _event: StringName = &""
var _event_day: int = -1
var _account: String = ""
## The account's part: {talks: {npc: Unix time}, heard: {npc: keys, the oldest first}, match: {game, result, close,
## opponent, at}}.
var _kept: Dictionary = {}


## The account that plays from now on, by its student number (only a digest of it is kept); "" while not known.
func use_account(mssv: String) -> void:
	var account := "" if mssv.is_empty() else mssv.sha256_text().left(16)
	if account == _account:
		return
	_account = account
	_kept = {}
	if settings != null and not account.is_empty():
		var saved: Variant = settings.value(SECTION, KEY_FORMAT % account, {})
		if saved is Dictionary:
			_kept = saved


## The event the server runs today ("" for none). It does not say when the day ends, so tomorrow it is not known.
func set_event(event_id: StringName) -> void:
	_event = event_id
	_event_day = _today()


## A finished match of `game` (a GAME_NAMES key), from the summary its result screen shows.
func note_match(game: StringName, summary: Dictionary) -> void:
	var me := int(summary.get("my_team", -1))
	if not GAME_NAMES.has(game) or me < 0:
		return
	var winner := int(summary.get("winner", -1))
	var score: Array = summary.get("score", [0, 0])
	var margin := int(score[me]) - int(score[1 - me])
	# Only a match against the computer is always played to its end; a friend may have left.
	var computer := str(summary.get("mode", "")) == COMPUTER_MODE
	var opponent := str(summary.get("opponent", "")) if computer else ""
	_kept["match"] = {"game": String(game), "at": int(clock.call()),
			"result": String(DialogueFacts.DRAWN if winner < 0 else (DialogueFacts.WON if winner == me else DialogueFacts.LOST)),
			"close": computer and margin > 0 and margin <= CLOSE_MARGIN.get(game, 0),
			# Table tennis calls its computer by the level ("Vừa"): not a name.
			"opponent": opponent if opponent != str(summary.get("level_name", "")) else ""}
	_save()


## What is known as a conversation with `npc` starts.
func facts_for(npc: StringName) -> DialogueFacts:
	var facts := DialogueFacts.new()
	var today := _today()
	facts.period = WallClock.period_of(int(WallClock.vn_now(int(clock.call())).hour))
	facts.badge = badge
	if badge >= 1 and badge <= DrlRules.MAX_YEAR:
		facts.words["year"] = str(badge)
	if _event_day == today:
		facts.event_id = _event
	var talks := _part("talks")
	if talks.has(String(npc)):
		facts.days_away = maxi(today - DailyRules.day_of(_time(talks[String(npc)])), 0)
	var last := _part("match")
	var ago := today - DailyRules.day_of(_time(last.get("at")))
	if ago < 0 or ago >= DAY_WORDS.size() or not GAME_NAMES.has(StringName(str(last.get("game", "")))):
		return facts
	facts.match_result = StringName(str(last.get("result", "")))
	facts.match_close = last.get("close") is bool and last.close
	facts.words["day"] = DAY_WORDS[ago]
	facts.words["game"] = GAME_NAMES[StringName(str(last.game))]
	if not str(last.get("opponent", "")).is_empty():
		facts.words["opponent"] = str(last.opponent)
	return facts


## Which of `keys` (DialogueFacts.key) `npc` says next: the first never heard, else the one heard longest ago. So no line
## comes back before every other line that fits has been heard.
func pick(npc: StringName, keys: Array[int]) -> int:
	var heard := _heard_from(npc)
	var best := 0
	for i in keys.size():
		if heard.find(keys[i]) < heard.find(keys[best]):
			best = i
	return best


## The player talks with `npc` now and hears the lines `keys`. Signs and doors are not remembered.
func note_talk(npc: StringName, keys: Array[int] = []) -> void:
	if not String(npc).begins_with(NPC_PREFIX):
		return
	var talks := _part("talks")
	talks[String(npc)] = int(clock.call())
	_kept["talks"] = talks
	var all := _part("heard")
	var heard := _heard_from(npc)
	for key in keys:
		heard.erase(key)
		heard.append(key)
	all[String(npc)] = heard.slice(-MAX_HEARD)
	_kept["heard"] = all
	_save()


func _today() -> int:
	return DailyRules.day_of(int(clock.call()))


func _part(name: String) -> Dictionary:
	var part: Variant = _kept.get(name, {})
	return part if part is Dictionary else {}


func _heard_from(npc: StringName) -> Array:
	var heard: Variant = _part("heard").get(String(npc))
	return heard if heard is Array else []


## A Unix time read from the settings file, 0 for anything else.
static func _time(value: Variant) -> int:
	return int(value) if value is int or value is float else 0


func _save() -> void:
	if settings != null and not _account.is_empty():
		settings.set_value(SECTION, KEY_FORMAT % _account, _kept)
