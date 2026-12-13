class_name ServerDiscordFeed
extends Node
## The game server's own posts to the community Discord server (PD-116), through two webhooks from the environment:
## the week's leaderboard (DISCORD_FEED_WEBHOOK_URL, from Monday 08:00 Vietnam time, once a week: the last week posted
## is kept in the database's `meta` table, so a restart posts nothing twice) and a notice of new reports for the
## moderators (DISCORD_MOD_WEBHOOK_URL, at most one every DiscordFeedRules.REPORT_NOTICE_SECONDS, with the count and
## the reasons only). A missing or malformed URL keeps that part off. NetServer ticks it on `physics_frame`; it looks
## every CHECK_SECONDS. Each post is an HTTPRequest child on its own thread with a timeout, so the game loop never
## waits for Discord; a failed post is tried again after RETRY_SECONDS. A webhook URL is a secret: it is never logged.
## Tests set `transport_override`: Callable(url: String, body: String) → HTTP status (int), or a Signal carrying one.

const CHECK_SECONDS := 60
const RETRY_SECONDS := 600
const CALL_TIMEOUT := 8.0

var accounts: AccountStore
var feed_url: String = ""
var mod_url: String = ""
## Unix seconds (tests replace it).
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
var transport_override: Callable
var _next_check := 0
## Unix seconds before which a failed post is not tried again (per webhook).
var _feed_retry := 0
var _mod_retry := 0
var _sending_feed := false
var _sending_mod := false
## Reports not yet announced: how many, and reason → how many.
var _reports := 0
var _reasons: Dictionary[int, int] = {}
var _last_notice := 0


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


func tick() -> void:
	var now := int(clock.call())
	if now < _next_check:
		return
	_next_check = now + CHECK_SECONDS
	_post_week(now)
	_post_reports(now)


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
	var week := DiscordFeedRules.due_week(now, int(accounts.meta_get(DiscordFeedRules.META_WEEK)))
	if week == 0:
		return
	var payload := DiscordFeedRules.leaderboard_payload(sections(accounts, week), week)
	if payload.is_empty():
		# Nobody played: the week is done without a post.
		accounts.meta_set(DiscordFeedRules.META_WEEK, str(week))
		return
	_sending_feed = true
	var ok := await _send(feed_url, payload)
	_sending_feed = false
	if ok:
		accounts.meta_set(DiscordFeedRules.META_WEEK, str(week))
		print("discord_feed: weekly leaderboard posted")
	else:
		_feed_retry = int(clock.call()) + RETRY_SECONDS


func _post_reports(now: int) -> void:
	if _reports == 0 or _sending_mod or now < _mod_retry or now - _last_notice < DiscordFeedRules.REPORT_NOTICE_SECONDS:
		return
	var payload := DiscordFeedRules.report_payload(_reports, _reasons)
	var sent := _reports
	var sent_reasons := _reasons.duplicate()
	_reports = 0
	_reasons.clear()
	_last_notice = now
	_sending_mod = true
	var ok := await _send(mod_url, payload)
	_sending_mod = false
	if not ok:
		# Kept for the next try, with whatever arrived meanwhile.
		_reports += sent
		for reason: int in sent_reasons:
			_reasons[reason] = int(_reasons.get(reason, 0)) + int(sent_reasons[reason])
		_mod_retry = int(clock.call()) + RETRY_SECONDS


## Posts `payload` to a webhook; true on a 2xx answer. A failure is logged with the status only.
func _send(url: String, payload: Dictionary) -> bool:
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
	push_warning("ServerDiscordFeed: Discord did not take a post (HTTP %d)" % code)
	return false
