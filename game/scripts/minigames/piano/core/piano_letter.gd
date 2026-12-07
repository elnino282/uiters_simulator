class_name PianoLetter
extends RefCounted
## The rules of a melody sent to a friend (PD-096, docs/PIANO.md §1): up to 32 notes in 8 seconds on the five keys of
## Đàn tự do, as plain numbers: [t_ms, key, t_ms, key, …], in time order, counted from the loop's first step. No text and no
## sound is sent, so there is nothing to moderate but who sends to whom. Pure functions, used by both sides.

enum Refusal { NONE, BAD, NOT_FRIENDS, FULL, TOO_FAST, NOT_LOGGED_IN, OFFLINE }

const MAX_NOTES := 32
const MAX_MS := 8000
const KEYS := 5
## Letters one player may have waiting unheard.
const MAX_UNHEARD := 20
## A letter is kept this long.
const LIFE_SECONDS := 14 * 86400
const SENT := "Đã gửi giai điệu"
const TEXT: Dictionary[int, String] = {
	Refusal.BAD: "Giai điệu này không gửi được",
	Refusal.NOT_FRIENDS: "Chỉ gửi được cho bạn bè",
	Refusal.FULL: "Hộp thư của bạn ấy đã đầy",
	Refusal.TOO_FAST: "Gửi nhanh quá, chờ một chút nhé",
	Refusal.NOT_LOGGED_IN: "Cần đăng nhập để gửi",
	Refusal.OFFLINE: "Mất kết nối, chưa gửi được",
}


static func is_valid(notes: PackedInt32Array) -> bool:
	if notes.is_empty() or notes.size() % 2 != 0 or notes.size() > MAX_NOTES * 2:
		return false
	var last := 0
	for index in range(0, notes.size(), 2):
		if notes[index] < last or notes[index] > MAX_MS or notes[index + 1] < 0 or notes[index + 1] >= KEYS:
			return false
		last = notes[index]
	return true


static func result_text(reason: int) -> String:
	return TEXT.get(reason, SENT)


## How long ago, for a letter's row.
static func age_text(seconds: int) -> String:
	if seconds < 60:
		return "vừa xong"
	if seconds < 3600:
		return "%d phút trước" % (seconds / 60)
	if seconds < 86400:
		return "%d giờ trước" % (seconds / 3600)
	return "%d ngày trước" % (seconds / 86400)
