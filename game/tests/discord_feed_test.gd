extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/discord_feed_test.gd
## The server's own Discord posts (PD-116): when the week's leaderboard is due, its payload (names and scores only,
## nothing mentionable, empty weeks), the store's `meta` values and a past week's board, the configuration, then
## ServerDiscordFeed with a fake transport: one post a week also after a restart, a failed post tried again later, new
## reports announced together at most once every five minutes without names, and the moderation CLI's
## `discord-feed`. moderation_test checks that ServerModeration tells of new report rows only.

const FEED := "https://discord.com/api/webhooks/1/feed-secret"
const MOD := "https://discord.com/api/webhooks/2/mod-secret"
## Monday 2026-12-14 00:00 Vietnam time.
const MONDAY := 1797181200


func run_tests() -> void:
	_test_rules()
	_test_store()
	_test_config()
	await _test_weekly()
	await _test_reports()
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
	check(sent[1][0] == FEED and str(sent[1][1]).contains("An") and str(sent[1][1]).contains("21"), "to the feed webhook, with the name and score")
	feed.queue_free()
	# A restart in the same week posts nothing.
	var again := _feed(store, {"feed_url": FEED}, now, sent, answer)
	again.tick()
	await process_frame
	check_eq(sent.size(), 2, "A restarted server posts nothing twice")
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
	check(sent.size() == 1 and sent[0][0] == MOD and str(sent[0][1]).contains("2 báo cáo"), "Two reports make one notice")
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


func _test_cli() -> void:
	var store := AccountStore.new()
	store.open(AccountStore.MEMORY)
	check_eq(ModerationCli.run(store, PackedStringArray(["discord-feed"]), MONDAY + 86400), [0, "Chưa có điểm nào để đăng."], "The CLI says when there is nothing to post")
	var a := int(store.find_or_create("t:a", "An").id)
	store.add_score(a, ShootoutRules.GAME_ID, 17, 1.0, "{}", MONDAY - 86400)
	var out := ModerationCli.run(store, PackedStringArray(["discord-feed"]), MONDAY + 86400)
	check(int(out[0]) == 0 and str(out[1]).contains("Ném bóng") and str(out[1]).contains("An · 17"), "and prints the board otherwise")
	store.close()
