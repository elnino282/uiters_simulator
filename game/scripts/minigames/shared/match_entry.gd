class_name MatchEntry
extends RefCounted
## The way into a match against the computer that basketball, head football, badminton, pool and table tennis share
## (PX-12): the level played last on this device (Dễ at first), the stars held at each level (StarRules), and the hints of
## a first match (MatchCoach). Kept in LocalSettings under the game's own section; without settings (tests) nothing is
## remembered.

const LEVELS: Array[StringName] = [&"easy", &"normal", &"hard"]
const LEVEL_NAMES := {&"easy": "Dễ", &"normal": "Vừa", &"hard": "Khó"}
const LEVEL_KEY := "last_level"
const COACHED_KEY := "coached"
const DRILLED_KEY := "drilled"
const MARKS_KEY := "marks_%s"
const LEVEL_UP := "Lên mức %s"
const LEVEL_DOWN := "Thử mức %s"


static func last_level(settings: LocalSettings, section: String) -> StringName:
	var level := StringName(str(settings.value(section, LEVEL_KEY, "easy"))) if settings != null else &"easy"
	return level if level in LEVELS else &"easy"


static func remember(settings: LocalSettings, section: String, level: StringName) -> void:
	if settings != null:
		settings.set_value(section, LEVEL_KEY, String(level))


## Keeps the stars of `summary`'s match on this device (StarRules).
static func keep_marks(settings: LocalSettings, section: String, summary: Dictionary) -> void:
	var won := StarRules.marks(section, summary)
	if settings == null or won == 0:
		return
	var key := MARKS_KEY % summary.get("difficulty", "")
	settings.set_value(section, key, int(settings.value(section, key, 0)) | won)


## The stars held at `level`, as StarRules' bits: the account's in a room (`report` had them from the server), else this
## device's.
static func marks(settings: LocalSettings, section: String, level: StringName, report: GameReport = null) -> int:
	if report != null and report.knows_marks():
		return report.marks_at(level)
	return int(settings.value(section, MARKS_KEY % level, 0)) if settings != null else 0


## The end of a match against the computer (PX-03, PX-20): the line of MatchAdvice, and one press to the next level
## after a win, to an easier one after a loss, or from a loss at Dễ to a short practice (`drill`, named `drill_name`;
## none when the game has none). A win says which star is still open (`report` knows those held before it). `play` starts
## a match at a level.
static func offer_next(result: VersusResult, section: String, summary: Dictionary, report: GameReport, play: Callable, drill := Callable(),
		drill_name: String = "") -> void:
	var lines := PackedStringArray([MatchAdvice.line(section, summary)])
	var won := StarRules.marks(section, summary)
	if won > 0:
		lines.append(StarRules.progress(section, report.held | won))
	result.show_advice("\n".join(lines).strip_edges())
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


## Whether this device has not been through the game's short practice (PX-39): only then does the menu speak of it.
static func is_new_to_drill(settings: LocalSettings, section: String) -> bool:
	return settings != null and not bool(settings.value(section, DRILLED_KEY, false))


static func keep_drilled(settings: LocalSettings, section: String) -> void:
	if settings != null:
		settings.set_value(section, DRILLED_KEY, true)


## Shows `steps` (MatchCoach.begin) over `screen`, under its pause, until each was done once on this device; `low` for a
## side-view game (MatchCoach.low). Returns the hints, or null when none show.
static func coach(screen: Control, settings: LocalSettings, section: String, steps: Array, low: bool = false) -> MatchCoach:
	if settings == null or bool(settings.value(section, COACHED_KEY, false)):
		return null
	var hints := MatchCoach.new()
	screen.add_child(hints)
	for child in screen.get_children():
		if child is VersusPause:
			screen.move_child(hints, child.get_index())
			break
	hints.learned.connect(func() -> void: settings.set_value(section, COACHED_KEY, true))
	hints.low = low
	hints.begin(steps, TouchSettings.is_enabled(settings))
	return hints
