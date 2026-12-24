class_name ModerationRules
extends RefCounted
## Blocking and reporting (PD-084): the reasons a player may give, the texts both sides show, and the limits. Pure data
## and functions; ServerModeration applies them, the moderation CLI writes the mutes and bans.

enum Reason { HARASSMENT, OFFENSIVE, SPAM }

const REASON_TEXT := {
	Reason.HARASSMENT: "Quấy rối",
	Reason.OFFENSIVE: "Thô tục",
	Reason.SPAM: "Spam",
}
## Chat lines a report keeps from the reporter's room (the latest ones).
const CONTEXT_LINES := 50
## Reports per account: one every thirty seconds, three at once.
const REPORT_RATE := 1.0 / 30.0
const REPORT_BURST := 3.0
## Another report of the same player by the same reporter within this many seconds of the first joins that report's
## row (OPS-02); and a reporter may have at most MAX_OPEN_REPORTS reports the owner has not handled yet.
const MERGE_SECONDS := 600
const MAX_OPEN_REPORTS := 10
## A merged report keeps at most this many chat lines (the latest).
const MERGED_LINES := 2 * CONTEXT_LINES
## SEC-L7: private messages between two players are kept in the server's memory only, for a report about them: the
## latest WHISPER_LINES of each pair, for WHISPER_KEEP_SECONDS after the last one. A report of private messages is
## saved with the room WHISPER_ROOM (not a room code), so the owner can tell it from a room's report.
const WHISPER_LINES := 30
const WHISPER_KEEP_SECONDS := 3600
const WHISPER_ROOM := "nhắn riêng"
## SEC-L7: a report the owner has handled is deleted this long after it was made (ServerCleanup); open ones stay.
const HANDLED_REPORT_KEEP_SECONDS := 180 * 86400
## The rows of the admin audit are deleted this long after they were written (PD-125, ServerCleanup).
const AUDIT_KEEP_SECONDS := 180 * 86400
## Seconds between two reads of the online players' bans: a ban the CLI writes ends a session within this (OPS-02).
const BAN_CHECK_SECONDS := 60.0
## Shown to a player whose chat is muted; %s is the end, "HH:MM dd/MM" in Vietnam time.
const MUTED_FORMAT := "Bạn bị tạm khóa chat đến %s"
const VIETNAM_OFFSET := 7 * 3600


static func reason_text(reason: int) -> String:
	return REASON_TEXT.get(reason, "")


static func is_reason(reason: int) -> bool:
	return REASON_TEXT.has(reason)


## The chat lines ({at, name, text}) of a report merged with those of a later report of the same pair: the earlier
## lines, then the later ones not among them, at most MERGED_LINES (the latest). Lines read back from JSON carry `at`
## as a float, so lines are compared by their text form.
static func merge_context(earlier: Array, later: Array) -> Array:
	var out := earlier.duplicate()
	var seen := {}
	for line: Variant in earlier:
		seen[_line_key(line)] = true
	for line: Variant in later:
		if not seen.has(_line_key(line)):
			seen[_line_key(line)] = true
			out.append(line)
	return out.slice(maxi(out.size() - MERGED_LINES, 0))


static func _line_key(line: Variant) -> String:
	var row: Dictionary = line if line is Dictionary else {}
	return "%d|%s|%s" % [int(row.get("at", 0)), str(row.get("name", "")), str(row.get("text", ""))]


## "HH:MM dd/MM" of Unix seconds `at`, in Vietnam time.
static func clock_text(at: int) -> String:
	var t := Time.get_datetime_dict_from_unix_time(at + VIETNAM_OFFSET)
	return "%02d:%02d %02d/%02d" % [t.hour, t.minute, t.day, t.month]
