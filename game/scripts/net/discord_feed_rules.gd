class_name DiscordFeedRules
extends RefCounted
## What the game server posts to the community Discord server (PD-116): when the weekly leaderboard is due, its
## webhook payload, the notice of new reports and the daily reminder of the open ones. Pure data and functions;
## ServerDiscordFeed reads the database and sends. A payload carries display names and scores only (what the leaderboards
## in the game already show): no account ID, no chat, no report content. Nothing can be mentioned (`allowed_mentions` is empty).

## A webhook URL must start with this; anything else keeps that feed off.
const WEBHOOK_PREFIX := "https://discord.com/api/webhooks/"
## Vietnam time, hour of Monday at which the week's leaderboard is due.
const POST_HOUR := 8
const TIME_ZONE := ServerScores.TIME_ZONE
const WEEK_SECONDS := ServerScores.WEEK_SECONDS
## Rows per board.
const ROWS := 5
## Seconds between two notices of new reports.
const REPORT_NOTICE_SECONDS := 300
## The `meta` key of the last week posted (the Unix time of its Monday 00:00, Vietnam time).
const META_WEEK := "discord_feed_week"
## Vietnam time, hour of the day from which open reports are reminded of, and the `meta` key of the last day it was done
## (DailyRules.day_of).
const REMINDER_HOUR := 9
const META_REPORT_DAY := "discord_report_day"
const USERNAME := "Đậu Đậu"
const COLOR := 0x0954D3
## The versus ratings shown (ratings.game → title), in order.
const RATED: Array[Array] = [["basketball_versus", "🏀 Bóng rổ đối kháng"], ["badminton", "🏸 Cầu lông"],
		["pool", "🎱 Bida"], ["pingpong", "🏓 Bóng bàn"]]
const MEDALS: Array[String] = ["🥇", "🥈", "🥉", "4.", "5."]


## The address to post to: with `wait=true` Discord answers once the message is saved, so a refused one is an error.
static func post_url(url: String) -> String:
	return url + ("&" if url.contains("?") else "?") + "wait=true"


## Whether `url` is a Discord webhook URL.
static func is_webhook_url(url: String) -> bool:
	return url.begins_with(WEBHOOK_PREFIX) and url.length() > WEBHOOK_PREFIX.length() and not url.contains(" ")


## The week (its Monday 00:00) whose leaderboard should be posted at `now`, or 0: from Monday POST_HOUR on, once a
## week. `posted` is the last week posted (0 for none). A server that was down on Monday posts when it is back.
static func due_week(now: int, posted: int) -> int:
	var week := ServerScores.week_start(now)
	return week if now >= week + POST_HOUR * 3600 and posted < week else 0


## Whether the open reports should be reminded of at `now`: once a day, from REMINDER_HOUR on, or at once when the
## server has just started. `done` is the last day it was done.
static func reminder_due(now: int, done: int, at_start: bool) -> bool:
	return DailyRules.day_of(now) != done and (at_start or posmod(now + TIME_ZONE, 86400) >= REMINDER_HOUR * 3600)


## Discord markdown and mentions in a display name, made plain.
static func plain(name: String) -> String:
	var out := ""
	for character in name.strip_edges():
		out += ("\\" + character) if character in "\\*_~`|>#@[]()" else character
	return out


## The lines of one board: `rows` as AccountStore's boards return them ({name, score}).
static func board_lines(rows: Array) -> String:
	var lines := PackedStringArray()
	for index in mini(rows.size(), ROWS):
		lines.append("%s %s · %d" % [MEDALS[index], plain(str(rows[index].name)), int(rows[index].score)])
	return "\n".join(lines)


## "dd/MM" of Unix seconds `at`, in Vietnam time.
static func day_text(at: int) -> String:
	var t := Time.get_datetime_dict_from_unix_time(at + TIME_ZONE)
	return "%02d/%02d" % [t.day, t.month]


## "dd/MM – dd/MM": the week whose leaderboard is posted in the week starting at `week`.
static func week_text(week: int) -> String:
	return "%s – %s" % [day_text(week - WEEK_SECONDS), day_text(week - 1)]


## The webhook payload of the leaderboard posted in the week starting at `week`: `sections` are
## [{title, rows}] (boards without rows are left out). {} when every board is empty: nothing is posted.
static func leaderboard_payload(sections: Array, week: int) -> Dictionary:
	var fields: Array[Dictionary] = []
	for section: Dictionary in sections:
		var lines := board_lines(section.get("rows", []) as Array)
		if not lines.is_empty():
			fields.append({"name": str(section.title), "value": lines, "inline": true})
	if fields.is_empty():
		return {}
	return {"username": USERNAME, "allowed_mentions": {"parse": []}, "embeds": [{
			"title": "Bảng xếp hạng tuần " + week_text(week),
			"description": "Điểm tuần tính từ thứ Hai đến Chủ nhật vừa rồi; hạng đấu là thứ hạng lúc này. Vào game để leo hạng nha! 🐼",
			"color": COLOR, "fields": fields}]}


## The notice of `count` new reports with `reasons` (ModerationRules.Reason → how many). No name, no chat line.
static func report_payload(count: int, reasons: Dictionary) -> Dictionary:
	var parts := PackedStringArray()
	for reason: int in reasons:
		parts.append("%s × %d" % [ModerationRules.reason_text(reason), int(reasons[reason])])
	return {"username": USERNAME, "allowed_mentions": {"parse": []},
			"content": "🚩 Có %d báo cáo mới trong game (%s). Xem bằng `deploy/ctl.sh mod reports`." % [count, ", ".join(parts)]}


## The server's alerts (HealthRules.post_text).
static func alert_payload(lines: PackedStringArray) -> Dictionary:
	return {"username": USERNAME, "allowed_mentions": {"parse": []}, "content": "\n".join(lines)}


## How many reports are open and how old the oldest is, at `now` (`open` as AccountStore.open_reports returns it).
static func open_reports_text(open: Dictionary, now: int) -> String:
	var days := (now - int(open.oldest)) / 86400
	return "%d báo cáo chưa xử lý, cũ nhất %s" % [int(open.count), "%d ngày" % days if days > 0 else "chưa đến 1 ngày"]


## The reminder of the open reports. No name, no chat line.
static func reminder_payload(open: Dictionary, now: int) -> Dictionary:
	return {"username": USERNAME, "allowed_mentions": {"parse": []},
			"content": "🚩 Còn %s. Xem bằng `deploy/ctl.sh mod reports`." % open_reports_text(open, now)}


## The leaderboard as text (the moderation CLI's `discord-feed`).
static func payload_text(payload: Dictionary) -> String:
	if payload.is_empty():
		return "Chưa có điểm nào để đăng."
	var embed: Dictionary = (payload.embeds as Array)[0]
	var lines := PackedStringArray([str(embed.title)])
	for field: Dictionary in embed.fields:
		lines.append("")
		lines.append(str(field.name))
		lines.append(str(field.value))
	return "\n".join(lines)
