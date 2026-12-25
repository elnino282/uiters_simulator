class_name AccountLock
extends RefCounted
## A locked account as its player sees it: until when, why, and what to give the support. The server sends one as the
## friends channel's event EVENT, before it refuses the login of a banned account and before it ends the connection of
## one that is online (ServerModeration.tell_ban); LockedScreen shows it. It is information only: the server alone
## decides who may log in, and refuses the login whether this arrives or not. `why` is one of REASONS' codes, chosen by
## the admin for the player to read. What the admin wrote for itself, the reports and who made them never go in.

## The event's kind; a client that does not know it ignores it.
const EVENT := "banned"
## code → what the player reads. The admin page's list (LOCK_REASONS in web/admin/lib.js) has the same codes.
const REASONS: Dictionary[String, String] = {
	"harassment": "Quấy rối người chơi khác",
	"offensive": "Ngôn từ thô tục, xúc phạm",
	"spam": "Spam tin nhắn",
	"cheating": "Gian lận điểm hoặc trận đấu",
}
## The end of the year 9999: a later end is cut to it, so that every end is a date.
const UNTIL_MAX := 253402214400

## Unix seconds; 0 when the server did not say.
var until: int = 0
## A code of REASONS, or "" for none given.
var why: String = ""
## The account's number, which the support asks for; 0 when the server did not say.
var account: int = 0
## Unix seconds on this device (tests replace it). Only the time gone by since the lock arrived counts, on top of the
## server's own clock, so that a device with a wrong clock shows the right time left.
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
var _server_now: int = 0
var _arrived: int = 0


static func to_text(lock_until: int, code: String, account_id: int, now: int) -> String:
	return JSON.stringify({"until": lock_until, "why": code, "account": account_id, "now": now})


## The lock of an event's text. What is missing or not valid stays unknown: a lock is always shown.
static func parse(text: String) -> AccountLock:
	var lock := AccountLock.new()
	lock._arrived = int(lock.clock.call())
	lock._server_now = lock._arrived
	var data: Variant = JSON.parse_string(text) if not text.is_empty() else null
	if data is Dictionary:
		lock.until = _number(data.get("until"))
		lock.account = _number(data.get("account"))
		lock.why = str(data.get("why", "")) if REASONS.has(str(data.get("why", ""))) else ""
		var now := _number(data.get("now"))
		if now > 0:
			lock._server_now = now
	return lock


static func _number(value: Variant) -> int:
	if not (value is float or value is int) or not is_finite(float(value)):
		return 0
	return int(clampf(float(value), 0.0, float(UNTIL_MAX)))


func seconds_left() -> int:
	return maxi(until - _server_now - maxi(int(clock.call()) - _arrived, 0), 0)


## The end has passed: the player may log in again.
func is_over() -> bool:
	return until > 0 and seconds_left() == 0


## "21:30 ngày 28/12/2026" in Vietnam time; "" when it is not known.
func end_text() -> String:
	if until <= 0:
		return ""
	var t := Time.get_datetime_dict_from_unix_time(until + ModerationRules.VIETNAM_OFFSET)
	return "%02d:%02d ngày %02d/%02d/%d" % [t.hour, t.minute, t.day, t.month, t.year]


## The time left in its two largest units: "2 ngày 3 giờ", "5 giờ 12 phút", "8 phút", "dưới 1 phút".
func left_text() -> String:
	var minutes := ceili(seconds_left() / 60.0)
	if seconds_left() < 60:
		return "dưới 1 phút"
	if minutes < 60:
		return "%d phút" % minutes
	if minutes < 24 * 60:
		return _pair(minutes / 60, "giờ", minutes % 60, "phút")
	var hours := ceili(minutes / 60.0)
	return _pair(hours / 24, "ngày", hours % 24, "giờ")


func reason_text() -> String:
	return REASONS.get(why, "")


static func _pair(big: int, big_unit: String, small: int, small_unit: String) -> String:
	return "%d %s" % [big, big_unit] + (" %d %s" % [small, small_unit] if small > 0 else "")
