class_name ServerAdmin
extends RefCounted
## The admin page's API inside the game server (PD-125): who may use it, what each request does, and the audit. It lives
## here because the players online, the lessons' questions and the day's challenges are in this process's memory, and the
## database has one writer. AdminHttpServer carries the requests; game/web/admin is the page.
## Login: `nonce` gives a one-time value for Google's button; `login` checks the ID token (GoogleIdToken, with the page's
## own OAuth client) and that the SHA-256 of the account's google_sub is in ADMIN_GOOGLE_SUB_HASHES. Someone who is not is
## told their own hash, which is how the owner finds it the first time. A session is a random token held by the page and
## kept here only as a hash, in memory: a restart ends it. It is sent in the Authorization header, never in a cookie, and
## every request must come from the page's own origin.
## Each change is written with its audit row in one transaction (AccountStore.audited); only then is a player's
## connection closed or new content used. An answer never holds a google_sub, a whole student number or a session token.

const NONCE_SECONDS := 300
const MAX_NONCES := 100
const IDLE_SECONDS := 30 * 60
const SESSION_SECONDS := 8 * 3600
## Requests without a session (nonce, login, an old token), per address.
const GUEST_RATE := 0.5
const GUEST_BURST := 15.0
## Requests of a session: a page asks for a few at once.
const SESSION_RATE := 4.0
const SESSION_BURST := 40.0
const PREVIEW_DAYS := 14
## How many audit rows, players and reports an answer holds at most.
const PAGE := 50
const PLAYERS := 200
const REPORTS := 100
const FIRST_QUEST := "quest_orientation_day"

const BUSY := "Cơ sở dữ liệu đang bận, chưa lưu gì. Thử lại sau vài giây."
const NO_ACCOUNT := "Không có tài khoản này."

var accounts: AccountStore
var keys: GoogleKeys
var content: ServerContent
## NetConfig.admin_config().
var config: Dictionary
var login: ServerLogin
var room_of: Callable = func(_peer: int) -> String: return ""
## {matches, lessons} being played now.
var playing: Callable = func() -> Dictionary: return {"matches": 0, "lessons": 0}
## Ends a banned peer's connection (ServerModeration.kick) and logs a peer out everywhere (NetServer).
var kick: Callable = func(_peer: int) -> void: pass
var log_out: Callable = func(_peer: int) -> void: pass
## Unix seconds (tests replace it).
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
## Set by NetServer.stop(): a login that was waiting for Google's keys then ends without a session.
var stopped: bool = false
## SHA-256 of a session token → {actor, name, started, seen}.
var _sessions: Dictionary[String, Dictionary] = {}
## Nonce → when it stops being accepted.
var _nonces: Dictionary[String, int] = {}
var _guests := RateLimit.new(GUEST_RATE, GUEST_BURST)
var _limit := RateLimit.new(SESSION_RATE, SESSION_BURST)
## Growth, retention, the games and the server's health (show_numbers()).
var _numbers: ServerAnalytics
var _routes: Dictionary[String, Callable] = {}


func _init(store: AccountStore, google_keys: GoogleKeys, admin_config: Dictionary, server_content: ServerContent,
		server_login: ServerLogin) -> void:
	accounts = store
	keys = google_keys
	config = admin_config
	content = server_content
	login = server_login
	_routes = {
		"overview": _overview, "audit": _audit,
		"reports": _reports, "report_done": _report_done,
		"players": _players, "player": _player, "mute": _mute, "ban": _ban, "sign_out": _sign_out, "rename": _rename,
		"wipe_scores": _wipe_scores,
		"questions": _questions, "question_save": _question_save, "question_hide": _question_hide,
		"question_revert": _question_revert,
		"questions_check": _questions_check, "questions_publish": _questions_publish,
		"questions_discard": _questions_discard, "questions_restore": _questions_restore,
		"daily": _daily, "daily_revision": _daily_revision, "daily_check": _daily_check, "daily_save": _daily_save,
		"quests": _quests,
	}


## Adds the routes with the numbers (PD-128). `frame` is emitted once a frame.
func show_numbers(health: ServerHealth, frame: Signal, measure_dir: String) -> void:
	_numbers = ServerAnalytics.new(accounts, health, frame)
	_numbers.measure_dir = measure_dir
	_numbers.clock = func() -> int: return int(clock.call())
	_routes.merge(_numbers.routes())


## What ADMIN_GOOGLE_SUB_HASHES lists for the account stored as `google_sub` ("google:<sub>").
static func hash_of(google_sub: String) -> String:
	return google_sub.sha256_text()


## Handles one request of AdminHttpServer.
func handle(request: Dictionary, reply: Callable) -> void:
	if stopped or not bool(config.get("enabled", false)):
		reply.call(503, _error("Trang quản trị đang tắt."))
		return
	# The page's own origin only: another site's page cannot use the browser of a logged-in owner.
	if str(request.origin) != str(config.origin):
		reply.call(403, _error("Yêu cầu không đến từ trang quản trị."))
		return
	var path := str(request.path)
	var body: Dictionary = request.body
	# The page asks for "live" by itself: it must not keep a session alive that nobody uses (PD-125).
	var session := _session(str(request.token), path != "live")
	if session.is_empty():
		if not _guests.allow(ServerDiscord.ip_key(str(request.client_ip)), float(clock.call())):
			reply.call(429, _error("Quá nhiều lần thử. Đợi một phút."))
		elif path == "nonce":
			reply.call(200, _new_nonce())
		elif path == "login":
			await _login(body, reply)
		else:
			reply.call(401, _error("Phiên đã hết. Đăng nhập lại."))
		return
	if not _limit.allow(hash(str(request.token)), float(clock.call())):
		reply.call(429, _error("Quá nhiều yêu cầu. Đợi vài giây."))
	elif not accounts.is_open():
		reply.call(503, _error("Cơ sở dữ liệu đang đóng."))
	elif path == "live" and _numbers != null:
		reply.call(200, _numbers.live())
	elif path == "logout":
		_sessions.erase(str(request.token).sha256_text())
		reply.call(200, {})
	elif path == "session":
		reply.call(200, {"name": session.name, "waiting": _waiting()})
	elif _routes.has(path):
		var answer: Dictionary = await _routes[path].call(body, str(session.actor))
		if stopped or not accounts.is_open():
			reply.call(503, _error("Máy chủ đang dừng."))
			return
		var status := int(answer.get("status", 200))
		answer.erase("status")
		if status == 200:
			answer.waiting = _waiting()
		reply.call(status, answer)
	else:
		reply.call(404, _error("Không có chức năng này."))


# --- login ---

func _new_nonce() -> Dictionary:
	if bool(config.get("dev", false)):
		return {"dev": true}
	var now := int(clock.call())
	for old: String in _nonces.keys():
		if _nonces[old] <= now:
			_nonces.erase(old)
	while _nonces.size() >= MAX_NONCES:
		_nonces.erase(_nonces.keys()[0])
	var nonce := _random()
	_nonces[nonce] = now + NONCE_SECONDS
	return {"nonce": nonce, "client_id": config.client_id}


func _login(body: Dictionary, reply: Callable) -> void:
	if bool(config.get("dev", false)):
		reply.call(200, _new_session("dev", "Thử ở máy"))
		return
	var credential := str(body.get("credential", ""))
	var nonce := str(body.get("nonce", ""))
	var good_until: int = _nonces.get(nonce, 0)
	# Used up before the wait below, so that two requests with one token cannot both pass.
	_nonces.erase(nonce)
	if credential.is_empty() or credential.length() > ServerLogin.VALUE_MAX or good_until <= int(clock.call()):
		reply.call(401, _error("Lần đăng nhập này đã hết hạn. Bấm đăng nhập lại."))
		return
	var known: Dictionary = await keys.keys_for(GoogleIdToken.key_id(credential))
	if stopped or not accounts.is_open():
		reply.call(503, _error("Máy chủ đang dừng hoặc cơ sở dữ liệu đang đóng."))
		return
	var check := GoogleIdToken.verify(credential, known, str(config.client_id), float(clock.call()), nonce)
	var sub := str((check.claims as Dictionary).get("sub", ""))
	if check.reason != GoogleIdToken.Reason.NONE or sub.is_empty():
		print("ServerAdmin: a login was refused (%s)" % GoogleIdToken.Reason.keys()[check.reason])
		reply.call(401, _error("Google không xác nhận được lần đăng nhập này."))
		return
	var hash_text := hash_of("google:" + sub)
	if not (config.hashes as PackedStringArray).has(hash_text):
		print("ServerAdmin: a login was refused (not an admin)")
		reply.call(403, {"error": "Tài khoản Google này không có quyền quản trị.", "hash": hash_text})
		return
	print("ServerAdmin: admin %s logged in" % hash_text.left(8))
	reply.call(200, _new_session(hash_text.left(8), str(check.claims.get("name", "")).left(60)))


func _new_session(actor: String, name: String) -> Dictionary:
	var token := _random()
	var now := int(clock.call())
	_sessions[token.sha256_text()] = {"actor": actor, "name": name, "started": now, "seen": now}
	return {"token": token, "name": name, "waiting": _waiting() if accounts.is_open() else {}}


## What waits for the owner, for the page's menu: every good answer carries it, so that the numbers there follow each
## change. null for what a locked database could not tell.
func _waiting() -> Dictionary:
	return {"reports": accounts.open_reports().get("count"), "draft": accounts.has_draft(ServerContent.QUESTIONS),
			"alerts": _numbers.health.alerts.size() if _numbers != null else 0}


## The session of `token` if it still runs, its idle time starting again with `used`; {} otherwise.
func _session(token: String, used: bool = true) -> Dictionary:
	var now := int(clock.call())
	for key: String in _sessions.keys():
		var session := _sessions[key]
		if now - int(session.seen) >= IDLE_SECONDS or now - int(session.started) >= SESSION_SECONDS:
			_sessions.erase(key)
	var found: Dictionary = _sessions.get(token.sha256_text(), {}) if not token.is_empty() else {}
	if not found.is_empty() and used:
		found.seen = now
	return found


static func _random() -> String:
	return Crypto.new().generate_random_bytes(32).hex_encode()


static func _error(text: String, status: int = 0, errors: PackedStringArray = PackedStringArray()) -> Dictionary:
	var out := {"error": text}
	if status > 0:
		out.status = status
	if not errors.is_empty():
		out.errors = errors
	return out


# --- overview and audit ---

func _overview(_body: Dictionary, _actor: String) -> Dictionary:
	var now := int(clock.call())
	var online: Array = []
	for peer in login.logged_in_peers():
		online.append({"id": login.account_of(peer), "name": str(accounts.player(login.account_of(peer)).get("name", "")),
				"room": room_of.call(peer)})
	var editing := content.editing()
	return {"now": now, "online": online, "playing": playing.call(), "reports": accounts.open_reports(),
			"alerts": _numbers.live().alerts if _numbers != null else [],
			"changes": content.changes(editing.subjects) if editing.draft else null, "today": DailyRules.day_of(now), "questions": content.bank_id, "daily": content.daily_latest().id}


func _audit(body: Dictionary, _actor: String) -> Dictionary:
	var before := _id(body, "before")
	return {"rows": accounts.audit(before, PAGE, "", body.get("players") == true).map(_audit_row), "page": PAGE}


static func _audit_row(row: Dictionary) -> Dictionary:
	var out := row.duplicate()
	var detail: Variant = JSON.parse_string(str(row.detail_json)) if not str(row.detail_json).is_empty() else null
	out.erase("detail_json")
	out.detail = detail if detail is Dictionary else {}
	return out


# --- reports ---

## The open reports, oldest first; with `handled` the handled ones, with `all` both, newest first.
func _reports(body: Dictionary, _actor: String) -> Dictionary:
	var all: bool = body.get("all") == true
	var handled: bool = body.get("handled") == true
	var rows := accounts.reports(all, handled)
	if all or handled:
		rows.reverse()
	return {"rows": rows.slice(0, REPORTS).map(_report_row), "total": rows.size(), "now": int(clock.call())}


func _report_row(row: Dictionary) -> Dictionary:
	var context: Variant = JSON.parse_string(str(row.context_json))
	var target := accounts.player(int(row.target))
	return {"id": row.id, "at": row.created_at, "handled": int(row.handled) != 0, "room": row.room,
			"reason": ModerationRules.reason_text(int(row.reason)), "reporter": row.reporter,
			"reporter_name": row.reporter_name, "target": row.target, "target_name": row.target_name,
			"times": accounts.report_count_against(int(row.target)), "muted_until": target.get("chat_muted_until", 0),
			"banned_until": target.get("banned_until", 0), "admin": not target.is_empty() and _is_admin(target),
			"deleted": accounts.is_deleted(int(row.target)), "lines": context if context is Array else []}


## Closes the reports `ids` (or the one `id`), all about one player.
func _report_done(body: Dictionary, actor: String) -> Dictionary:
	var ids: Variant = body.ids if body.has("ids") else [body.get("id")]
	var first: Variant = ids[0] if ids is Array and not (ids as Array).is_empty() else null
	var target := int(accounts.report(int(first)).get("target", 0)) if AdminRules.whole(first) else 0
	var listed := _open_reports_of(ids, target)
	if listed.has("error"):
		return listed
	var open: Array = listed.open
	if not open.is_empty() and not accounts.audited(actor, "report_done", AccountStore.audit_player(target), "",
			{"reports": open}, int(clock.call()), func() -> bool: return open.all(accounts.set_report_handled)):
		return _error(BUSY, 503)
	return {"closed": open.size()}


## {open: the IDs in `ids` that are still open}, or an error when one is no report or not about account `target`. A
## handled one is no error: the page may send a request again whose answer was lost.
func _open_reports_of(ids: Variant, target: int) -> Dictionary:
	var open: Array[int] = []
	if not ids is Array or (ids as Array).size() > REPORTS:
		return _error("Danh sách báo cáo không đọc được.", 422)
	for id: Variant in ids:
		var report := accounts.report(int(id)) if AdminRules.whole(id) else {}
		if report.is_empty():
			return _error("Không có báo cáo này.", 404) if accounts.count() > 0 else _error(BUSY, 503)
		if int(report.target) != target:
			return _error("Có báo cáo không phải về người này. Tải lại trang.", 422)
		if int(report.handled) == 0 and not open.has(int(id)):
			open.append(int(id))
	return {"open": open}


# --- players ---

## The players `text` finds, or without it the latest logins; `held` are those with a mute or a ban running.
func _players(body: Dictionary, _actor: String) -> Dictionary:
	var text := AdminRules.line(body.get("text"), 60)
	var now := int(clock.call())
	var held := accounts.held_players(now)
	var rows: Array
	if text.is_empty():
		rows = accounts.recent_players(PLAYERS)
	else:
		rows = accounts.find_players(text, PLAYERS)
		var by_id := accounts.player(int(text)) if text.is_valid_int() and text.length() < 10 else {}
		if not by_id.is_empty() and not accounts.is_deleted(int(text)) \
				and not rows.any(func(row: Dictionary) -> bool: return int(row.id) == int(text)):
			rows.push_front({"id": by_id.id, "name": by_id.name, "last_login": by_id.last_login,
					"chat_muted_until": by_id.chat_muted_until, "banned_until": by_id.banned_until})
	for row: Dictionary in rows + held:
		row.online = login.peer_of(int(row.id)) != 0
	return {"rows": rows, "held": held, "page": PLAYERS, "now": now}


func _player(body: Dictionary, _actor: String) -> Dictionary:
	var id := _id(body)
	var row := accounts.player(id)
	if row.is_empty():
		return _missing()
	var peer := login.peer_of(id)
	var mssv := str(row.mssv)
	var played := accounts.played_by(id)
	var reports := accounts.reports(true, false, id)
	reports.reverse()
	return {"id": id, "name": row.name, "major": row.major, "created_at": row.created_at, "last_login": row.last_login,
			"mssv": mssv.left(2) + "••••••" if not mssv.is_empty() else "", "drl": row.drl_total,
			"year": DrlRules.year_of(int(row.drl_total)), "muted_until": row.chat_muted_until,
			"banned_until": row.banned_until, "online": peer != 0, "room": room_of.call(peer) if peer != 0 else "",
			"deleted": accounts.is_deleted(id), "admin": _is_admin(row), "rounds": played.rounds, "ratings": played.ratings,
			"reported": reports.size(), "reports": reports.slice(0, REPORTS).map(_report_row), "now": int(clock.call()),
			"audit": accounts.audit(0, PAGE, AccountStore.audit_player(id)).map(_audit_row)}


## `hours` 0 lifts the mute.
func _mute(body: Dictionary, actor: String) -> Dictionary:
	return _hold(body, actor, "mute", accounts.set_chat_muted_until)


## `hours` 0 lifts the ban. A ban ends the player's connection at once.
func _ban(body: Dictionary, actor: String) -> Dictionary:
	var answer := _hold(body, actor, "ban", accounts.set_banned_until)
	var peer := login.peer_of(_id(body))
	if int(answer.get("until", 0)) > 0 and peer != 0:
		kick.call(peer)
	return answer


## A ban may carry `why`, the reason the player reads (a code of AccountLock.REASONS); `reason` stays with the admins.
## A hold can close reports about the player with it (`reports`: their IDs): both are saved, in one audit row, or neither.
func _hold(body: Dictionary, actor: String, action: String, write: Callable) -> Dictionary:
	var id := _id(body)
	var row := accounts.player(id)
	var hours: Variant = body.get("hours")
	if row.is_empty() or (accounts.is_deleted(id) and hours != 0):
		return _missing()
	if not AdminRules.whole(hours) or int(hours) < 0 or int(hours) > AdminRules.MAX_HOURS:
		return _error("Thời hạn phải từ 1 giờ đến 1 năm.", 422)
	var reason := AdminRules.line(body.get("reason"), AdminRules.REASON_MAX)
	if int(hours) > 0 and action == "ban":
		if _is_admin(row):
			return _error("Đây là tài khoản quản trị, không khóa được.", 422)
		if reason.is_empty():
			return _error("Cần ghi lý do.", 422)
	var why: Variant = body.get("why", "") if action == "ban" else ""
	if not why is String or (not why.is_empty() and not AccountLock.REASONS.has(why)):
		return _error("Lý do cho người chơi không có trong danh sách.", 422)
	var now := int(clock.call())
	var until := now + int(hours) * 3600 if int(hours) > 0 else 0
	var listed := _open_reports_of(body.get("reports", []) if until > 0 else [], id)
	if listed.has("error"):
		return listed
	var open: Array = listed.open
	var detail := {"until": until} if until > 0 else {}
	if not open.is_empty():
		detail.reports = open
	if until > 0 and not why.is_empty():
		detail.why = why
	if not accounts.audited(actor, action if until > 0 else "un" + action, AccountStore.audit_player(id), reason, detail, now,
			func() -> bool: return write.call(id, until) and open.all(accounts.set_report_handled)):
		return _error(BUSY, 503)
	return {"until": until, "closed": open.size()}


func _sign_out(body: Dictionary, actor: String) -> Dictionary:
	var id := _id(body)
	if accounts.player(id).is_empty():
		return _missing()
	if not accounts.audited(actor, "sign_out", AccountStore.audit_player(id), "", {}, int(clock.call()),
			accounts.delete_sessions_of.bind(id)):
		return _error(BUSY, 503)
	_log_out(id)
	return {}


## Gives the account the default name; its sessions end too, else a client that is playing would send the old name again.
func _rename(body: Dictionary, actor: String) -> Dictionary:
	var id := _id(body)
	var row := accounts.player(id)
	if row.is_empty() or accounts.is_deleted(id):
		return _missing()
	var reason := AdminRules.line(body.get("reason"), AdminRules.REASON_MAX)
	if reason.is_empty():
		return _error("Cần ghi lý do.", 422)
	var name := ModerationCli.RENAMED_FORMAT % id
	if not accounts.audited(actor, "rename", AccountStore.audit_player(id), reason, {}, int(clock.call()),
			func() -> bool: return accounts.set_name(id, name) and accounts.delete_sessions_of(id)):
		return _error(BUSY, 503)
	_log_out(id)
	return {"name": name}


## Removes the saved rounds and rating in `game`, or in every game for "".
func _wipe_scores(body: Dictionary, actor: String) -> Dictionary:
	var id := _id(body)
	if accounts.player(id).is_empty():
		return _missing()
	var reason := AdminRules.line(body.get("reason"), AdminRules.REASON_MAX)
	if reason.is_empty():
		return _error("Cần ghi lý do.", 422)
	var game := AdminRules.line(body.get("game"), 40)
	var removed := {}
	var ok := accounts.audited(actor, "wipe_scores", AccountStore.audit_player(id), reason, {"game": game},
			int(clock.call()), func() -> bool:
				removed.merge(accounts.remove_scores(id, game))
				return int(removed.get("scores", 0)) + int(removed.get("ratings", 0)) > 0)
	if ok:
		return removed
	# Something was found but could not be saved: not "nothing to remove".
	var nothing := not removed.is_empty() and int(removed.scores) + int(removed.ratings) == 0
	return _error("Không có điểm nào để xóa.", 404) if nothing else _error(BUSY, 503)


func _log_out(id: int) -> void:
	var peer := login.peer_of(id)
	if peer != 0:
		log_out.call(peer)


func _is_admin(row: Dictionary) -> bool:
	return (config.hashes as PackedStringArray).has(hash_of(str(row.google_sub)))


## No row came back: the account does not exist, or the database did not answer (a lock).
func _missing() -> Dictionary:
	return _error(NO_ACCOUNT, 404) if accounts.count() > 0 else _error(BUSY, 503)


static func _id(body: Dictionary, key: String = "id") -> int:
	return int(body[key]) if AdminRules.whole(body.get(key)) and body[key] > 0 else 0


# --- questions ---

func _questions(_body: Dictionary, _actor: String) -> Dictionary:
	var editing := content.editing()
	var rows: Array = []
	for subject: String in editing.subjects:
		for entry: Dictionary in editing.subjects[subject].questions:
			var row := entry.duplicate()
			row.subject = subject
			rows.append(row)
	return {"rows": rows, "draft": editing.draft, "changes": content.changes(editing.subjects),
			"differences": content.differences(editing.subjects) if editing.draft else [], "active": content.bank_id,
			"revisions": accounts.revisions(ServerContent.QUESTIONS, ServerContent.PUBLISHED_KEPT),
			"slots": AdminRules.slots(editing.subjects),
			"limits": {"text": QuestionBank.MAX_TEXT, "choice": QuestionBank.MAX_CHOICE, "why": QuestionBank.MAX_WHY}}


func _question_save(body: Dictionary, actor: String) -> Dictionary:
	var id := str(body.get("id", ""))
	var old := content.question(id) if not id.is_empty() else {}
	if not id.is_empty() and old.is_empty():
		return _error("Không có câu hỏi này.", 404)
	if not old.is_empty() and str(old.kind) != "text":
		return _error("Câu có hình minh họa chỉ sửa được trong mã nguồn.", 422)
	var entry := {"subject": id.get_slice("_", 1) if not id.is_empty() else str(body.get("subject", "")),
			"text": AdminRules.line(body.get("text"), 1000), "why": AdminRules.line(body.get("why"), 1000),
			"note": AdminRules.line(body.get("note"), 300), "answer": AdminRules.tidy(body.get("answer")),
			"category": body.get("category"), "difficulty": AdminRules.tidy(body.get("difficulty")),
			"choices": (body.choices as Array).map(AdminRules.line.bind(1000)) if body.get("choices") is Array else []}
	var errors := AdminRules.question_errors(entry)
	if not QuestionBank.SUBJECTS.has(StringName(str(entry.subject))):
		errors.append("Chưa chọn môn")
	if not errors.is_empty():
		return _error("Câu hỏi chưa đạt.", 422, errors)
	if not old.is_empty() and old.merged({"note": ""}) == old.merged(ServerContent.entry_fields(entry), true):
		return {"id": id, "unchanged": true}
	var result := {}
	if not accounts.audited(actor, "question_save", "question:%s" % (id if not id.is_empty() else "new"), "", {},
			int(clock.call()), content.save_question.bind(id, entry, actor, result)):
		return _error(BUSY, 503)
	return {"id": result.id}


func _question_hide(body: Dictionary, actor: String) -> Dictionary:
	var id := str(body.get("id", ""))
	var hidden: bool = body.get("hidden") == true
	var old := content.question(id)
	if old.is_empty():
		return _error("Không có câu hỏi này.", 404)
	if (old.get("hidden") == true) == hidden:
		return {}
	if not accounts.audited(actor, "question_hide" if hidden else "question_show", "question:" + id, "", {},
			int(clock.call()), content.hide_question.bind(id, hidden, actor)):
		return _error(BUSY, 503)
	return {}


## Takes one question's changes out of the draft. `exists`: whether the question is still there.
func _question_revert(body: Dictionary, actor: String) -> Dictionary:
	var id := str(body.get("id", ""))
	if content.question(id).is_empty() and content.in_use(id).is_empty():
		return _error("Không có câu hỏi này.", 404)
	if not content.editing().draft:
		return _error("Không có bản nháp.", 409)
	if not accounts.audited(actor, "question_revert", "question:" + id, "", {}, int(clock.call()),
			content.revert_question.bind(id, actor)):
		return _error(BUSY, 503)
	return {"exists": not content.question(id).is_empty()}


func _questions_check(_body: Dictionary, _actor: String) -> Dictionary:
	var editing := content.editing()
	return {"errors": content.bank_problems(editing.subjects), "warnings": AdminRules.bank_warnings(editing.subjects),
			"changes": content.changes(editing.subjects), "differences": content.differences(editing.subjects),
			"draft": editing.draft}


func _questions_publish(body: Dictionary, actor: String) -> Dictionary:
	var editing := content.editing()
	if not editing.draft:
		return _error("Không có bản nháp để xuất bản.", 409)
	return _publish(editing.subjects, "questions_publish", {}, body, actor)


func _questions_discard(_body: Dictionary, actor: String) -> Dictionary:
	if not accounts.audited(actor, "questions_discard", "questions", "", {}, int(clock.call()),
			accounts.drop_draft.bind(ServerContent.QUESTIONS)):
		return _error(BUSY, 503)
	return {}


## Publishes the body of an older revision again, or goes back to the packaged bank (`id` 0). The draft goes.
func _questions_restore(body: Dictionary, actor: String) -> Dictionary:
	if not AdminRules.whole(body.get("id")):
		return _error("Không có bản này.", 404)
	var id := int(body.id)
	if id == 0:
		return _publish({}, "questions_restore", {"from": 0}, body, actor)
	var row := accounts.revision(id)
	if row.is_empty() or str(row.kind) != ServerContent.QUESTIONS or int(row.published_at) == 0:
		return _error("Không có bản này.", 404)
	if str(row.body_json).is_empty():
		return _publish({}, "questions_restore", {"from": 0}, body, actor)
	var subjects: Variant = ServerContent.read_bank(str(row.body_json))
	if subjects == null:
		return _error("Bản này không đọc được.", 422)
	return _publish(subjects, "questions_restore", {"from": id}, body, actor)


func _publish(subjects: Dictionary, action: String, detail: Dictionary, body: Dictionary, actor: String) -> Dictionary:
	var checked := subjects if not subjects.is_empty() else content.packaged()
	var errors := content.bank_problems(checked)
	if not errors.is_empty():
		return _error("Chưa xuất bản được.", 422, errors)
	var changed := content.changes(checked)
	var result := {}
	var note := AdminRules.line(body.get("note"), AdminRules.NOTE_MAX)
	if not accounts.audited(actor, action, "questions", note, detail.merged(changed), int(clock.call()),
			content.publish_bank.bind(subjects, note, actor, result)):
		return _error(BUSY, 503)
	content.use_bank(int(result.id), subjects)
	return {"id": result.id, "changes": changed}


# --- daily challenges and the first quest ---

func _daily(_body: Dictionary, _actor: String) -> Dictionary:
	var latest := content.daily_latest()
	var now := int(clock.call())
	var today := DailyRules.day_of(now)
	var event := content.daily.active_event(now)
	return {"rows": latest.rows, "id": latest.id, "starts": latest.day, "today": today,
			"now": content.daily.picked(today, event).map(func(challenge: DailyChallenge) -> Dictionary:
				return {"id": String(challenge.challenge_id), "text": challenge.text, "reward": challenge.reward}),
			"preview": content.preview(latest.rows, today + 1, PREVIEW_DAYS),
			"revisions": accounts.revisions(ServerContent.DAILY, ServerContent.PUBLISHED_KEPT),
			"metrics": AdminRules.most_table(), "limits": {"text": AdminRules.CHALLENGE_TEXT_MAX,
					"reward_min": AdminRules.MIN_REWARD, "reward_max": AdminRules.MAX_REWARD}}


## The challenges of an older revision (`id` 0: the packaged ones), for the editor to start from.
func _daily_revision(body: Dictionary, _actor: String) -> Dictionary:
	if AdminRules.whole(body.get("id")) and int(body.id) == 0:
		return {"rows": content.packaged_rows()}
	var row := accounts.revision(_id(body))
	var rows: Variant = ServerContent.read_rows(str(row.body_json)) if str(row.get("kind", "")) == ServerContent.DAILY else null
	return {"rows": rows} if rows != null else _error("Không có bản này.", 404)


func _daily_check(body: Dictionary, _actor: String) -> Dictionary:
	var rows: Array = content.merged_rows(body.rows) if body.get("rows") is Array else []
	var errors := AdminRules.pool_errors(rows)
	if not errors.is_empty():
		return {"errors": errors, "warnings": [], "preview": []}
	var warnings: Array = []
	for row: Dictionary in rows:
		for warning in AdminRules.challenge_warnings(row):
			warnings.append("%s: %s" % [row.text, warning])
	return {"errors": [], "warnings": warnings,
			"preview": content.preview(rows, DailyRules.day_of(int(clock.call())) + 1, PREVIEW_DAYS)}


func _daily_save(body: Dictionary, actor: String) -> Dictionary:
	var rows: Array = content.merged_rows(body.rows) if body.get("rows") is Array else []
	var errors := AdminRules.pool_errors(rows)
	if not errors.is_empty():
		return _error("Chưa lưu được.", 422, errors)
	# The page started from another version (a second tab, another admin): saving would undo that one.
	if not AdminRules.whole(body.get("base")) or int(body.base) != int(content.daily_latest().id):
		return _error("Đã có bản mới hơn được lưu từ nơi khác. Tải lại trang rồi sửa tiếp.", 409)
	var result := {}
	var note := AdminRules.line(body.get("note"), AdminRules.NOTE_MAX)
	if not accounts.audited(actor, "daily_save", "daily", note, {"on": AdminRules.challenges(rows).size(), "all": rows.size()},
			int(clock.call()), content.save_daily.bind(rows, note, actor, result)):
		return _error(BUSY, 503)
	content.use_daily()
	return {"id": result.id, "starts": result.day}


## How far the players are in the first quest: how many have not begun, are at each step, and have finished.
func _quests(_body: Dictionary, _actor: String) -> Dictionary:
	var quest: QuestDefinition = load("res://data/quests/quest_orientation_day.tres")
	var steps: Array = quest.objectives.map(func(step: QuestObjective) -> Dictionary: return {"text": step.description, "count": 0})
	var waiting := 0
	var done := 0
	var rows: Variant = accounts.quest_progress(FIRST_QUEST)
	if rows == null:
		return {"title": quest.title, "steps": null}  # the page says so: it is no zero
	for row: Dictionary in rows:
		var count := int(row.count)
		var status := int(row.status) if row.status != null else GameState.QuestStatus.NOT_STARTED
		var step := int(row.step) if row.step != null else 0
		if status == GameState.QuestStatus.COMPLETED:
			done += count
		elif status == GameState.QuestStatus.ACTIVE and step >= 0 and step < steps.size():
			steps[step].count += count
		else:
			waiting += count
	return {"title": quest.title, "steps": steps, "not_started": waiting, "done": done}
