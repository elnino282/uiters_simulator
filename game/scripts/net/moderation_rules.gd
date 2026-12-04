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
## Shown to a player whose chat is muted; %s is the end, "HH:MM dd/MM" in Vietnam time.
const MUTED_FORMAT := "Bạn bị tạm khóa chat đến %s"
const VIETNAM_OFFSET := 7 * 3600


static func reason_text(reason: int) -> String:
	return REASON_TEXT.get(reason, "")


static func is_reason(reason: int) -> bool:
	return REASON_TEXT.has(reason)


## "HH:MM dd/MM" of Unix seconds `at`, in Vietnam time.
static func clock_text(at: int) -> String:
	var t := Time.get_datetime_dict_from_unix_time(at + VIETNAM_OFFSET)
	return "%02d:%02d %02d/%02d" % [t.hour, t.minute, t.day, t.month]
