class_name RoomRules
extends RefCounted
## Room rules shared by the server and the room screen (G2b, PD-047): the shared room "UIT", private rooms with a
## 6-character code, at most 20 players, and the display name a player types before joining. Pure functions.

enum Refusal { NONE, BAD_NAME, BAD_CODE, NO_SUCH_ROOM, FULL, NOT_LOGGED_IN }

const PUBLIC_CODE := "UIT"
const CODE_LENGTH := 6
## No I, O, 0 or 1: they are easy to confuse when a code is read aloud or typed.
const CODE_ALPHABET := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
const MAX_PLAYERS := 20
const NAME_MIN := 2
const NAME_MAX := 16

const REFUSAL_TEXT := {
	Refusal.BAD_NAME: "Tên cần 2–16 ký tự: chữ, số, khoảng trắng",
	Refusal.BAD_CODE: "Mã phòng gồm 6 ký tự",
	Refusal.NO_SUCH_ROOM: "Không có phòng nào mang mã này",
	Refusal.FULL: "Phòng đã đủ 20 người",
	Refusal.NOT_LOGGED_IN: "Cần đăng nhập trước khi vào phòng",
}

static var _name_pattern: RegEx


## A new private code that `taken` (codes in use) does not contain.
static func new_code(rng: RandomNumberGenerator, taken: Dictionary) -> String:
	while true:
		var code := ""
		for i in CODE_LENGTH:
			code += CODE_ALPHABET[rng.randi_range(0, CODE_ALPHABET.length() - 1)]
		if not taken.has(code):
			return code
	return ""


## What the player typed, as a code: upper case, spaces and dashes removed.
static func normalize_code(text: String) -> String:
	return text.to_upper().replace(" ", "").replace("-", "").strip_edges()


## Only characters a code can contain, at most CODE_LENGTH of them (for the code boxes while typing).
static func filter_code(text: String) -> String:
	var result := ""
	for c in normalize_code(text):
		if CODE_ALPHABET.contains(c) and result.length() < CODE_LENGTH:
			result += c
	return result


static func is_private_code(code: String) -> bool:
	return code.length() == CODE_LENGTH and filter_code(code) == code


## The name as it will be shown: trimmed, inner runs of spaces collapsed to one.
static func clean_name(text: String) -> String:
	var parts := text.strip_edges().split(" ", false)
	return " ".join(parts)


## 2–16 characters of letters (Vietnamese included), digits and single spaces.
static func is_valid_name(text: String) -> bool:
	var name := clean_name(text)
	if name.length() < NAME_MIN or name.length() > NAME_MAX:
		return false
	if _name_pattern == null:
		_name_pattern = RegEx.create_from_string("^[\\p{L}\\p{N} ]+$")
	return _name_pattern.search(name) != null


## Why a join is refused, or NONE.
static func check_join(name: String, room_exists: bool, members: int, capacity: int = MAX_PLAYERS) -> Refusal:
	if not is_valid_name(name):
		return Refusal.BAD_NAME
	if not room_exists:
		return Refusal.NO_SUCH_ROOM
	if members >= capacity:
		return Refusal.FULL
	return Refusal.NONE


static func refusal_text(reason: Refusal) -> String:
	return REFUSAL_TEXT.get(reason, "")
