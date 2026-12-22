class_name MatchEntry
extends RefCounted
## The way into a match against the computer that basketball, head football, badminton, pool and table tennis share
## (PX-12): the level played last on this device (Dễ at first), what the player reached at each level, and the hints of
## a first match (MatchCoach). Kept in LocalSettings under the game's own section; without settings (tests) nothing is
## remembered.

const LEVELS: Array[StringName] = [&"easy", &"normal", &"hard"]
const LEVEL_NAMES := {&"easy": "Dễ", &"normal": "Vừa", &"hard": "Khó"}
const LEVEL_KEY := "last_level"
const COACHED_KEY := "coached"
const WON := "đã thắng"
const STARS := "%d sao"
const LEVEL_UP := "Lên mức %s"
const LEVEL_DOWN := "Thử mức %s"


static func last_level(settings: LocalSettings, section: String) -> StringName:
	var level := StringName(str(settings.value(section, LEVEL_KEY, "easy"))) if settings != null else &"easy"
	return level if level in LEVELS else &"easy"


static func remember(settings: LocalSettings, section: String, level: StringName) -> void:
	if settings != null:
		settings.set_value(section, LEVEL_KEY, String(level))


## Keeps that the player beat `summary`'s level (a match screen's report).
static func keep_win(settings: LocalSettings, section: String, summary: Dictionary) -> void:
	if settings != null and int(summary.get("winner", -1)) == int(summary.get("my_team", -2)):
		settings.set_value(section, "won_%s" % summary.get("difficulty", ""), true)


## The stars this device holds for `level` (badminton and pool give them).
static func stars(settings: LocalSettings, section: String, level: StringName) -> int:
	return int(settings.value(section, "stars_%s" % level, 0)) if settings != null else 0


## What the player reached at `level`: its stars (badminton and pool keep them), else that it was beaten, else "".
static func mark(settings: LocalSettings, section: String, level: StringName) -> String:
	if settings == null:
		return ""
	var held := stars(settings, section, level)
	if held > 0:
		return STARS % held
	return WON if bool(settings.value(section, "won_%s" % level, false)) else ""


## The end of a match against the computer (PX-03, PX-20): the line of MatchAdvice, and one press to the next level
## after a win, to an easier one after a loss, or from a loss at Dễ to a short practice (`drill`, named `drill_name`;
## none when the game has none). `play` starts a match at a level.
static func offer_next(result: VersusResult, section: String, summary: Dictionary, play: Callable, drill := Callable(),
		drill_name: String = "") -> void:
	result.show_advice(MatchAdvice.line(section, summary))
	var at := LEVELS.find(StringName(str(summary.get("difficulty", ""))))
	var winner := int(summary.get("winner", -1))
	if at < 0 or winner < 0:
		return
	if winner == int(summary.get("my_team", 0)):
		if at + 1 < LEVELS.size():
			result.offer(LEVEL_UP % LEVEL_NAMES[LEVELS[at + 1]], play.bind(LEVELS[at + 1]))
	elif at > 0:
		result.offer(LEVEL_DOWN % LEVEL_NAMES[LEVELS[at - 1]], play.bind(LEVELS[at - 1]))
	elif drill.is_valid():
		result.offer(drill_name, drill)


## Shows `steps` (MatchCoach.begin) over `screen`, under its pause, until each was done once on this device.
static func coach(screen: Control, settings: LocalSettings, section: String, steps: Array) -> void:
	if settings == null or bool(settings.value(section, COACHED_KEY, false)):
		return
	var hints := MatchCoach.new()
	screen.add_child(hints)
	for child in screen.get_children():
		if child is VersusPause:
			screen.move_child(hints, child.get_index())
			break
	hints.learned.connect(func() -> void: settings.set_value(section, COACHED_KEY, true))
	hints.begin(steps, TouchSettings.is_enabled(settings))
