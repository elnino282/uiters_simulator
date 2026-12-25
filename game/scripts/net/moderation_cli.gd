class_name ModerationCli
extends SceneTree
## The owner's moderation commands (PD-084), run beside the server on its database. The server binary runs them with
## `--mod` (an exported build ignores `--script` and would start a second server; NetServer hands over to main()):
##   <server binary> --headless -- --db <file> --mod <command> [args]
##   godot --headless --path game res://scenes/net/server_main.tscn -- --db <file> --mod <command> [args]
## The editor can also run this script directly (`--script res://scripts/net/moderation_cli.gd -- --db <file> …`).
## On the VPS: deploy/ctl.sh mod <command> [args]. Commands:
##   reports [--all]         open reports (all with --all), each with the room's chat lines at the time
##   done <report>           marks a report handled
##   find <name>             accounts whose name contains it: id, name, last login, mute and ban
##   mute <account> <hours>  no chat until then (the server reads it at each message)
##   unmute <account>
##   ban <account> <days> [reason]  no login until then, and no chat if still online; the player reads the reason, one of
##                           harassment, offensive, spam, cheating (AccountLock.REASONS), or that none was given
##   unban <account>
##   rename <account>        replaces an offensive name by the default RENAMED_FORMAT (SEC-04); the player gets it at the
##                           next login and may pick another one the server accepts
##   wipe-scores <account> [game]  removes its saved rounds and versus rating in that game (all games without one):
##                           the leaderboards no longer show it (OPS-02)
##   discord-feed            prints the weekly leaderboard the server would post to Discord now (PD-116); sends nothing
##   discord-status          how many accounts are linked, badges on and failing, the last leaderboard week done and the
##                           open reports; reads the database only
## Each change is written to the admin audit with it, by ACTOR (PD-125): the admin page (ServerAdmin) shows it.
## run() is pure apart from the store, so tests call it directly.

## The server binary's flag that runs a command instead of the server.
const MOD_FLAG := "--mod"
const USAGE := """Lệnh: reports [--all] | done <báo cáo> | find <tên> | mute <tài khoản> <giờ> | unmute <tài khoản>
	| ban <tài khoản> <ngày> [harassment|offensive|spam|cheating] | unban <tài khoản> | rename <tài khoản> | wipe-scores <tài khoản> [trò chơi]
	| discord-feed | discord-status"""
## The `actor` of these commands in the audit.
const ACTOR := "cli"
## The name `rename` gives, with the account id: a valid room name (RoomRules) for ids up to 999999.
const RENAMED_FORMAT := "Sinh viên %d"


func _initialize() -> void:
	quit(main(OS.get_cmdline_user_args()))


## Opens the database the user arguments name (`--db`), runs their command, prints the result and returns the exit
## code (0 done, 1 failed, 2 usage).
static func main(args: PackedStringArray) -> int:
	var store := AccountStore.new()
	if not store.open(NetConfig.db_path(args)):
		printerr("Không mở được cơ sở dữ liệu %s" % NetConfig.db_path(args))
		return 1
	var result := run(store, _command(args), int(Time.get_unix_time_from_system()))
	print(result[1])
	store.close()
	return int(result[0])


## Runs one command on `store` at Unix time `now`: [exit code, text to print].
static func run(store: AccountStore, args: PackedStringArray, now: int) -> Array:
	var command := args[0] if not args.is_empty() else ""
	var id := int(args[1]) if args.size() > 1 and args[1].is_valid_int() else 0
	var amount := float(args[2]) if args.size() > 2 and args[2].is_valid_float() else 0.0
	var audited := func(action: String, detail: Dictionary, work: Callable, account: int = id) -> bool:
		return store.audited(ACTOR, action, AccountStore.audit_player(account), "", detail, now, work)
	match command:
		"reports":
			return [0, _reports(store, args.has("--all"))]
		"done":
			return [0, "Đã xử lý báo cáo #%d" % id] if audited.call("report_done", {"report": id}, store.set_report_handled.bind(id),
					int(store.report(id).get("target", 0))) else [1, "Không có báo cáo #%d" % id]
		"find":
			return [0, _find(store, " ".join(args.slice(1)))] if args.size() > 1 else [2, USAGE]
		"mute", "ban":
			if id == 0 or amount <= 0.0:
				return [2, USAGE]
			var why := args[3] if command == "ban" and args.size() > 3 else ""
			if not why.is_empty() and not AccountLock.REASONS.has(why):
				return [2, USAGE]
			var until := now + int(amount * (3600.0 if command == "mute" else 86400.0))
			var ok: bool = audited.call(command, {"until": until} if why.is_empty() else {"until": until, "why": why},
					(store.set_chat_muted_until if command == "mute" else store.set_banned_until).bind(id, until))
			return [0, "%s tài khoản %d đến %s" % ["Khóa chat" if command == "mute" else "Khóa", id,
					ModerationRules.clock_text(until)]] if ok else [1, "Không có tài khoản %d" % id]
		"unmute", "unban":
			var cleared: bool = audited.call(command, {},
					(store.set_chat_muted_until if command == "unmute" else store.set_banned_until).bind(id, 0))
			return [0, "Đã mở %s cho tài khoản %d" % ["chat" if command == "unmute" else "khóa", id]] if cleared \
					else [1, "Không có tài khoản %d" % id]
		"discord-feed":
			var week := ServerScores.week_start(now)
			return [0, DiscordFeedRules.payload_text(DiscordFeedRules.leaderboard_payload(
					ServerDiscordFeed.sections(store, week), week))]
		"discord-status":
			return [0, _discord_status(store, now)]
		"rename":
			if id == 0:
				return [2, USAGE]
			if store.player(id).is_empty():
				return [1, "Không có tài khoản %d" % id]
			if not audited.call("rename", {}, store.set_name.bind(id, RENAMED_FORMAT % id)):
				return [1, "Không đổi được tên tài khoản %d" % id]
			return [0, "Đổi tên tài khoản %d thành %s" % [id, RENAMED_FORMAT % id]]
		"wipe-scores":
			if id == 0:
				return [2, USAGE]
			if store.player(id).is_empty():
				return [1, "Không có tài khoản %d" % id]
			var game := args[2] if args.size() > 2 else ""
			var removed := {}
			var saved: bool = audited.call("wipe_scores", {"game": game}, func() -> bool:
				removed.merge(store.remove_scores(id, game))
				return int(removed.get("scores", 0)) + int(removed.get("ratings", 0)) > 0)
			var found := int(removed.get("scores", 0)) + int(removed.get("ratings", 0)) > 0
			if removed.is_empty() or found and not saved:
				return [1, "Không xóa được điểm của tài khoản %d" % id]
			# Nothing matched (a mistyped game, or the wrong account): say so, not "removed 0".
			if not found:
				return [1, "Không có điểm nào của tài khoản %d (%s) để xóa" % [id, game if not game.is_empty() else "mọi trò chơi"]]
			return [0, "Đã xóa %d lượt chơi và %d hạng đấu của tài khoản %d (%s)" % [int(removed.scores),
					int(removed.ratings), id, game if not game.is_empty() else "mọi trò chơi"]]
	return [2, USAGE]


static func _reports(store: AccountStore, all: bool) -> String:
	var rows := store.reports(all)
	if rows.is_empty():
		return "Không có báo cáo nào."
	var lines := PackedStringArray()
	for row: Dictionary in rows:
		lines.append("#%d  %s  %s (%d) báo cáo %s (%d)  · %s · phòng %s%s" % [int(row.id),
				ModerationRules.clock_text(int(row.created_at)), str(row.reporter_name), int(row.reporter),
				str(row.target_name), int(row.target), ModerationRules.reason_text(int(row.reason)), str(row.room),
				"  [đã xử lý]" if int(row.handled) != 0 else ""])
		var context: Variant = JSON.parse_string(str(row.context_json))
		for line: Dictionary in (context if context is Array else []):
			lines.append("    %s  %s: %s" % [ModerationRules.clock_text(int(line.get("at", 0))).left(5),
					str(line.get("name", "")), str(line.get("text", ""))])
	return "\n".join(lines)


static func _discord_status(store: AccountStore, now: int) -> String:
	var counts := store.discord_counts()
	var week := int(store.meta_get(DiscordFeedRules.META_WEEK))
	var open := store.open_reports()
	var reports := "không đọc được (cơ sở dữ liệu đang bận)"
	if not open.is_empty():
		reports = DiscordFeedRules.open_reports_text(open, now) if int(open.count) > 0 else "không có báo cáo chưa xử lý"
	return "\n".join(PackedStringArray([
		"Tài khoản đã liên kết Discord: %d" % int(counts.linked),
		"Huy hiệu Discord đang bật: %d (lần gửi gần nhất bị lỗi: %d)" % [int(counts.badges), int(counts.failing)],
		"Bảng xếp hạng trên Discord: %s" % ("xong đến tuần %s (tuần không có điểm thì không đăng)" % DiscordFeedRules.week_text(week)
				if week > 0 else "chưa đăng tuần nào"),
		"Báo cáo: %s" % reports,
	]))


static func _find(store: AccountStore, part: String) -> String:
	var rows := store.find_players(part.strip_edges())
	if rows.is_empty():
		return "Không thấy tài khoản nào."
	var lines := PackedStringArray()
	for row: Dictionary in rows:
		lines.append("%d  %s  vào lần cuối %s%s%s" % [int(row.id), str(row.name),
				ModerationRules.clock_text(int(row.last_login)) if int(row.last_login) > 0 else "—",
				"  · khóa chat đến " + ModerationRules.clock_text(int(row.chat_muted_until)) if int(row.chat_muted_until) > 0 else "",
				"  · khóa đến " + ModerationRules.clock_text(int(row.banned_until)) if int(row.banned_until) > 0 else ""])
	return "\n".join(lines)


## The command and its arguments: what follows `--mod` (the server's other flags come before it), else the user
## arguments; without `--db <file>` either way.
static func _command(args: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	var skip := false
	var from := args.find(MOD_FLAG)
	for arg in (args.slice(from + 1) if from >= 0 else args):
		if skip:
			skip = false
		elif arg == "--db":
			skip = true
		elif arg != MOD_FLAG:
			out.append(arg)
	return out
