class_name PianoLibrary
extends RefCounted
## What the song list (PianoMenu) keeps between two visits: the song, difficulty and order chosen, the best letter of every
## song known so far and the favourite songs (PianoWiring saves those on this device). find() picks and orders the songs
## to show. No nodes.

## A song became a favourite or stopped being one.
signal favourites_changed

## DEFAULT is PianoChart.SONG_IDS' order, to which new songs are added at the end.
enum Order { DEFAULT, NEWEST, TITLE }

## The composer of a song whose composer nobody knows (tools/piano_song.py): not worth showing.
const UNKNOWN_COMPOSER := "Chưa rõ"
## Plain letter → the lower-case Vietnamese (and a few European) letters found by typing it.
const MARKED: Dictionary[String, String] = {
	"a": "àáảãạăằắẳẵặâầấẩẫậäå",
	"c": "ç",
	"d": "đ",
	"e": "èéẻẽẹêềếểễệë",
	"i": "ìíỉĩịïî",
	"n": "ñ",
	"o": "òóỏõọôồốổỗộơờớởỡợöø",
	"u": "ùúủũụưừứửữựüû",
	"y": "ỳýỷỹỵ",
}
const COMBINING_FIRST := 0x300
const COMBINING_LAST := 0x36f

static var _plain: Dictionary[String, String] = {}

## The song chosen last ("" before the first visit).
var song_id: StringName = &""
var difficulty: StringName = PianoChart.DIFFICULTIES[0]
var order: Order = Order.DEFAULT
var favourites: Array[StringName] = []
## Board key → the best letter known (the session's plays and the server's answers).
var letters: Dictionary[String, String] = {}


func is_favourite(id: StringName) -> bool:
	return favourites.has(id)


func set_favourite(id: StringName, on: bool) -> void:
	if on == is_favourite(id):
		return
	if on:
		favourites.append(id)
	else:
		favourites.erase(id)
	favourites_changed.emit()


## A play was graded `letter`: kept when it beats the letter known.
func note_play(board_key: String, letter: String) -> void:
	var known := PianoRules.LETTERS.find(letters.get(board_key, ""))
	if known < 0 or PianoRules.LETTERS.find(letter) < known:
		letters[board_key] = letter


## The indexes in `charts` of the songs to show, in order: those whose title or composer holds every word of `query`
## (marks and case do not matter) and, with `favourites_only`, that are favourites.
func find(charts: Array[PianoChart], query: String, favourites_only: bool) -> PackedInt32Array:
	var words := fold(query).split(" ", false)
	var found: Array[int] = []
	for index in charts.size():
		var chart := charts[index]
		if favourites_only and not is_favourite(chart.song_id):
			continue
		var text := fold("%s %s" % [chart.title, composer_of(chart)])
		if Array(words).all(func(word: String) -> bool: return text.contains(word)):
			found.append(index)
	match order:
		Order.NEWEST:
			found.reverse()
		Order.TITLE:
			found.sort_custom(func(a: int, b: int) -> bool:
				return fold(charts[a].title).naturalnocasecmp_to(fold(charts[b].title)) < 0)
	return PackedInt32Array(found)


## Who made the song, or "" when nobody knows.
static func composer_of(chart: PianoChart) -> String:
	return "" if chart.composer == UNKNOWN_COMPOSER else chart.composer


## `text` in lower case without its marks: "Nơi Này" → "noi nay".
static func fold(text: String) -> String:
	if _plain.is_empty():
		for letter in MARKED:
			for marked in MARKED[letter]:
				_plain[marked] = letter
	var result := ""
	for c in text.to_lower():
		var code := c.unicode_at(0)
		if code < COMBINING_FIRST or code > COMBINING_LAST:  # an input method may send a letter and its mark apart
			result += _plain.get(c, c)
	return result
