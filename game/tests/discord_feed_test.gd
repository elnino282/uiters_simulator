extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/discord_feed_test.gd
## The server's own Discord posts (PD-116): when the week's leaderboard is due, its payload (names and scores only,
## nothing mentionable, empty weeks), the store's `meta` values and a past week's board, the configuration, then
## ServerDiscordFeed with a fake transport: one post a week also after a restart, a failed post tried again later, new
## reports announced together at most once every five minutes without names, the reminder of open reports (at start, once
## a day), a webhook that is gone, a database that refuses the posted week, and the moderation CLI's `discord-feed` and
## `discord-status`. moderation_test checks that ServerModeration tells of new report rows only.

const FEED := "https://discord.com/api/webhooks/1/feed-secret"
const MOD := "https://discord.com/api/webhooks/2/mod-secret"
## Monday 2026-12-14 00:00 Vietnam time.
const MONDAY := 1797181200
const LOCK_DB := "user://discord_feed_lock_test.db"


func run_tests() -> void:
	_test_rules()
	_test_store()
	_test_config()
	await _test_weekly()
	await _test_reports()
	await _test_reminder()
	await _test_locked_reminder()
	await _test_gone_webhooks()
	_test_cli()


func _test_rules() -> void:
	check_eq(ServerScores.week_start(MONDAY + 3 * 86400), MONDAY, "The constant is a Monday 00:00 in Vietnam")
	check_eq(DiscordFeedRules.due_week(MONDAY + 7 * 3600, 0), 0, "Monday 07:00: not due yet")
	check_eq(DiscordFeedRules.due_week(MONDAY + 8 * 3600, 0), MONDAY, "Monday 08:00: due")
	check_eq(DiscordFeedRules.due_week(MONDAY + 4 * 86400, MONDAY), 0, "Posted this week: not due")
	check_eq(DiscordFeedRules.due_week(MONDAY + 4 * 86400, MONDAY - 7 * 86400), MONDAY, "A server back on Friday posts")
	check_eq(DiscordFeedRules.plain("@everyone **A**_b"), "\\@everyone \\*\\*A\\*\\*\\_b", "Markdown and mentions are made plain")
	check(DiscordFeedRules.leaderboard_payload([{"title": "T", "rows": []}], MONDAY).is_empty(), "No rows: no payload")
	var rows: Array = []
	for index in 7:
		rows.append({"player_id": 100 + index, "name": "P%d" % index, "score": 50 - index})
	var payload := DiscordFeedRules.leaderboard_payload([{"title": "Empty", "rows": []}, {"title": "Bida", "rows": rows}], MONDAY)
	var embed: Dictionary = (payload.embeds as Array)[0]
	check_eq((embed.fields as Array).size(), 1, "Empty boards are left out")
	check_eq(str(embed.fields[0].value).split("\n").size(), 5, "A board shows five rows")
	check(str(embed.title).contains("07/12") and str(embed.title).contains("13/12"), "The title names last week (%s)" % embed.title)
	check_eq(payload.allowed_mentions, {"parse": []}, "Nothing can be mentioned")
	check(not JSON.stringify(payload).contains("100"), "No account ID in the payload")
	var notice := DiscordFeedRules.report_payload(3, {ModerationRules.Reason.SPAM: 2, ModerationRules.Reason.OFFENSIVE: 1})
	check(str(notice.content).contains("3 báo cáo") and str(notice.content).contains("Spam × 2"), "The notice counts reports by reason")
	check_eq(DiscordFeedRules.post_url(FEED), FEED + "?wait=true", "A post waits for Discord to save it")
	check_eq(DiscordFeedRules.post_url(FEED + "?thread_id=5"), FEED + "?thread_id=5&wait=true", "also when the URL has a query")
	var day := DailyRules.day_of(MONDAY)
	var hour := DiscordFeedRules.REMINDER_HOUR * 3600
	check(not DiscordFeedRules.reminder_due(MONDAY + hour - 1, day - 1, false) and DiscordFeedRules.reminder_due(MONDAY + hour, day - 1, false),
			"The reminder is due from its hour on, Vietnam time")
	check(DiscordFeedRules.reminder_due(MONDAY + 60, day - 1, true), "or at once after a start")
	check(not DiscordFeedRules.reminder_due(MONDAY + hour, day, false) and not DiscordFeedRules.reminder_due(MONDAY + hour, day, true), "but once a day")
	check(DiscordFeedRules.is_webhook_url(FEED) and not DiscordFeedRules.is_webhook_url("https://example.com/api/webhooks/1/x")
			and not DiscordFeedRules.is_webhook_url(DiscordFeedRules.WEBHOOK_PREFIX), "Only Discord webhook URLs count")


func _test_store() -> void:
	var store := AccountStore.new()
	check(store.open(AccountStore.MEMORY), "A store in memory opens")
	check_eq(store.meta_get("discord_feed_week"), "", "No value yet")
	check(store.meta_set("discord_feed_week", "5") and store.meta_set("discord_feed_week", "7"), "A value is saved, then replaced")
	check_eq(store.meta_get("discord_feed_week"), "7", "and read back")
	var version := store.meta_get("schema_version")
	check(not store.meta_set("schema_version", "1") and store.meta_get("schema_version") == version, "The schema version cannot be set this way")
	var a := int(store.find_or_create("t:a", "An").id)
	var b := int(store.find_or_create("t:b", "Binh").id)
	store.add_score(a, ShootoutRules.GAME_ID, 9, 1.0, "{}", MONDAY - 86400)
	store.add_score(b, ShootoutRules.GAME_ID, 12, 1.0, "{}", MONDAY - 2 * 86400)
	store.add_score(a, ShootoutRules.GAME_ID, 30, 1.0, "{}", MONDAY + 3600)
	store.add_score(b, ShootoutRules.GAME_ID, 40, 1.0, "{}", MONDAY - 8 * 86400)
	var board := store.board_between(ShootoutRules.GAME_ID, MONDAY - 7 * 86400, MONDAY, 5)
	check_eq(board.size(), 2, "Last week's board has both players")
	check(board[0].name == "Binh" and int(board[0].score) == 12 and int(board[1].score) == 9,
			"with last week's rounds only: neither the week before nor Monday morning")
	store.close()


func _test_config() -> void:
	var config := NetConfig.discord_feed_config({"DISCORD_FEED_WEBHOOK_URL": " %s " % FEED, "DISCORD_MOD_WEBHOOK_URL": "http://x"})
	check(config.feed_url == FEED and config.mod_url == "", "A webhook URL is kept, anything else is dropped")
	check(NetConfig.DISCORD_ENV.has("DISCORD_FEED_WEBHOOK_URL") and NetConfig.DISCORD_ENV.has("DISCORD_MOD_WEBHOOK_URL"), "Both come from the environment")
	var off := ServerDiscordFeed.new(AccountStore.new(), NetConfig.discord_feed_config({}))
	check(not off.is_on(), "Without a URL the feed is off")
	off.free()


## A feed on `store` whose posts land in `sent` ([url, body]) and get `answer[0]` as HTTP status.
func _feed(store: AccountStore, config: Dictionary, now: Array, sent: Array, answer: Array) -> ServerDiscordFeed:
	var feed := ServerDiscordFeed.new(store, config)
	feed.clock = func() -> int: return int(now[0])
	feed.transport_override = func(url: String, body: String) -> int:
		sent.append([url, body])
		return int(answer[0])
	root.add_child(feed)
	return feed


func _test_weekly() -> void:
	var store := AccountStore.new()
	store.open(AccountStore.MEMORY)
	var now := [MONDAY + 7 * 3600]
	var sent: Array = []
	var answer := [204]
	var feed := _feed(store, {"feed_url": FEED}, now, sent, answer)
	feed.tick()
	check(sent.is_empty(), "Monday 07:00: nothing is posted")
	now[0] = MONDAY + 8 * 3600
	feed.tick()
	check(sent.is_empty() and store.meta_get(DiscordFeedRules.META_WEEK) == str(MONDAY), "An empty week is done without a post")
	# Next week, with a round and a rating.
	var next := MONDAY + 7 * 86400
	var a := int(store.find_or_create("t:a", "An").id)
	store.add_score(a, ShootoutRules.GAME_ID, 21, 1.0, "{}", MONDAY + 86400)
	answer[0] = 500
	now[0] = next + 8 * 3600
	feed.tick()
	await process_frame
	check(sent.size() == 1 and store.meta_get(DiscordFeedRules.META_WEEK) == str(MONDAY), "A failed post leaves the week open")
	now[0] += ServerDiscordFeed.CHECK_SECONDS
	feed.tick()
	check_eq(sent.size(), 1, "and is not tried again at once")
	answer[0] = 204
	now[0] += ServerDiscordFeed.RETRY_SECONDS
	feed.tick()
	await process_frame
	check(sent.size() == 2 and store.meta_get(DiscordFeedRules.META_WEEK) == str(next), "Later it is posted and the week recorded")
	check(sent[1][0] == FEED + "?wait=true" and str(sent[1][1]).contains("An") and str(sent[1][1]).contains("21"), "to the feed webhook, with the name and score")
	feed.queue_free()
	# A restart in the same week posts nothing.
	var again := _feed(store, {"feed_url": FEED}, now, sent, answer)
	again.tick()
	await process_frame
	check_eq(sent.size(), 2, "A restarted server posts nothing twice")
	# The database refuses the week after the post.
	expect_error("SQL error: test")
	store._exec("CREATE TRIGGER no_week BEFORE UPDATE ON meta BEGIN SELECT RAISE(ABORT, 'test'); END")
	store.add_score(a, ShootoutRules.GAME_ID, 22, 1.0, "{}", next + 86400)
	now[0] = next + 7 * 86400 + 8 * 3600
	for i in 3:
		again.tick()
		await process_frame
		now[0] += ServerDiscordFeed.RETRY_SECONDS
	check(sent.size() == 3 and store.meta_get(DiscordFeedRules.META_WEEK) == str(next), "A week that could not be recorded is not posted again")
	store._exec("DROP TRIGGER no_week")
	again.queue_free()
	store.close()


func _test_reports() -> void:
	var store := AccountStore.new()
	store.open(AccountStore.MEMORY)
	var now := [MONDAY + 86400]
	var sent: Array = []
	var answer := [204]
	var feed := _feed(store, {"mod_url": MOD}, now, sent, answer)
	feed.tick()
	check(sent.is_empty(), "No report: no notice")
	feed.report_added(ModerationRules.Reason.SPAM)
	feed.report_added(ModerationRules.Reason.SPAM)
	now[0] += ServerDiscordFeed.CHECK_SECONDS
	feed.tick()
	await process_frame
	check(sent.size() == 1 and sent[0][0] == MOD + "?wait=true" and str(sent[0][1]).contains("2 báo cáo"), "Two reports make one notice")
	feed.report_added(ModerationRules.Reason.OFFENSIVE)
	now[0] += ServerDiscordFeed.CHECK_SECONDS
	feed.tick()
	await process_frame
	check_eq(sent.size(), 1, "The next notice waits five minutes")
	now[0] += DiscordFeedRules.REPORT_NOTICE_SECONDS
	feed.tick()
	await process_frame
	check(sent.size() == 2 and str(sent[1][1]).contains("1 báo cáo"), "then it is sent")
	feed.queue_free()
	# Without the moderators' webhook, reports are not counted.
	var quiet := _feed(store, {"feed_url": FEED}, now, sent, answer)
	quiet.report_added(ModerationRules.Reason.SPAM)
	now[0] += 3600
	quiet.tick()
	await process_frame
	check(sent.size() == 2 or not str(sent[-1][1]).contains("báo cáo"), "No moderators' webhook: no notice")
	quiet.queue_free()
	store.close()


## Another process locks the database at the look for open reports: that is not "no open report", the next look asks again.
func _test_locked_reminder() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(LOCK_DB))
	var store := AccountStore.new()
	store.open(LOCK_DB)
	var other := AccountStore.new()
	other.open(LOCK_DB)
	var a := int(store.find_or_create("t:a", "An").id)
	var b := int(store.find_or_create("t:b", "Binh").id)
	var now := [MONDAY + 12 * 3600]
	store.add_report(a, b, ModerationRules.Reason.SPAM, "ABCD", "[]", int(now[0]))
	var sent: Array = []
	var feed := _feed(store, {"mod_url": MOD}, now, sent, [204])
	expect_error("SQL error: database is locked")
	check(other._exec("BEGIN EXCLUSIVE"), "Another process locks the database")
	feed.tick()
	await process_frame
	check(sent.is_empty() and store.open_reports().is_empty(), "A locked database tells nothing about the reports")
	other._exec("COMMIT")
	now[0] += ServerDiscordFeed.CHECK_SECONDS
	feed.tick()
	await process_frame
	check_eq(sent.size(), 1, "The reminder goes out once the lock is gone")
	feed.queue_free()
	store.close()
	other.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(LOCK_DB))


func _test_reminder() -> void:
	var store := AccountStore.new()
	store.open(AccountStore.MEMORY)
	var a := int(store.find_or_create("t:a", "An").id)
	var b := int(store.find_or_create("t:b", "Binh").id)
	var now := [MONDAY + 12 * 3600]
	var sent: Array = []
	var answer := [204]
	var feed := _feed(store, {"mod_url": MOD}, now, sent, answer)
	feed.tick()
	await process_frame
	check(sent.is_empty(), "No open report: no reminder")
	store.add_report(a, b, ModerationRules.Reason.SPAM, "ABCD", "[{\"text\":\"chat\"}]", int(now[0]))
	now[0] += 3600
	feed.tick()
	await process_frame
	check(sent.is_empty(), "The day was looked at: a report after it has its own notice only")
	feed.queue_free()
	# A restart before that notice went out.
	answer[0] = 500
	feed = _feed(store, {"mod_url": MOD}, now, sent, answer)
	feed.tick()
	await process_frame
	check(sent.size() == 1 and store.meta_get(DiscordFeedRules.META_REPORT_DAY) == "", "A restarted server tells of the open report")
	answer[0] = 204
	now[0] += ServerDiscordFeed.RETRY_SECONDS
	feed.tick()
	await process_frame
	check(sent.size() == 2 and str(sent[1][1]).contains("Còn 1 báo cáo chưa xử lý, cũ nhất chưa đến 1 ngày"), "and tries again when Discord did not take it")
	check(not str(sent[1][1]).contains("An") and not str(sent[1][1]).contains("Binh") and not str(sent[1][1]).contains("chat"), "without a name or a chat line")
	feed.queue_free()
	feed = _feed(store, {"mod_url": MOD}, now, sent, answer)
	feed.tick()
	await process_frame
	check_eq(sent.size(), 2, "Another restart that day says nothing")
	now[0] = MONDAY + 3 * 86400 + 8 * 3600
	feed.tick()
	await process_frame
	check_eq(sent.size(), 2, "On another day it waits for the hour")
	now[0] = MONDAY + 3 * 86400 + 13 * 3600
	feed.tick()
	await process_frame
	check(sent.size() == 3 and str(sent[2][1]).contains("cũ nhất 3 ngày"), "then reminds, with the age of the oldest")
	now[0] += 3600
	feed.tick()
	await process_frame
	check_eq(sent.size(), 3, "once")
	store.set_report_handled(1)
	now[0] += 86400
	feed.tick()
	await process_frame
	check_eq(sent.size(), 3, "and no more when every report is handled")
	feed.queue_free()
	store.close()


## A deleted webhook turns its own part off; the other goes on.
func _test_gone_webhooks() -> void:
	var store := AccountStore.new()
	store.open(AccountStore.MEMORY)
	var a := int(store.find_or_create("t:a", "An").id)
	store.add_score(a, ShootoutRules.GAME_ID, 21, 1.0, "{}", MONDAY - 86400)
	var now := [MONDAY + 8 * 3600]
	for gone: int in [401, 404]:
		var sent: Array = []
		var answer := [gone]
		store._exec("DELETE FROM meta WHERE key = ?", [DiscordFeedRules.META_WEEK])
		var feed := _feed(store, {"feed_url": FEED, "mod_url": MOD}, now, sent, answer)
		feed.tick()
		await process_frame
		answer[0] = 204
		now[0] += ServerDiscordFeed.RETRY_SECONDS
		feed.report_added(ModerationRules.Reason.SPAM)
		feed.tick()
		await process_frame
		check(sent.size() == 2 and str(sent[0][0]).begins_with(FEED) and str(sent[1][0]).begins_with(MOD),
				"HTTP %d ends the leaderboard's posts only" % gone)
		answer[0] = gone
		for i in 3:
			feed.report_added(ModerationRules.Reason.SPAM)
			now[0] += ServerDiscordFeed.RETRY_SECONDS
			feed.tick()
			await process_frame
		check(sent.size() == 3 and not feed.is_on(), "and the notices' once their webhook is gone too")
		feed.queue_free()
	store.close()


func _test_cli() -> void:
	var store := AccountStore.new()
	store.open(AccountStore.MEMORY)
	check_eq(ModerationCli.run(store, PackedStringArray(["discord-feed"]), MONDAY + 86400), [0, "Chưa có điểm nào để đăng."], "The CLI says when there is nothing to post")
	var a := int(store.find_or_create("t:a", "An").id)
	store.add_score(a, ShootoutRules.GAME_ID, 17, 1.0, "{}", MONDAY - 86400)
	var out := ModerationCli.run(store, PackedStringArray(["discord-feed"]), MONDAY + 86400)
	check(int(out[0]) == 0 and str(out[1]).contains("Ném bóng") and str(out[1]).contains("An · 17"), "and prints the board otherwise")
	check_eq(ModerationCli.run(store, PackedStringArray(["discord-status"]), MONDAY), [0, "Tài khoản đã liên kết Discord: 0\n"
			+ "Huy hiệu Discord đang bật: 0 (lần gửi gần nhất bị lỗi: 0)\nBảng xếp hạng trên Discord: chưa đăng tuần nào\n"
			+ "Báo cáo: không có báo cáo chưa xử lý"], "discord-status on an empty database")
	var b := int(store.find_or_create("t:b", "Binh").id)
	store.discord_link(a, "111", "an", "", 1)
	store.discord_link(b, "222", "binh", "", 1)
	store.discord_roles_enable(a, "sealed", "k", 1)
	store.discord_roles_pushed(a, "", 2, false)
	store.meta_set(DiscordFeedRules.META_WEEK, str(MONDAY))
	store.add_report(a, b, ModerationRules.Reason.SPAM, "ABCD", "[]", MONDAY)
	check_eq(ModerationCli.run(store, PackedStringArray(["discord-status"]), MONDAY + 2 * 86400), [0, "Tài khoản đã liên kết Discord: 2\n"
			+ "Huy hiệu Discord đang bật: 1 (lần gửi gần nhất bị lỗi: 1)\n"
			+ "Bảng xếp hạng trên Discord: xong đến tuần 07/12 – 13/12 (tuần không có điểm thì không đăng)\n"
			+ "Báo cáo: 1 báo cáo chưa xử lý, cũ nhất 2 ngày"], "and with links, a failed push, a posted week and a report")
	store.close()
