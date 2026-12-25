class_name RoomRules
extends RefCounted
## Room rules shared by the server and the room screen (G2b, PD-047): the shared room "UIT", private rooms with a
## 6-character code, at most 20 players, and the display name a player types before joining. When "UIT" is full the
## shared room continues in "UIT2", "UIT3"… (public_code): a player asks for the shared room and the server picks the
## first one with a free place where no other member has the player's name (is_taken: a second "Huy" lands in "UIT2").
## The server also refuses a name with a blocked word, posing as the chat's system sender or mixing Latin letters with
## look-alike Cyrillic or Greek ones (is_allowed_name, SEC-04), and, as NAME_TAKEN, a name another member of a private
## room (or of every shared room) already has. Pure functions.

## NAME_TAKEN is last so the values before it keep their numbers.
enum Refusal { NONE, BAD_NAME, BAD_CODE, NO_SUCH_ROOM, FULL, NOT_LOGGED_IN, NAME_TAKEN }

const PUBLIC_CODE := "UIT"
const CODE_LENGTH := 6
## No I, O, 0 or 1: they are easy to confuse when a code is read aloud or typed.
const CODE_ALPHABET := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
const MAX_PLAYERS := 20
## How many shared rooms there can be at once ("UIT" and its overflow rooms).
const MAX_PUBLIC_ROOMS := 10
const NAME_MIN := 2
const NAME_MAX := 16

const REFUSAL_TEXT := {
	Refusal.BAD_NAME: "Tên cần 2–16 ký tự: chữ, số, khoảng trắng",
	Refusal.BAD_CODE: "Mã phòng gồm 6 ký tự",
	Refusal.NO_SUCH_ROOM: "Không có phòng nào mang mã này",
	Refusal.FULL: "Phòng đã đủ 20 người",
	Refusal.NOT_LOGGED_IN: "Cần đăng nhập trước khi vào phòng",
	Refusal.NAME_TAKEN: "Tên đã có người dùng trong phòng",
}
## What BAD_NAME means for a name of the right form: the server refused it by is_allowed_name (the client has no word list).
const NOT_ALLOWED_TEXT := "Tên có từ cấm hoặc giả tên Hệ thống"
const MIXED_TEXT := "Tên không được trộn chữ Latin với chữ Kirin, Hy Lạp"

static var _name_pattern: RegEx


## A new private code that `taken` (codes in use) does not contain, from cryptographic random bytes (SEC-L4: a
## RandomNumberGenerator's next codes can be worked out from a few seen ones). 32 letters divide 256, so every letter
## is equally likely.
static func new_code(taken: Dictionary) -> String:
	var crypto := Crypto.new()
	while true:
		var code := ""
		for byte in crypto.generate_random_bytes(CODE_LENGTH):
			code += CODE_ALPHABET[byte % CODE_ALPHABET.length()]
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


## The code of the shared room number `number` (from 1): "UIT", "UIT2", "UIT3"…
static func public_code(number: int) -> String:
	return PUBLIC_CODE if number <= 1 else PUBLIC_CODE + str(number)


## Which shared room `code` names (1 for "UIT"); 0 for anything else. No private code can look like one: private
## codes have six characters and never the letter I.
static func public_number(code: String) -> int:
	if code == PUBLIC_CODE:
		return 1
	var rest := code.trim_prefix(PUBLIC_CODE)
	return int(rest) if code.begins_with(PUBLIC_CODE) and rest.length() < 10 and rest.is_valid_int() and int(rest) >= 2 and str(int(rest)) == rest else 0


static func is_public(code: String) -> bool:
	return public_number(code) > 0


static func is_private_code(code: String) -> bool:
	return code.length() == CODE_LENGTH and filter_code(code) == code


## The name as it will be shown: trimmed, inner runs of spaces collapsed to one.
static func clean_name(text: String) -> String:
	var parts := text.strip_edges().split(" ", false)
	return " ".join(parts)


## 2–16 characters of letters (Vietnamese included), digits and single spaces, none of them one that draws nothing
## (ChatRules.has_hidden: the Hangul fillers are letters, so "ㅤㅤㅤ" would be an invisible name, SEC-M11).
static func is_valid_name(text: String) -> bool:
	var name := clean_name(text)
	if name.length() < NAME_MIN or name.length() > NAME_MAX or ChatRules.has_hidden(name):
		return false
	if _name_pattern == null:
		_name_pattern = RegEx.create_from_string("^[\\p{L}\\p{N} ]+$")
	return _name_pattern.search(name) != null


## Whether `name` has none of the blocked `words` (matched as in chat, ChatRules.filter), is not the chat's system
## sender written another way (its fold, ChatRules.fold: no case or diacritics, Cyrillic and Greek look-alikes as Latin,
## without spaces, differs from that of ChatRules.SYSTEM_NAME: "He thong", "Нệ thống" with a Cyrillic Н) and does not
## mix scripts (is_mixed_script).
static func is_allowed_name(name: String, words: PackedStringArray) -> bool:
	var key := ChatRules.fold(name).replace(" ", "")
	return key != ChatRules.fold(ChatRules.SYSTEM_NAME).replace(" ", "") and ChatRules.filter(name, words) == name \
			and not is_mixed_script(name)


## Whether `name` has Latin letters (Vietnamese included) and also a Cyrillic or Greek letter drawn like a Latin one
## (ChatRules.LOOKALIKES): "Ηuy" with a Greek Η. A name written wholly in another script ("Иван", "Ηλίας") is not mixed.
static func is_mixed_script(name: String) -> bool:
	var latin := false
	var lookalike := false
	for c in name:
		var code := c.unicode_at(0)
		latin = latin or (c.to_lower() != c.to_upper() and (code < 0x250 or (code >= 0x1E00 and code <= 0x1EFF)))
		lookalike = lookalike or ChatRules.LOOKALIKES.has(c)
	return latin and lookalike


## Whether one of `names` (the others in the room) folds to the same key as `name`: no case, look-alike letters as Latin,
## a letter typed twice in a row once (ChatRules.fold). The Vietnamese marks are kept, so "Hà" and "Hạ" are two names,
## and so are letters without case, so "さくら" and "김민준" are too (SEC-M11).
static func is_taken(name: String, names: PackedStringArray) -> bool:
	var key := ChatRules.fold(name, true, true)
	for other in names:
		if ChatRules.fold(other, true, true) == key:
			return true
	return false


## The text for a BAD_NAME refusal of `name`: the form rule, MIXED_TEXT, or else NOT_ALLOWED_TEXT. A name someone in
## the room has is refused as NAME_TAKEN, which has its own text.
static func name_refusal_text(name: String) -> String:
	if not is_valid_name(name):
		return refusal_text(Refusal.BAD_NAME)
	return MIXED_TEXT if is_mixed_script(name) else NOT_ALLOWED_TEXT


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
