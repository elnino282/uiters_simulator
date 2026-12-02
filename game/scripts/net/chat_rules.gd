class_name ChatRules
extends RefCounted
## Chat rules (G2c, PD-047), applied by the server: a message is cleaned (no control characters, single spaces) and may
## be at most MAX_LENGTH characters; a player may send BURST messages at once and then RATE_PER_SECOND a second on
## average (a RateLimit token bucket, PD-058; owner, 2026-12-01: an emote right after a line must not be refused).
## Blocked words are matched as whole words, ignoring case, and replaced by MASK. Pure functions; ServerChat keeps the
## per-player buckets.

enum Refusal { NONE, EMPTY, TOO_LONG, TOO_FAST, MUTED }

const MAX_LENGTH := 120
const RATE_PER_SECOND := 1.0
const BURST := 3.0
const MASK := "***"
## One word per line, lower case; lines starting with # are comments. The owner edits it.
const BLOCKED_WORDS_PATH := "res://data/chat/blocked_words.txt"
const SYSTEM_NAME := "Hệ thống"
const JOINED_FORMAT := "%s đã vào phòng"
const LEFT_FORMAT := "%s đã rời phòng"

const REFUSAL_TEXT := {
	Refusal.TOO_LONG: "Tin nhắn dài quá 120 ký tự",
	Refusal.TOO_FAST: "Gửi chậm lại: mỗi giây một tin",
}


## The message as it will be checked and shown: control characters dropped, runs of spaces made one, trimmed.
static func clean(text: String) -> String:
	var result := ""
	var space := false
	for c in text:
		var code := c.unicode_at(0)
		if code < 32 or code == 127 or c == " ":
			space = not result.is_empty()
			continue
		if space:
			result += " "
			space = false
		result += c
	return result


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


## Replaces every whole word found in `words` (lower case) by MASK. A word is a run of letters and digits.
static func filter(text: String, words: PackedStringArray) -> String:
	if words.is_empty():
		return text
	var result := ""
	var word := ""
	for c in text + " ":
		if _is_word_char(c):
			word += c
			continue
		if not word.is_empty():
			result += MASK if words.has(word.to_lower()) else word
			word = ""
		result += c
	return result.left(result.length() - 1)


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
