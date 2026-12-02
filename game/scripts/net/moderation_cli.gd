class_name ModerationCli
extends SceneTree
## The owner's moderation commands (PD-084), run beside the server on its database:
##   godot --headless --path game --script res://scripts/net/moderation_cli.gd -- --db <file> <command> [args]
## On the VPS: deploy/ctl.sh mod <command> [args]. Commands:
##   reports [--all]         open reports (all with --all), each with the room's chat lines at the time
##   done <report>           marks a report handled
##   find <name>             accounts whose name contains it: id, name, last login, mute and ban
##   mute <account> <hours>  no chat until then (the server reads it at each message)
##   unmute <account>
##   ban <account> <days>    no login until then, and no chat if still online
##   unban <account>
## run() is pure apart from the store, so tests call it directly.

const USAGE := """Lệnh: reports [--all] | done <báo cáo> | find <tên> | mute <tài khoản> <giờ> | unmute <tài khoản>
	| ban <tài khoản> <ngày> | unban <tài khoản>"""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var store := AccountStore.new()
	if not store.open(NetConfig.db_path(args)):
		printerr("Không mở được cơ sở dữ liệu %s" % NetConfig.db_path(args))
		quit(1)
		return
	var result := run(store, _command(args), int(Time.get_unix_time_from_system()))
	print(result[1])
	store.close()
	quit(int(result[0]))


## Runs one command on `store` at Unix time `now`: [exit code, text to print].
static func run(store: AccountStore, args: PackedStringArray, now: int) -> Array:
	var command := args[0] if not args.is_empty() else ""
	var id := int(args[1]) if args.size() > 1 and args[1].is_valid_int() else 0
	var amount := float(args[2]) if args.size() > 2 and args[2].is_valid_float() else 0.0
	match command:
		"reports":
			return [0, _reports(store, args.has("--all"))]
		"done":
			return [0, "Đã xử lý báo cáo #%d" % id] if store.set_report_handled(id) else [1, "Không có báo cáo #%d" % id]
		"find":
			return [0, _find(store, " ".join(args.slice(1)))] if args.size() > 1 else [2, USAGE]
		"mute", "ban":
			if id == 0 or amount <= 0.0:
				return [2, USAGE]
			var until := now + int(amount * (3600.0 if command == "mute" else 86400.0))
			var ok := store.set_chat_muted_until(id, until) if command == "mute" else store.set_banned_until(id, until)
			return [0, "%s tài khoản %d đến %s" % ["Khóa chat" if command == "mute" else "Khóa", id,
					ModerationRules.clock_text(until)]] if ok else [1, "Không có tài khoản %d" % id]
		"unmute", "unban":
			var cleared := store.set_chat_muted_until(id, 0) if command == "unmute" else store.set_banned_until(id, 0)
			return [0, "Đã mở %s cho tài khoản %d" % ["chat" if command == "unmute" else "khóa", id]] if cleared \
					else [1, "Không có tài khoản %d" % id]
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


## The command and its arguments: the user arguments without `--db <file>`.
static func _command(args: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	var skip := false
	for arg in args:
		if skip:
			skip = false
		elif arg == "--db":
			skip = true
		else:
			out.append(arg)
	return out
