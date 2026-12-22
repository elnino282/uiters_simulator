class_name DialogueFacts
extends RefCounted
## What is known of the player when a conversation starts (PX-32), for DialogueCondition and for the words in braces a
## line may hold. NpcMemory fills it in. A field at its default is not known, and nothing that needs it fits.

const WON := &"won"
const LOST := &"lost"
const DRAWN := &"drawn"

## The period of the day, a name of WallClock.PERIODS.
var period: String = ""
## The year badge (DrlRules.badge_of).
var badge: int = 0
var event_id: StringName = &""
## Days since the last talk with this NPC; -1 when this device remembers none.
var days_away: int = -1
## The latest match, only when it was today or yesterday: WON, LOST or DRAWN, and whether one play decided it.
var match_result: StringName = &""
var match_close: bool = false
## The words a line may name in braces: {day} ("hôm nay", "hôm qua"), {game}, {opponent} (a computer opponent with a name) and
## {year}. One that is not known is missing here.
var words: Dictionary[String, String] = {}


## `text` with its words filled in; "" when one of them is not known.
func fill(text: String) -> String:
	var filled := text.format(words)
	return "" if filled.contains("{") else filled


## `line` as it is said: a copy with the words filled in, or the authored line itself when it holds none.
func spoken(line: DialogueLine) -> DialogueLine:
	if not line.text.contains("{"):
		return line
	var said := line.duplicate() as DialogueLine
	said.text = fill(line.text)
	return said


## Tells lines apart in NpcMemory. The same line about another opponent or game is a new one; about the same match a day
## later it is not.
func key(text: String) -> int:
	var lasting := words.duplicate()
	lasting.erase("day")
	return text.format(lasting).hash()
