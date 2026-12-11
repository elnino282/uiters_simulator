class_name ChatRules
extends RefCounted
## Chat rules (G2c, PD-047), applied by the server: a message is cleaned (no control characters, single spaces) and may
## be at most MAX_LENGTH characters; a player may send BURST messages at once and then RATE_PER_SECOND a second on
## average (a RateLimit token bucket, PD-058; owner, 2026-12-01: an emote right after a line must not be refused).
## Blocked words are matched as whole words on a folded copy of the message (fold: no case, diacritics, hidden characters,
## look-alike letters, dots between letters or stretched letters) and replaced by MASK. Pure functions; ServerChat keeps
## the per-player buckets.

enum Refusal { NONE, EMPTY, TOO_LONG, TOO_FAST, MUTED }

const MAX_LENGTH := 120
const RATE_PER_SECOND := 1.0
const BURST := 3.0
const MASK := "***"
## The code point that joins two emoji into one (👩‍🎓), and those that change the one before them: the emoji variation
## selector, the keycap, the skin tones and the combining marks.
const JOINER := 0x200D
const VARIATION := 0xFE0F
const KEYCAP := 0x20E3
## The override that draws what follows right to left (U+202E + "kcuf" reads "fuck"); clean() writes it out in that order.
const RIGHT_TO_LEFT := 0x202E
## Vietnamese vowels: the plain letter and the five tones (grave, acute, hook, tilde, dot below), lower and upper case,
## with the plain letter and the mark it carries. clean() composes a letter typed as separate marks; fold() drops them.
const VOWELS := [
	["aàáảãạ", "AÀÁẢÃẠ", "a", 0], ["ăằắẳẵặ", "ĂẰẮẲẴẶ", "a", 0x306], ["âầấẩẫậ", "ÂẦẤẨẪẬ", "a", 0x302],
	["eèéẻẽẹ", "EÈÉẺẼẸ", "e", 0], ["êềếểễệ", "ÊỀẾỂỄỆ", "e", 0x302], ["iìíỉĩị", "IÌÍỈĨỊ", "i", 0],
	["oòóỏõọ", "OÒÓỎÕỌ", "o", 0], ["ôồốổỗộ", "ÔỒỐỔỖỘ", "o", 0x302], ["ơờớởỡợ", "ƠỜỚỞỠỢ", "o", 0x31B],
	["uùúủũụ", "UÙÚỦŨỤ", "u", 0], ["ưừứửữự", "ƯỪỨỬỮỰ", "u", 0x31B], ["yỳýỷỹỵ", "YỲÝỶỸỴ", "y", 0],
]
const TONES := [0x300, 0x301, 0x309, 0x303, 0x323]
## Breve, circumflex, horn and the short stroke that makes d into đ.
const MODIFIERS := [0x306, 0x302, 0x31B, 0x335]
## Cyrillic and Greek letters drawn like Latin ones ("fuсk" with a Cyrillic с), by case: Η is H but η is n.
const LOOKALIKES := {
	"А": "a", "В": "b", "Е": "e", "Ѕ": "s", "І": "i", "Ј": "j", "К": "k", "М": "m", "Н": "h", "О": "o", "Р": "p",
	"С": "c", "Т": "t", "У": "y", "Х": "x", "Ү": "y", "а": "a", "в": "b", "е": "e", "ѕ": "s", "і": "i", "ј": "j",
	"к": "k", "м": "m", "н": "h", "о": "o", "р": "p", "с": "c", "т": "t", "у": "y", "х": "x", "ү": "y", "һ": "h",
	"ԁ": "d", "Α": "a", "Β": "b", "Ε": "e", "Ζ": "z", "Η": "h", "Ι": "i", "Κ": "k", "Μ": "m", "Ν": "n", "Ο": "o",
	"Ρ": "p", "Τ": "t", "Υ": "y", "Χ": "x", "α": "a", "β": "b", "γ": "y", "ε": "e", "ι": "i", "κ": "k", "μ": "u",
	"ν": "v", "ο": "o", "ρ": "p", "τ": "t", "υ": "u", "χ": "x", "ω": "w",
}
## One word per line, lower case; lines starting with # are comments. The owner edits it.
const BLOCKED_WORDS_PATH := "res://data/chat/blocked_words.txt"
const SYSTEM_NAME := "Hệ thống"
const JOINED_FORMAT := "%s đã vào phòng"
const LEFT_FORMAT := "%s đã rời phòng"

const REFUSAL_TEXT := {
	Refusal.TOO_LONG: "Tin nhắn dài quá 120 ký tự",
	Refusal.TOO_FAST: "Gửi chậm lại: mỗi giây một tin",
}

## A letter's code -> Vector3i(plain letter, modifier, tone), and back; built from VOWELS on first use.
static var _parts := {}
static var _letters := {}


## The message as it will be checked and shown: hidden characters dropped (_shown), Vietnamese letters typed as separate
## marks composed, control characters dropped, runs of spaces made one, trimmed.
static func clean(text: String) -> String:
	var result := ""
	var space := false
	for c in _composed(_shown(text)):
		var code := c.unicode_at(0)
		if code < 32 or code == 127 or c == " ":
			space = not result.is_empty()
			continue
		if space:
			result += " "
			space = false
		result += c
	return result


## `text` without the characters that draw nothing (_is_hidden), except a joiner between two emoji (👩‍🎓); what a
## right-to-left override covers is written in the order it is drawn.
static func _shown(text: String) -> String:
	var result := ""
	var index := 0
	while index < text.length():
		var code := text.unicode_at(index)
		if code == RIGHT_TO_LEFT:
			var end := index + 1
			while end < text.length() and not (text.unicode_at(end) >= 0x202A and text.unicode_at(end) <= 0x202E):
				end += 1
			result += _reversed(_shown(text.substr(index + 1, end - index - 1)))
			index = end
			continue
		var kept := code == JOINER and not result.is_empty() and _is_emoji(result.unicode_at(result.length() - 1)) \
				and index + 1 < text.length() and _is_emoji(text.unicode_at(index + 1))
		if kept or not _is_hidden(code):
			result += text[index]
		index += 1
	return result


## The zero-width spaces and marks, the direction embeddings and overrides, the word joiner and invisible operators,
## and the byte order mark.
static func _is_hidden(code: int) -> bool:
	return (code >= 0x200B and code <= 0x200F) or (code >= 0x202A and code <= 0x202E) \
			or (code >= 0x2060 and code <= 0x2064) or code == 0xFEFF


static func _is_emoji(code: int) -> bool:
	return (code >= 0x1F000 and code <= 0x1FAFF) or (code >= 0x2190 and code <= 0x2BFF) \
			or code in [0xA9, 0xAE, 0x203C, 0x2049, 0x2122, 0x2139, 0x3030, 0x303D, 0x3297, 0x3299, VARIATION, KEYCAP]


## `text` back to front, an emoji or a letter with its marks kept whole.
static func _reversed(text: String) -> String:
	var parts := PackedStringArray()
	for index in text.length():
		if index > 0 and _joined(text, index):
			parts[parts.size() - 1] += text[index]
		else:
			parts.append(text[index])
	parts.reverse()
	return "".join(parts)


## `text` with each Vietnamese letter typed as a letter and combining marks (o + ̂ + ̀) made the one character (ồ).
## Written out because Godot has no Unicode normalisation.
static func _composed(text: String) -> String:
	_build_tables()
	var result := ""
	var index := 0
	while index < text.length():
		var code := text.unicode_at(index)
		var parts: Vector3i = _parts.get(code, Vector3i(code, 0, 0))
		var end := index + 1
		while end < text.length():
			var next := _with_mark(parts, text.unicode_at(end))
			if next == parts or not _letters.has(next):
				break
			parts = next
			end += 1
		result += String.chr(_letters[parts]) if end > index + 1 else text[index]
		index = end
	return result


## `parts` with `mark` added, or unchanged if the mark is not a free modifier or tone.
static func _with_mark(parts: Vector3i, mark: int) -> Vector3i:
	if mark in MODIFIERS and parts.y == 0:
		return Vector3i(parts.x, mark, parts.z)
	if mark in TONES and parts.z == 0:
		return Vector3i(parts.x, parts.y, mark)
	return parts


static func _build_tables() -> void:
	if not _parts.is_empty():
		return
	for row: Array in VOWELS:
		for upper in 2:
			var letters: String = row[upper]
			var plain: String = row[2].to_upper() if upper else row[2]
			for tone in letters.length():
				var parts := Vector3i(plain.unicode_at(0), row[3], 0 if tone == 0 else TONES[tone - 1])
				_parts[letters.unicode_at(tone)] = parts
				_letters[parts] = letters.unicode_at(tone)
	for pair in [["đ", "d"], ["Đ", "D"]]:
		var parts := Vector3i(pair[1].unicode_at(0), MODIFIERS[3], 0)
		_parts[pair[0].unicode_at(0)] = parts
		_letters[parts] = pair[0].unicode_at(0)


## The key `text` is compared by, shared by the chat filter and the name check: lower case, without diacritics
## (`keep_marks` keeps the Vietnamese ones and đ), Cyrillic and Greek look-alikes as Latin letters, hidden characters,
## dots between letters ("f.u.c.k") and a letter typed several times in a row ("đmmm") dropped. Words are joined by one
## space; other characters are dropped. fold("Нệ  Thống") is "he thong".
static func fold(text: String, keep_marks: bool = false) -> String:
	var key := ""
	for word: Dictionary in _words(text):
		var part: String = word.kept if keep_marks else word.bare
		if key.is_empty() or word.dotted:
			key = _joined_once(key, part)
		else:
			key += " " + part
	return key


## The words of `text` (runs of letters and digits; hidden characters inside one are skipped), each with where it starts
## and ends in `text`, its folded letters without marks (bare) and with them (kept), and whether only dots stand between
## it and the word before (dotted).
static func _words(text: String) -> Array[Dictionary]:
	_build_tables()
	var words: Array[Dictionary] = []
	var word := {}
	var dots := false
	var index := 0
	while index < text.length():
		var c := text[index]
		if _is_hidden(c.unicode_at(0)):
			index += 1
			continue
		if not _is_word_char(c):
			if not word.is_empty():
				words.append(word)
				word = {}
				dots = true
			dots = dots and c == "."
			index += 1
			continue
		var parts: Vector3i = _parts.get(c.unicode_at(0), Vector3i(c.unicode_at(0), 0, 0))
		var end := index + 1
		while end < text.length() and (_is_mark(text.unicode_at(end)) or _is_hidden(text.unicode_at(end))):
			parts = _with_mark(parts, text.unicode_at(end))
			end += 1
		var letter := String.chr(parts.x)
		letter = LOOKALIKES.get(letter, letter.to_lower())
		var marked: int = _letters.get(Vector3i(letter.unicode_at(0), parts.y, parts.z), letter.unicode_at(0))
		if word.is_empty():
			word = {"from": index, "to": end, "bare": "", "kept": "", "dotted": dots}
			dots = false
		word.to = end
		word.bare = _joined_once(word.bare, letter)
		word.kept = _joined_once(word.kept, String.chr(marked))
		index = end
	if not word.is_empty():
		words.append(word)
	return words


static func _is_mark(code: int) -> bool:
	return code >= 0x300 and code <= 0x36F


## `head` + `tail`, the first letter of `tail` dropped if `head` ends with it.
static func _joined_once(head: String, tail: String) -> String:
	if not head.is_empty() and not tail.is_empty() and head[head.length() - 1] == tail[0]:
		return head + tail.substr(1)
	return head + tail


## The start of `text` that fits in `limit` characters without cutting an emoji in two. Written out instead of asking
## the TextServer: the Web build ships without the tables it needs.
static func fit(text: String, limit: int) -> String:
	if text.length() <= limit:
		return text
	var cut := maxi(limit, 0)
	while cut > 0 and _joined(text, cut):
		cut -= 1
	return text.left(cut)


## Whether the characters before and at `index` draw as one.
static func _joined(text: String, index: int) -> bool:
	var code := text.unicode_at(index)
	if code in [JOINER, VARIATION, KEYCAP] or (code >= 0x1F3FB and code <= 0x1F3FF) or (code >= 0x300 and code <= 0x36F) \
			or text.unicode_at(index - 1) == JOINER:
		return true
	if not _is_flag_letter(code):
		return false
	var before := 0
	while before < index and _is_flag_letter(text.unicode_at(index - 1 - before)):
		before += 1
	return before % 2 == 1


static func _is_flag_letter(code: int) -> bool:
	return code >= 0x1F1E6 and code <= 0x1F1FF


## Checks a cleaned message's content (ServerChat applies the rate: TOO_FAST).
static func check(text: String) -> Refusal:
	if text.is_empty():
		return Refusal.EMPTY
	if text.length() > MAX_LENGTH:
		return Refusal.TOO_LONG
	return Refusal.NONE


## Whether a system line is a join or leave line ("X đã vào phòng"), which players may hide (chat settings).
static func is_presence_line(text: String) -> bool:
	return text.ends_with(JOINED_FORMAT.trim_prefix("%s")) or text.ends_with(LEFT_FORMAT.trim_prefix("%s"))


static func refusal_text(reason: Refusal) -> String:
	return REFUSAL_TEXT.get(reason, "")


## Replaces every blocked word of `words` by MASK, compared folded (fold): a listed word without diacritics ("vl") also
## catches its accented, look-alike, dotted ("v.l") and stretched ("vlll") forms; one with diacritics ("lồn") only forms
## with the same diacritics, so "lon bia" and "đi học" stay. The mask covers the word's own characters, dots included.
static func filter(text: String, words: PackedStringArray) -> String:
	if words.is_empty():
		return text
	var bare := {}
	var kept := {}
	var longest := 0
	for blocked in words:
		var key := fold(blocked)
		var marked := fold(blocked, true)
		if key == marked:
			bare[key] = true
		else:
			kept[marked] = true
		longest = maxi(longest, blocked.length())
	var found := _words(text)
	var result := ""
	var copied := 0
	var first := 0
	while first < found.size():
		var last := _blocked_end(found, first, bare, kept, longest)
		if last < 0:
			first += 1
			continue
		result += text.substr(copied, found[first].from - copied) + MASK
		copied = found[last].to
		first = last + 1
	return result + text.substr(copied)


## The last of the words from `first` on, joined by dots only, that together make the longest blocked word; -1 if none.
static func _blocked_end(found: Array[Dictionary], first: int, bare: Dictionary, kept: Dictionary, longest: int) -> int:
	var end := -1
	var plain := ""
	var marked := ""
	for index in range(first, mini(found.size(), first + longest)):
		if index > first and not found[index].dotted:
			break
		plain = _joined_once(plain, found[index].bare)
		marked = _joined_once(marked, found[index].kept)
		if bare.has(plain) or kept.has(marked):
			end = index
	return end


static func load_words(path: String = BLOCKED_WORDS_PATH) -> PackedStringArray:
	var words := PackedStringArray()
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_warning("ChatRules: no blocked word list at " + path)
		return words
	while not file.eof_reached():
		var line := file.get_line().strip_edges().to_lower()
		if not line.is_empty() and not line.begins_with("#"):
			words.append(line)
	return words


static func _is_word_char(c: String) -> bool:
	return c.to_lower() != c.to_upper() or c.is_valid_int()
