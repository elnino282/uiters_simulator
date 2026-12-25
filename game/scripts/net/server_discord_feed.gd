class_name ServerDiscordFeed
extends Node
## The game server's own posts to the community Discord server (PD-116), through two webhooks from the environment:
## the week's leaderboard (DISCORD_FEED_WEBHOOK_URL, from Monday 08:00 Vietnam time, once a week: the last week posted
## is kept in the database's `meta` table, so a restart posts nothing twice) and a notice of new reports for the
## moderators (DISCORD_MOD_WEBHOOK_URL, at most one every DiscordFeedRules.REPORT_NOTICE_SECONDS, with the count and
## the reasons only), plus a reminder of the reports still open, after a start and once a day from
## DiscordFeedRules.REMINDER_HOUR (the last day is in `meta` too), and the server's alerts (ServerHealth, PD-128: numbers of
## the server, nobody's name). A missing or malformed URL keeps that part off.
## NetServer ticks it on `physics_frame`; it looks
## every CHECK_SECONDS. Each post is an HTTPRequest child on its own thread with a timeout, so the game loop never
## waits for Discord; a failed post is tried again after RETRY_SECONDS, but a webhook Discord no longer knows (401, 404)
## stops its part until a restart. A webhook URL is a secret: it is never logged.
## Tests set `transport_override`: Callable(url: String, body: String) → HTTP status (int), or a Signal carrying one.

const CHECK_SECONDS := 60
const RETRY_SECONDS := 600
const CALL_TIMEOUT := 8.0
const MAX_ALERTS := 10

## The two webhooks, as the log names them.
const LEADERBOARD := "leaderboard"
const REPORTS := "reports"

var accounts: AccountStore
## "" when that part is off, also after Discord said the webhook is gone.
var feed_url: String = ""
var mod_url: String = ""
## Unix seconds (tests replace it).
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
var transport_override: Callable
var _next_check := 0
## Unix seconds before which a failed post is not tried again (per webhook).
var _feed_retry := 0
var _mod_retry := 0
## The last week posted, also in memory: a database that refuses the write must not make the post repeat.
var _posted_week := 0
var _sending_feed := false
var _sending_mod := false
## Reports not yet announced: how many, and reason → how many.
var _reports := 0
var _reasons: Dictionary[int, int] = {}
var _last_notice := 0
## The server's alerts still to be posted, at most MAX_ALERTS: during an outage of Discord the oldest go.
var _alerts := PackedStringArray()
## The last day the open reports were looked at for the reminder, and whether the look at start is still to come.
var _reminder_day := 0
var _at_start := true


func _init(store: AccountStore, config: Dictionary) -> void:
	accounts = store
	feed_url = str(config.get("feed_url", ""))
	mod_url = str(config.get("mod_url", ""))


## Whether any part is on.
func is_on() -> bool:
	return not feed_url.is_empty() or not mod_url.is_empty()


## ServerModeration calls it for each report saved as a new row.
func report_added(reason: int) -> void:
	if mod_url.is_empty():
		return
	_reports += 1
	_reasons[reason] = int(_reasons.get(reason, 0)) + 1


## ServerHealth calls it when an alert begins or ends.
func alert(text: String) -> void:
	if mod_url.is_empty():
		return
	_alerts.append(text)
	if _alerts.size() > MAX_ALERTS:
		_alerts = _alerts.slice(-MAX_ALERTS)


func tick() -> void:
	var now := int(clock.call())
	if now < _next_check:
		return
	_next_check = now + CHECK_SECONDS
	_post_week(now)
	_post_alerts(now)
	_post_reports(now)
	_post_reminder(now)


## The boards of the leaderboard posted in the week starting at `week`: the versus ratings as they stand, then last
## week's Ném bóng (each player's best round) and Lớp học (the hot seat's order).
static func sections(store: AccountStore, week: int) -> Array:
	var out: Array = []
	for rated: Array in DiscordFeedRules.RATED:
		out.append({"title": rated[1], "rows": store.rating_board(str(rated[0]), DiscordFeedRules.ROWS)})
	var since := week - DiscordFeedRules.WEEK_SECONDS
	out.append({"title": "🏀 Ném bóng (tuần)", "rows": store.board_between(ShootoutRules.GAME_ID, since, week,
			DiscordFeedRules.ROWS)})
	out.append({"title": "📚 Lớp học (tuần)", "rows": store.hotseat_board(0, since, week, DiscordFeedRules.ROWS).top})
	return out


func _post_week(now: int) -> void:
	if feed_url.is_empty() or _sending_feed or now < _feed_retry:
		return
	var week := DiscordFeedRules.due_week(now, maxi(_posted_week, int(accounts.meta_get(DiscordFeedRules.META_WEEK))))
	if week == 0:
		return
	var payload := DiscordFeedRules.leaderboard_payload(sections(accounts, week), week)
	if payload.is_empty():
		# Nobody played: the week is done without a post.
		accounts.meta_set(DiscordFeedRules.META_WEEK, str(week))
		return
	_sending_feed = true
	var ok := await _send(LEADERBOARD, payload)
	_sending_feed = false
	if ok:
		_posted_week = week
		accounts.meta_set(DiscordFeedRules.META_WEEK, str(week))
		print("discord_feed: weekly leaderboard posted")
	else:
		_feed_retry = int(clock.call()) + RETRY_SECONDS


func _post_reports(now: int) -> void:
	if mod_url.is_empty() or _reports == 0 or _sending_mod or now < _mod_retry or now - _last_notice < DiscordFeedRules.REPORT_NOTICE_SECONDS:
		return
	var payload := DiscordFeedRules.report_payload(_reports, _reasons)
	var sent := _reports
	var sent_reasons := _reasons.duplicate()
	_reports = 0
	_reasons.clear()
	_last_notice = now
	_sending_mod = true
	var ok := await _send(REPORTS, payload)
	_sending_mod = false
	if not ok:
		# Kept for the next try, with whatever arrived meanwhile.
		_reports += sent
		for reason: int in sent_reasons:
			_reasons[reason] = int(_reasons.get(reason, 0)) + int(sent_reasons[reason])
		_mod_retry = int(clock.call()) + RETRY_SECONDS


func _post_alerts(now: int) -> void:
	if mod_url.is_empty() or _alerts.is_empty() or _sending_mod or now < _mod_retry:
		return
	var sent := _alerts
	_alerts = PackedStringArray()
	_sending_mod = true
	var ok := await _send(REPORTS, DiscordFeedRules.alert_payload(sent))
	_sending_mod = false
	if not ok:
		_alerts = (sent + _alerts).slice(-MAX_ALERTS)
		_mod_retry = int(clock.call()) + RETRY_SECONDS


## Reminds the moderators of the reports still open, so one whose notice a restart lost, or that nobody handled, is not
## forgotten. A day without open reports is not recorded in `meta`: a restart later that day looks again.
func _post_reminder(now: int) -> void:
	if mod_url.is_empty() or _sending_mod or now < _mod_retry:
		return
	var done := maxi(_reminder_day, int(accounts.meta_get(DiscordFeedRules.META_REPORT_DAY)))
	if not DiscordFeedRules.reminder_due(now, done, _at_start):
		_at_start = false
		return
	var day := DailyRules.day_of(now)
	var open := accounts.open_reports()
	if open.is_empty():
		return # The database is locked: the next look tries again.
	if int(open.count) == 0:
		if DiscordFeedRules.reminder_due(now, done, false):
			_reminder_day = day
		_at_start = false
		return
	_sending_mod = true
	var ok := await _send(REPORTS, DiscordFeedRules.reminder_payload(open, now))
	_sending_mod = false
	if ok:
		_reminder_day = day
		_at_start = false
		accounts.meta_set(DiscordFeedRules.META_REPORT_DAY, str(day))
	else:
		_mod_retry = int(clock.call()) + RETRY_SECONDS


## Posts `payload` to the webhook of `part` (LEADERBOARD or REPORTS); true on a 2xx answer. A failure is logged with
## the part and the status only. 401 and 404 say the webhook is gone: its part goes off.
func _send(part: String, payload: Dictionary) -> bool:
	var url := DiscordFeedRules.post_url(feed_url if part == LEADERBOARD else mod_url)
	var body := JSON.stringify(payload)
	var code := 0
	if transport_override.is_valid():
		var out: Variant = transport_override.call(url, body)
		if out is Signal:
			out = await (out as Signal)
		code = int(out)
	else:
		var http := HTTPRequest.new()
		http.timeout = CALL_TIMEOUT
		http.use_threads = true
		add_child(http)
		if http.request(url, PackedStringArray(["Content-Type: application/json"]), HTTPClient.METHOD_POST, body) == OK:
			var done: Array = await http.request_completed
			code = int(done[1])
		http.queue_free()
	if code >= 200 and code < 300:
		return true
	if code == 401 or code == 404:
		push_warning("ServerDiscordFeed: the %s webhook is gone (HTTP %d): its posts are off until a restart, set a new %s" % [
				part, code, "DISCORD_FEED_WEBHOOK_URL" if part == LEADERBOARD else "DISCORD_MOD_WEBHOOK_URL"])
		if part == LEADERBOARD:
			feed_url = ""
		else:
			mod_url = ""
	else:
		push_warning("ServerDiscordFeed: Discord did not take the %s post (HTTP %d), next try in %d minutes" % [part, code,
				RETRY_SECONDS / 60])
	return false
