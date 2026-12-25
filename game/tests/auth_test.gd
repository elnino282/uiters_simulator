extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/auth_test.gd
## G3 accounts (PD-048): Google ID tokens signed with an RSA key made at run time (no key is stored in the repo) and
## checked by GoogleIdToken; the JWKS → key conversion; AccountStore on SQLite (memory and a file that survives a
## reopen); NetConfig; and a real server: dev login off, joining before login, Google login creating and reloading an
## account, one peer per account (the newest), refused tokens, and the joined name saved to the account. Accounts from outside UIT
## (PD-100): a Gmail, another school's Workspace and an 8-digit Gmail log in with a made-up student number they keep.
## Sessions (PD-088): the stored hash and its expiry, a session login after a Google one, a refused session, logout.
## Rotation (SEC-L2): the store's swap, grace, absolute lifetime, delete-all and schema 10 → 11 migration; over real logins
## (a fake server clock) a new token at each session login, the old one once within its grace and refused after it, the
## 90-day end of a session used every 29 days, and Đăng xuất mọi nơi ending another window's token.
## Takeover (NET-07): a login of an account that is online elsewhere takes the session over, the old window is told and
## closed, and its room is left as a lost connection.
## Old data (DATA-04): the server's hourly cleanup with a fake clock drops old letters and expired sessions, and a
## deleted account leaves neither its name nor its student number in the database file (secure_delete).
## Locks (DATA-05): a write waits for a short transaction of another connection to the same file, and one that waits
## too long fails with a warning naming it.

const CLIENT_ID := "test-client.apps.googleusercontent.com"
const KID := "test-kid"
## The nonce of the pure token checks; a server test uses the one the server gave the connection (PD-109).
const NONCE := "test-nonce"
const TEST_DB := "user://test_accounts.db"
const WIPE_DB := "user://test_secure_delete.db"
const DAY := 86400
const LOCK_DB := "user://test_accounts_lock.db"

var _private: CryptoKey
var _public: CryptoKey


func run_tests() -> void:
	_make_keys()
	_test_tokens()
	_test_rules_and_config()
	_test_store()
	_test_store_indexes()
	_test_store_lock()
	_test_session_store()
	_test_cleanup()
	_test_secure_delete()
	await _test_server()
	await _test_sessions()
	await _test_rotation()
	await _test_logout_everywhere()
	await _test_guests()


## A fresh 2048-bit key; its public half goes through the JWK path (n, e) like Google's keys do.
func _make_keys() -> void:
	var crypto := Crypto.new()
	_private = crypto.generate_rsa(2048)
	var jwk := _jwk_of(_private)
	_public = GoogleIdToken.key_from_jwk(jwk.n, jwk.e)
	check(_public != null, "A public key is rebuilt from the JWK's n and e")
	check_eq(_public.save_to_string(true), _private.save_to_string(true), "and matches the private key's public half")


func _claims(overrides: Dictionary = {}) -> Dictionary:
	var claims := {
		"iss": "https://accounts.google.com", "aud": CLIENT_ID, "sub": "1234567890", "hd": GoogleIdToken.DOMAIN,
		"email": "23520001@gm.uit.edu.vn", "email_verified": true, "name": "Nguyễn Văn A",
		"iat": int(Time.get_unix_time_from_system()), "exp": int(Time.get_unix_time_from_system()) + 3600,
		"nonce": NONCE,
	}
	claims.merge(overrides, true)
	return claims


func _token(claims: Dictionary, header: Dictionary = {"alg": "RS256", "kid": KID, "typ": "JWT"}) -> String:
	var head := GoogleIdToken.base64url_encode(JSON.stringify(header).to_utf8_buffer())
	var body := GoogleIdToken.base64url_encode(JSON.stringify(claims).to_utf8_buffer())
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	hashing.update((head + "." + body).to_ascii_buffer())
	var signature := Crypto.new().sign(HashingContext.HASH_SHA256, hashing.finish(), _private)
	return head + "." + body + "." + GoogleIdToken.base64url_encode(signature)


func _verify(token: String, client_id: String = CLIENT_ID, nonce: String = NONCE) -> GoogleIdToken.Reason:
	return GoogleIdToken.verify(token, {KID: _public}, client_id, Time.get_unix_time_from_system(), nonce).reason


## A token of `_claims(overrides)` for the connection of `net`: whatever `overrides` holds, it carries the nonce the
## server gave that connection (PD-109).
func _google(server: NetServer, net: NetClient, overrides: Dictionary = {}) -> String:
	var claims := _claims(overrides)
	claims.nonce = server.login.nonce_of(net.api.get_unique_id())
	return _token(claims)


func _test_tokens() -> void:
	var good := _token(_claims())
	var result := GoogleIdToken.verify(good, {KID: _public}, CLIENT_ID, Time.get_unix_time_from_system(), NONCE)
	check_eq(result.reason, GoogleIdToken.Reason.NONE, "A signed @gm.uit.edu.vn token is accepted")
	check_eq(result.claims.get("sub"), "1234567890", "and its claims are read")
	check_eq(GoogleIdToken.key_id(good), KID, "The kid is read from the header")
	check_eq(_verify(_token(_claims({"hd": "hcmus.edu.vn", "email": "a@hcmus.edu.vn"}))), GoogleIdToken.Reason.NONE, "Another school's account is accepted (PD-100)")
	var gmail := _claims({"email": "a@gmail.com"})
	gmail.erase("hd")
	check_eq(_verify(_token(gmail)), GoogleIdToken.Reason.NONE, "So is a personal Gmail")
	check(GoogleIdToken.is_uit(_claims()), "A UIT account is told apart by its hosted domain and email")
	check(not GoogleIdToken.is_uit(gmail), "a Gmail is not one")
	check(not GoogleIdToken.is_uit(_claims({"email": "23520001@gmail.com"})), "nor another email with UIT's hosted domain")
	var no_hd := _claims()
	no_hd.erase("hd")
	check(not GoogleIdToken.is_uit(no_hd), "nor a UIT email without the hosted domain")
	check_eq(_verify(_token(_claims({"email_verified": false}))), GoogleIdToken.Reason.UNVERIFIED_EMAIL, "An unverified email is refused")
	var no_nonce := _claims()
	no_nonce.erase("nonce")
	check_eq(_verify(_token(no_nonce)), GoogleIdToken.Reason.BAD_NONCE, "A token without a nonce is refused (PD-109)")
	check_eq(_verify(_token(_claims({"nonce": "other-login"}))), GoogleIdToken.Reason.BAD_NONCE, "and one with another login's nonce")
	check_eq(_verify(good, CLIENT_ID, ""), GoogleIdToken.Reason.BAD_NONCE, "A check without a nonce to expect refuses every token")
	var past := int(Time.get_unix_time_from_system()) - 600
	check_eq(_verify(_token(_claims({"exp": past}))), GoogleIdToken.Reason.EXPIRED, "An expired token is refused")
	var just_now := int(Time.get_unix_time_from_system()) - 30
	check_eq(_verify(_token(_claims({"exp": just_now}))), GoogleIdToken.Reason.NONE, "A token expired within the 60 s skew passes")
	check_eq(_verify(_token(_claims({"aud": "other-client"}))), GoogleIdToken.Reason.BAD_AUDIENCE, "A token for another client is refused")
	check_eq(_verify(good, ""), GoogleIdToken.Reason.BAD_AUDIENCE, "No client ID configured: refused")
	check_eq(_verify(_token(_claims({"iss": "https://evil.example"}))), GoogleIdToken.Reason.BAD_ISSUER, "Another issuer is refused")
	var parts := good.split(".")
	var forged := GoogleIdToken.base64url_encode(JSON.stringify(_claims({"email": "x@gm.uit.edu.vn", "sub": "999"})).to_utf8_buffer())
	check_eq(_verify(parts[0] + "." + forged + "." + parts[2]), GoogleIdToken.Reason.BAD_SIGNATURE, "Changed claims break the signature")
	check_eq(_verify(_token(_claims(), {"alg": "RS256", "kid": "other"})), GoogleIdToken.Reason.UNKNOWN_KEY, "An unknown kid is refused")
	check_eq(_verify(_token(_claims(), {"alg": "none", "kid": KID})), GoogleIdToken.Reason.BAD_ALGORITHM, "alg none is refused")
	check_eq(_verify("not.a-token"), GoogleIdToken.Reason.MALFORMED, "A malformed token is refused")


func _test_rules_and_config() -> void:
	check_eq(LoginRules.from_token(GoogleIdToken.Reason.EXPIRED), LoginRules.Refusal.EXPIRED, "Expired maps to its message")
	check_eq(LoginRules.from_token(GoogleIdToken.Reason.UNVERIFIED_EMAIL), LoginRules.Refusal.UNVERIFIED_EMAIL, "Unverified email has its message")
	check_eq(LoginRules.from_token(GoogleIdToken.Reason.BAD_SIGNATURE), LoginRules.Refusal.BAD_TOKEN, "Other token problems read as one message")
	check_eq(LoginRules.from_token(GoogleIdToken.Reason.BAD_NONCE), LoginRules.Refusal.BAD_TOKEN, "and so does a wrong nonce")
	for reason: int in LoginRules.REFUSAL_TEXT:
		check(not LoginRules.refusal_text(reason).is_empty(), "Login refusal %d has a message" % reason)
	check_eq(LoginRules.default_name("  Nguyễn  Văn A "), "Nguyễn Văn A", "Google's name becomes the default display name")
	check_eq(LoginRules.default_name("Nguyễn Hoàng Phương Thảo Nhi"), "", "A name over 16 characters is left for the player to type")
	# Google writes `name` given name first ("Quỳnh Hồ Ngọc"); a Vietnamese name reads family name first.
	check_eq(LoginRules.default_name("Quỳnh Hồ Ngọc", "Hồ Ngọc", " Quỳnh "), "Hồ Ngọc Quỳnh", "Family name, then given name")
	check_eq(LoginRules.default_name("Quỳnh Hồ Ngọc", "", "Quỳnh"), "Quỳnh Hồ Ngọc", "Without both parts Google's name is kept")
	check_eq(LoginRules.name_from_claims({"name": "Quỳnh Hồ Ngọc", "family_name": "Hồ Ngọc", "given_name": "Quỳnh"}), "Hồ Ngọc Quỳnh", "The claims give the name in that order")
	check_eq(LoginRules.name_from_claims({"name": "Nguyễn Văn A"}), "Nguyễn Văn A", "Claims with only `name` still give a name")
	check_eq(GoogleKeys.max_age(PackedStringArray(["Cache-Control: public, max-age=19800, must-revalidate"])), 19800.0, "Key cache time comes from max-age")
	check(NetConfig.dev_login(PackedStringArray(["--dev-login"]), false), "--dev-login turns dev login on")
	check(not NetConfig.dev_login(PackedStringArray(["--dev-login"]), true), "but never in a release build")
	check(not NetConfig.dev_login(PackedStringArray(), false), "Off by default")
	check_eq(NetConfig.db_path(PackedStringArray(["--db", "/srv/uiters.db"])), "/srv/uiters.db", "--db picks the database file")
	check_eq(NetConfig.db_path(PackedStringArray()), AccountStore.DEFAULT_PATH, "Default database file")
	check_eq(NetConfig.google_client_id(PackedStringArray(["--google-client-id=abc"])), "abc", "--google-client-id overrides the setting")
	var release_id := str(ProjectSettings.get_setting(NetConfig.CLIENT_ID_SETTING))
	var dev_id := str(ProjectSettings.get_setting(NetConfig.CLIENT_ID_DEV_SETTING))
	check(not dev_id.is_empty() and dev_id != release_id, "A separate dev OAuth client is set")
	check_eq(NetConfig.google_client_id(PackedStringArray(), false), dev_id, "A debug build uses the dev client")
	check_eq(NetConfig.google_client_id(PackedStringArray(), true), release_id, "A release build uses the release client")
	check_eq(NetConfig.google_client_id(PackedStringArray(["--google-client-id=abc"]), true), "abc", "--google-client-id wins in a release build too")


func _test_store() -> void:
	var store := AccountStore.new()
	check(store.open(AccountStore.MEMORY), "An in-memory database opens")
	check_eq(store.schema_version(), AccountStore.SCHEMA_VERSION, "Schema version is recorded")
	var first := store.find_or_create("google:1", "Lan")
	check(first.is_new and first.id > 0 and first.name == "Lan", "A new account is created")
	var again := store.find_or_create("google:1", "Khác")
	check(not again.is_new and again.id == first.id and again.name == "Lan", "The same subject finds the same account")
	store.set_name(first.id, "Lan Anh")
	check_eq(store.player(first.id).get("name"), "Lan Anh", "The name can change")
	check_eq(store.find_or_create("google:2", "Minh").id, first.id + 1, "Another subject gets another account")
	check_eq(store.count(), 2, "Two accounts")
	store.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_DB))
	var file_store := AccountStore.new()
	check(file_store.open(TEST_DB), "A database file opens")
	var id: int = file_store.find_or_create("google:3", "Thu").id
	file_store.close()
	var reopened := AccountStore.new()
	reopened.open(TEST_DB)
	check_eq(reopened.player(id).get("name"), "Thu", "Accounts survive closing and reopening the file (a server restart)")
	reopened.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_DB))


## PERF-06: the per-player lookups of scores, sessions, friendships and match players search an index; none scans its
## table (EXPLAIN QUERY PLAN says SCAN for a full pass, SEARCH ... (key=?) for an index lookup on that key).
func _test_store_indexes() -> void:
	var store := AccountStore.new()
	store.open(AccountStore.MEMORY)
	var queries := {
		"rounds_between": ["""SELECT game FROM scores WHERE player_id = ? AND created_at >= ? AND created_at < ?
				ORDER BY created_at""", [1, 0, 9], "player_id="],
		"best_score": ["""SELECT MAX(score) FROM scores WHERE player_id = ? AND game = ? AND song_id = ?
				AND created_at >= ?""", [1, "g", "", 0], "player_id="],
		"last_detail": ["""SELECT detail_json FROM scores WHERE player_id = ? AND game = ? AND song_id = ?
				ORDER BY created_at DESC LIMIT 1""", [1, "g", ""], "player_id="],
		"delete_sessions_of": ["DELETE FROM sessions WHERE player_id = ?", [1], "player_id="],
		"rotate_session": ["DELETE FROM sessions WHERE replaced_by = ?", ["h"], "replaced_by="],
		"delete_session": ["DELETE FROM sessions WHERE token_hash = ? OR replaced_by = ?", ["h", "h"], "replaced_by="],
		"friendship": ["""SELECT status FROM friendships
				WHERE (user_a = ? AND user_b = ?) OR (user_a = ? AND user_b = ?)""", [1, 2, 2, 1], "INDEX friendships_by_"],
		"friends_of": ["SELECT user_a FROM friendships WHERE (user_a = ? OR user_b = ?) AND status = 1", [1, 1], "user_b="],
		"rated_meetings": ["SELECT COUNT(*) FROM match_players WHERE player_id = ?", [1], "player_id="],
	}
	for name: String in queries:
		var plan := store._select("EXPLAIN QUERY PLAN " + str(queries[name][0]), queries[name][1])
		var details := " | ".join(PackedStringArray(plan.map(
				func(row: Dictionary) -> String: return str(row.get("detail", "")))))
		check(details.contains(str(queries[name][2])) and not details.contains("SCAN"),
				"%s searches an index by %s (%s)" % [name, queries[name][2], details])
	store.close()


## Two stores on one file, as the server and the moderation CLI: the first holds a write transaction.
func _test_store_lock() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(LOCK_DB))
	var first := AccountStore.new()
	var second := AccountStore.new()
	check(first.open(LOCK_DB) and second.open(LOCK_DB), "Two stores open one database file")
	var id: int = first.find_or_create("google:lock", "Lan").id
	# A transaction shorter than the busy timeout, on another thread: the write on this one waits for it.
	var held := Semaphore.new()
	var holder := Thread.new()
	holder.start(func() -> bool:
		return first.transaction(func() -> bool:
			held.post()
			OS.delay_msec(100)  # half the busy timeout
			return true))
	held.wait()
	check(second.add_score(id, "test", 5, 1.0, "{}", 100) > 0, "A round is saved after waiting for a short lock")
	check(holder.wait_to_finish(), "The other transaction commits")
	# A lock held past the timeout (this thread holds it, so it cannot end while the write waits): the write fails
	# after waiting, and the log names it.
	expect_error("SQL error: database is locked")
	var warnings := WarningLog.new()
	OS.add_logger(warnings)
	var waited := [0]
	first.transaction(func() -> bool:
		var start := Time.get_ticks_msec()
		check_eq(second.add_score(id, "test", 6, 1.0, "{}", 101), 0, "A write fails when the lock outlasts the timeout")
		waited[0] = Time.get_ticks_msec() - start
		return false)
	OS.remove_logger(warnings)
	check(waited[0] * 4 >= AccountStore.BUSY_TIMEOUT_MS * 3, "It waited for the lock first (%d ms)" % waited[0])
	check(warnings.lines.any(func(line: String) -> bool: return line.contains("add_score")), "The failed write is logged by name")
	check_eq(second.best_score(id, "test"), 5, "Only the first round is saved")
	first.close()
	second.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(LOCK_DB))


func _test_server() -> void:
	var server := (load(NetTestSupport.SERVER_SCENE) as PackedScene).instantiate() as NetServer
	server.name = "Server"
	server.start_on_ready = false
	server.client_id = CLIENT_ID
	var keys := GoogleKeys.new()
	keys.fetch_enabled = false
	keys.set_keys({KID: _public})
	server.google_keys = keys
	server.add_child(keys)
	root.add_child(server)
	check_eq(NetTestSupport.start_on_free_port(server), OK, "The server starts")
	check(server.cleanup != null and server.get_tree().physics_frame.is_connected(server.cleanup.tick),
			"The server ticks its hourly cleanup")
	var clients: Array = []
	for branch in ["A", "B", "C"]:
		var client: Dictionary = NetTestSupport.make_client(self, "Client" + branch)
		clients.append(client)
	var a := clients[0].net as NetClient
	var b := clients[1].net as NetClient
	var c := clients[2].net as NetClient
	var a_info := record(a.auth_info)
	var a_refused := record(a.login_refused)
	var a_in := record(a.logged_in)
	var a_join_refused := record(a.join_refused)
	a.connect_to(NetTestSupport.url(server))
	check(await _wait(func() -> bool: return a_info.size() == 1), "On connect the server says how to log in")
	var a_nonce := server.login.nonce_of(a.api.get_unique_id())
	check_eq(a_info[0] if not a_info.is_empty() else [], [false, CLIENT_ID, a_nonce], "No dev login, the OAuth client ID and a nonce")
	check_eq(a_nonce.length(), 64, "The nonce is 32 random bytes, in hex (PD-109)")
	a.join("Lan", RoomRules.PUBLIC_CODE)
	check(await _wait(func() -> bool: return a_join_refused.size() == 1), "Joining before login is refused")
	check_eq(a_join_refused[0][0] if not a_join_refused.is_empty() else -1, RoomRules.Refusal.NOT_LOGGED_IN, "with 'log in first'")
	a.login_dev("Lan")
	check(await _wait(func() -> bool: return a_refused.size() == 1), "Dev login is refused when the server has it off")
	check_eq(a_refused[0][0] if not a_refused.is_empty() else -1, LoginRules.Refusal.DEV_LOGIN_OFF, "with its reason")
	a.login_google(_google(server, a, {"email_verified": false}))
	check(await _wait(func() -> bool: return a_refused.size() == 2), "A token with an unverified email is refused")
	check_eq(a_refused[1][0] if a_refused.size() > 1 else -1, LoginRules.Refusal.UNVERIFIED_EMAIL, "with its message")
	a.login_google(_google(server, a, {"exp": int(Time.get_unix_time_from_system()) - 600}))
	check(await _wait(func() -> bool: return a_refused.size() == 3), "An expired token is refused")
	check_eq(a_refused[2][0] if a_refused.size() > 2 else -1, LoginRules.Refusal.EXPIRED, "with the expiry message")
	a.login_google(_token(_claims({"nonce": "made-up"})))
	check(await _wait(func() -> bool: return a_refused.size() == 4), "A token without this connection's nonce is refused")
	check_eq(a_refused[3][0] if a_refused.size() > 3 else -1, LoginRules.Refusal.BAD_TOKEN, "as a bad token")
	var token := _google(server, a)
	a.login_google(token)
	check(await _wait(func() -> bool: return a_in.size() == 1), "A valid token logs in")
	check_eq(server.login.nonce_of(a.api.get_unique_id()), "", "and uses the nonce up")
	check_eq(a_in[0] if not a_in.is_empty() else [], ["Nguyễn Văn A", "", true, ""], "A new account named after the Google profile, with no look yet")
	check_eq(server.accounts.count(), 1, "The server stored one account")

	b.connect_to(NetTestSupport.url(server))
	check(await _wait(func() -> bool: return b.is_online()), "B connects")

	# G4: the character creator's profile.
	var b_profile := record(b.profile_refused)
	b.save_profile("Bình", &"major_se", "{}")
	check(await _wait(func() -> bool: return b_profile.size() == 1), "A peer that is not logged in cannot save a profile")
	var saved := record(a.profile_saved)
	var refused := record(a.profile_refused)
	var good := '{"skin":"skin_tan","hair_style":"bun","hair_colour":"hair_black","top":"hoodie","bottom":"kaki","lanyard":true}'
	for case: Array in [["x", &"major_se", good, LoginRules.Refusal.BAD_NAME], ["He Thong", &"major_se", good, LoginRules.Refusal.BAD_NAME],
			["Lan vcl", &"major_se", good, LoginRules.Refusal.BAD_NAME], ["Lan Anh", &"major_none", good, LoginRules.Refusal.BAD_MAJOR],
			["Lan Anh", &"major_se", good.replace("hoodie", "uit_polo"), LoginRules.Refusal.BAD_LOOK],
			["Lan Anh", &"major_se", good.replace("bun", "mohawk"), LoginRules.Refusal.BAD_LOOK]]:
		var before := refused.size()
		a.save_profile(case[0], case[1], case[2])
		check(await _wait(func() -> bool: return refused.size() == before + 1), "Profile refused: %s / %s" % [case[0], case[1]])
		check_eq(refused[-1][0] if refused.size() > before else -1, case[3], "with reason %d" % case[3])
	a.save_profile("Lan Anh", &"major_se", good)
	check(await _wait(func() -> bool: return saved.size() == 1), "A valid profile is saved")
	var stored: String = saved[0][2] if not saved.is_empty() else ""
	var stored_look := AvatarLook.from_json(stored, load("res://data/avatar/avatar_catalog.tres"))
	check(stored_look.get_id(&"hair_style") == &"bun" and not stored_look.lanyard, "The look is kept, the lanyard is the server's to give")
	var row := server.accounts.player(server.login.account_of(_peer_of(server, clients[0])))
	check(row.get("major") == "major_se" and row.get("avatar_json") == stored and row.get("name") == "Lan Anh", "The account stores name, major and look")

	a.join("Lan Anh", RoomRules.PUBLIC_CODE)
	check(await _wait(func() -> bool: return a.room_code == RoomRules.PUBLIC_CODE), "After login A joins UIT")
	var account_id := server.login.account_of(server.members(RoomRules.PUBLIC_CODE)[0])
	check_eq(server.accounts.player(account_id).get("name"), "Lan Anh", "The name A joined with is saved to the account")
	var server_room := server.lobby.room(RoomRules.PUBLIC_CODE)
	check(await _wait(func() -> bool: return server_room.player_node(_peer_of(server, clients[0])) != null), "A's node is spawned")
	var a_node := server_room.player_node(_peer_of(server, clients[0]))
	check(a_node != null and a_node.avatar_json == stored, "A's spawned node carries the saved look")
	# NET-07: the same account logging in from another window takes the session over.
	var a_lost := record(a.connection_lost)
	var c_in := record(c.logged_in)
	c.connect_to(NetTestSupport.url(server))
	check(await _wait(func() -> bool: return c.is_online()), "C connects")
	var c_refused := record(c.login_refused)
	c.login_google(token)
	check(await _wait(func() -> bool: return c_refused.size() == 1), "A's ID token replayed on another connection is refused")
	check(c_in.is_empty() and server.login.peer_of(account_id) == _peer_of(server, clients[0]), "and A keeps its account")
	c.login_google(_google(server, c))
	check(await _wait(func() -> bool: return c_in.size() == 1), "The same Google account logs in again from another window")
	check_eq(c_in[0] if not c_in.is_empty() else [], ["Lan Anh", "major_se", false, stored], "and gets its saved account back, with major and look")
	check(await _wait(func() -> bool: return a.taken_over and a_lost.size() == 1),
			"A is told the account came in elsewhere, and its connection closes")
	check(server.members(RoomRules.PUBLIC_CODE).is_empty() and server.login.peer_of(account_id) == _peer_of(server, clients[2]),
			"A left its room, and the account is C's")
	check(server._room_holds.has(account_id), "A left it as a lost connection: the room is held for the account (NET-12)")
	check(await _wait(func() -> bool: return server._taken_over.is_empty()), "Its connection closed on the server too")
	check_eq(server.accounts.count(), 1, "No second account is created")
	# An account made before the name order was fixed still has Google's order, unless the player changed it.
	server.accounts.find_or_create("google:777", "An Trần Văn")
	var b_in := record(b.logged_in)
	b.login_google(_google(server, b, {"sub": "777", "name": "An Trần Văn", "family_name": "Trần Văn", "given_name": "An"}))
	check(await _wait(func() -> bool: return b_in.size() == 1), "An older account logs in")
	check_eq(b_in[0][0] if not b_in.is_empty() else "", "Trần Văn An", "and its untouched default name is put family name first")
	check_eq(server.accounts.player(server.login.account_of(_peer_of(server, clients[1]))).get("name"), "Trần Văn An", "and stored that way")
	NetTestSupport.cleanup(server, clients)


func _test_session_store() -> void:
	var store := AccountStore.new()
	store.open(AccountStore.MEMORY)
	var id: int = store.find_or_create("google:9", "Lan").id
	var hash := "abc".sha256_text()
	check(store.create_session(id, hash, 1000, 100), "A session is stored by its hash")
	check_eq(store.session_player(hash, 500), id, "A valid session finds its account")
	check_eq(store.session_player(hash, 1000), 0, "A session is not accepted once it expired")
	check_eq(store.session_player("other".sha256_text(), 500), 0, "An unknown token finds nothing")
	store.create_session(id, "old".sha256_text(), 150, 100)
	store.create_session(id, "new".sha256_text(), 9000, 200)
	check_eq(store.session_count(), 2, "Adding a session drops the expired ones")
	store.delete_session(hash)
	check_eq(store.session_player(hash, 200), 0, "A deleted session is gone")
	store.close()
	_test_session_rotation()
	_test_session_migration()


## SEC-L2: a session login swaps the token; the old one stays for one more login within its grace, and the chain keeps
## the time it started (the absolute lifetime). Đăng xuất mọi nơi ends every session of one account.
func _test_session_rotation() -> void:
	var store := AccountStore.new()
	store.open(AccountStore.MEMORY)
	var id: int = store.find_or_create("google:rot", "Lan").id
	var other: int = store.find_or_create("google:other", "Minh").id
	var t0 := "t0".sha256_text()
	var t1 := "t1".sha256_text()
	var t2 := "t2".sha256_text()
	var t3 := "t3".sha256_text()
	store.create_session(id, t0, 10000, 100)
	check(store.rotate_session(t0, t1, 20000, 1120, 1000), "A session's token is swapped for a new one")
	check_eq(store.session_player(t1, 1000), id, "The new token finds the account")
	check_eq(store.session(t1, 1000).created_at, 100, "and keeps the time the session started")
	check_eq(store.session(t0, 1000).replaced_by, t1, "The old token names its successor")
	check_eq(store.session_player(t0, 1119), id, "and stays valid during its grace")
	check_eq(store.session_player(t0, 1120), 0, "but not after it")
	check(not store.rotate_session(t0, t2, 20000, 1220, 1120), "An old token past its grace swaps for nothing")
	check(store.rotate_session(t0, t2, 20000, 1150, 1100), "Within its grace the old token logs in once more")
	check(store.session_player(t0, 1100) == 0 and store.session_player(t1, 1100) == 0,
			"which ends it and the successor nobody received")
	check_eq(store.session_player(t2, 1100), id, "and leaves only the newest token")
	check(not store.rotate_session(t0, t3, 20000, 1150, 1100), "A second login with the old token is refused")
	check(store.rotate_session(t2, t3, 20000, 1300, 1200), "The newest token swaps again")
	check(store.rotate_session(t3, "t4".sha256_text(), 20000, 1400, 1250), "and its successor too, once it is used")
	check_eq(store.session_player(t2, 1250), 0, "which ends the grace of the token before it")
	check_eq(store.session(t3, 1250, 0).created_at, 100, "Every token of the chain keeps when it started")
	check_eq(store.session(t3, 1250, 100), {}, "and none is accepted once the chain is older than its lifetime")
	store.delete_session("t4".sha256_text())
	check_eq(store.session_count(), 0, "A logout ends the token and the one still in its grace")
	store.create_session(id, "a".sha256_text(), 9000, 100)
	store.create_session(id, "b".sha256_text(), 9000, 100)
	store.create_session(other, "c".sha256_text(), 9000, 100)
	check(store.delete_sessions_of(id), "Đăng xuất mọi nơi")
	check(store.session_player("a".sha256_text(), 200) == 0 and store.session_player("b".sha256_text(), 200) == 0,
			"ends every session of the account")
	check_eq(store.session_player("c".sha256_text(), 200), other, "and no other account's")
	store.close()


## A schema-10 file (no sessions.replaced_by) opens at the current schema; its sessions stay valid and rotate.
func _test_session_migration() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_DB))
	var store := AccountStore.new()
	store.open(TEST_DB)
	var id: int = store.find_or_create("google:mig", "Lan").id
	store._exec("DROP TABLE sessions")
	store._exec("""CREATE TABLE sessions (token_hash TEXT PRIMARY KEY, player_id INTEGER NOT NULL REFERENCES players(id),
			expires_at INTEGER NOT NULL, created_at INTEGER NOT NULL)""")
	store._exec("INSERT INTO sessions VALUES (?, ?, 9000, 100)", ["m".sha256_text(), id])
	store._exec("UPDATE meta SET value = '10' WHERE key = 'schema_version'")
	store.close()
	check(store.open(TEST_DB), "A schema-10 file opens with this build")
	check_eq(store.schema_version(), AccountStore.SCHEMA_VERSION, "at the current schema (11)")
	check_eq(store.session_player("m".sha256_text(), 200), id, "Its session still logs in")
	check(store.rotate_session("m".sha256_text(), "n".sha256_text(), 9500, 1200, 1000), "and rotates")
	store.close()
	check(store.open(TEST_DB) and store.schema_version() == AccountStore.SCHEMA_VERSION, "Opening it again changes nothing")
	check_eq(store.session_player("n".sha256_text(), 1000), id, "and keeps the new token")
	store.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_DB))


## Fifteen days in which nobody sends a letter or logs in: the hourly cleanup alone drops the letters older than 14 days
## and the expired sessions, and keeps the rest.
func _test_cleanup() -> void:
	var store := AccountStore.new()
	store.open(AccountStore.MEMORY)
	var a := int(store.find_or_create("google:20", "An").id)
	var b := int(store.find_or_create("google:21", "Binh").id)
	var start := 1_800_000_000
	var unix := [start]
	var cleanup := ServerCleanup.new(store)
	cleanup.clock = func() -> int: return unix[0]
	var old := store.add_letter(a, b, "[0,1]", 0, start)
	var recent := store.add_letter(a, b, "[0,2]", 0, start + 2 * DAY)
	store.create_session(a, "short".sha256_text(), start + DAY, start)
	store.create_session(b, "long".sha256_text(), start + 30 * DAY, start)
	cleanup.tick()
	store.create_session(a, "brief".sha256_text(), start + 1, start)
	check_eq(store.session_count(), 3, "The first tick runs at once and keeps what is still valid")
	unix[0] = start + ServerCleanup.INTERVAL_SECONDS - 1
	cleanup.tick()
	check_eq(store.session_count(), 3, "Less than an hour later it does not run again")
	unix[0] = start + ServerCleanup.INTERVAL_SECONDS
	cleanup.tick()
	check_eq(store.session_count(), 2, "An hour later it drops the session that expired meanwhile")
	while unix[0] < start + 15 * DAY:
		unix[0] += 600
		cleanup.tick()
	check(store.letter(old).is_empty() and not store.letter(recent).is_empty(),
			"After 15 days the letter older than 14 days is gone and the newer one stays")
	check(store.session_count() == 1 and store.session_player("long".sha256_text(), unix[0]) == b,
			"and only the session that has not expired is left")
	store.close()


## A deleted account's name, Google subject and student number are not left in the database file (PRAGMA secure_delete).
func _test_secure_delete() -> void:
	var path := ProjectSettings.globalize_path(WIPE_DB)
	DirAccess.remove_absolute(path)
	var store := AccountStore.new()
	store.open(WIPE_DB)
	var id := int(store.find_or_create("google:wipe-subject-7731", "Quach Thi Wipe").id)
	store.set_mssv(id, "23529876")
	# A look and progress as long as real ones: the row the deletion empties shrinks, which leaves old bytes behind
	# unless SQLite overwrites them.
	store.set_profile(id, "Quach Thi Wipe", "major_khmt", JSON.stringify({"look": range(40)}))
	store.set_progress(id, JSON.stringify({"steps": range(60)}))
	store.create_session(id, "wipe".sha256_text(), 2000, 1000)
	store.find_or_create("google:22", "Minh")
	store.close()
	var secrets := ["Quach Thi Wipe", "wipe-subject-7731", "23529876"]
	check(secrets.all(func(text: String) -> bool: return _file_has(path, text)), "Before the deletion the file holds them")
	store = AccountStore.new()
	store.open(WIPE_DB)
	check(store.delete_account(id, 1500), "The account is deleted")
	store.close()
	check(not secrets.any(func(text: String) -> bool: return _file_has(path, text)),
			"After delete_account the file holds neither the name, the subject nor the student number")
	DirAccess.remove_absolute(path)


## Whether the file at `path` contains `text` in UTF-8.
func _file_has(path: String, text: String) -> bool:
	var bytes := FileAccess.get_file_as_bytes(path).hex_encode()
	var needle := text.to_utf8_buffer().hex_encode()
	var at := bytes.find(needle)
	while at != -1 and at % 2 != 0:
		at = bytes.find(needle, at + 1)
	return at != -1


## A Google login hands out a session token; it logs in without Google (and a lost connection picks up with it), moves
## its expiry on, survives no logout, and an unknown or expired one is refused.
func _test_sessions() -> void:
	var server := (load(NetTestSupport.SERVER_SCENE) as PackedScene).instantiate() as NetServer
	server.name = "Server"
	server.start_on_ready = false
	server.client_id = CLIENT_ID
	var keys := GoogleKeys.new()
	keys.fetch_enabled = false
	keys.set_keys({KID: _public})
	server.google_keys = keys
	server.add_child(keys)
	root.add_child(server)
	check_eq(NetTestSupport.start_on_free_port(server), OK, "The server starts")
	var clients: Array = [NetTestSupport.make_client(self, "SessionA"), NetTestSupport.make_client(self, "SessionB")]
	var a := clients[0].net as NetClient
	var b := clients[1].net as NetClient
	var a_session := record(a.session_received)
	var a_in := record(a.logged_in)
	a.connect_to(NetTestSupport.url(server))
	check(await _wait(func() -> bool: return a.is_online()), "A connects")
	a.login_google(_google(server, a, {"sub": "s1"}))
	check(await _wait(func() -> bool: return a_session.size() == 1), "A Google login gets a session token")
	var token: String = a_session[0][0] if not a_session.is_empty() else ""
	check_eq(token.length(), 64, "32 random bytes, in hex")
	check_eq(server.accounts.session_count(), 1, "The server stores one session")
	check_eq(server.accounts.session_player(token, int(Time.get_unix_time_from_system())), 0, "but never the token itself")
	check_eq(a._last_login, [NetLobby.LOGIN_SESSION, token], "A lost connection would be picked up with the session, not the ID token")
	a.disconnect_from_server()
	check(await _wait(func() -> bool: return server.login._account_of.is_empty()), "A leaves")
	var b_in := record(b.logged_in)
	var b_refused := record(b.login_refused)
	b.connect_to(NetTestSupport.url(server))
	check(await _wait(func() -> bool: return b.is_online()), "B connects (a reload of the page)")
	b.login_session("not-a-token")
	check(await _wait(func() -> bool: return b_refused.size() == 1), "An unknown session is refused")
	check_eq(b_refused[0][0] if not b_refused.is_empty() else -1, LoginRules.Refusal.SESSION_EXPIRED, "as expired")
	var b_session := record(b.session_received)
	b.login_session(token)
	check(await _wait(func() -> bool: return b_in.size() == 1), "The saved session logs in without Google")
	check_eq(b_in[0][0] if not b_in.is_empty() else "", "Nguyễn Văn A", "into the same account")
	check(await _wait(func() -> bool: return b_session.size() == 1), "and gets a new token for it (SEC-L2)")
	var b_token: String = b_session[0][0] if not b_session.is_empty() else ""
	check(b_token.length() == 64 and b_token != token, "another one")
	check_eq(b._last_login, [NetLobby.LOGIN_SESSION, b_token], "which a lost connection would pick up with")
	var hash := b_token.sha256_text()
	var rows := server.accounts._select("SELECT expires_at FROM sessions WHERE token_hash = ?", [hash])
	var expires: int = int(rows[0].expires_at) if not rows.is_empty() else 0
	check(expires >= int(Time.get_unix_time_from_system()) + (ServerLogin.SESSION_DAYS - 1) * 86400, "It expires 30 days on")
	a.connect_to(NetTestSupport.url(server))
	check(await _wait(func() -> bool: return a.is_online()), "A connects again")
	var a_refused := record(a.login_refused)
	var b_lost := record(b.connection_lost)
	a.login_session(token)
	check(await _wait(func() -> bool: return a_in.size() == 2), "The old token, in its grace, logs in from a second window (NET-07)")
	check(await _wait(func() -> bool: return b.taken_over and b_lost.size() == 1), "and the first window's is taken over")
	check_eq(b._last_login, [NetLobby.LOGIN_SESSION, b_token], "which keeps what it would log in with, for its Thử lại")
	var a_lost := record(a.connection_lost)
	var a_gone := record(a.disconnected)
	a.logout()
	check(await _wait(func() -> bool: return a_gone.size() == 1), "Logout: the server closes the connection")
	check(a_lost.is_empty(), "which is not a lost connection")
	check_eq(server.accounts.session_count(), 0, "and the session is deleted")
	check(not a.can_resume(), "Nothing is picked up after a logout")
	b.connect_to(NetTestSupport.url(server))
	check(await _wait(func() -> bool: return b.is_online() and not b.taken_over), "B connects again")
	b.login_session(token)
	check(await _wait(func() -> bool: return b_refused.size() == 2), "A logged-out session no longer logs in")
	check_eq(b_refused[1][0] if b_refused.size() > 1 else -1, LoginRules.Refusal.SESSION_EXPIRED, "as expired")
	check(a_refused.is_empty() and b_in.size() == 1, "Nothing else was refused, and B logged in once only")
	NetTestSupport.cleanup(server, clients)


## SEC-L2 over real logins, with the server's clock in the test's hands: each session login swaps the token; a
## reconnect whose new token was lost logs in with the old one once within GRACE_SECONDS; after the grace an old token is
## refused; and a session ends SESSION_MAX_DAYS after the login it started from, however often it is used.
func _test_rotation() -> void:
	var server := NetTestSupport.start_server(self)
	var now := [int(Time.get_unix_time_from_system())]
	server.login.clock = func() -> int: return now[0]
	var start: int = now[0]
	var client := NetTestSupport.make_client(self, "Rotate")
	var net := client.net as NetClient
	var tokens := record(net.session_received)
	net.connect_to(NetTestSupport.url(server))
	check(await _wait(func() -> bool: return net.is_online()), "A client connects")
	check(await NetTestSupport.login(self, client, "Xoay"), "and logs in")
	check(await _wait(func() -> bool: return tokens.size() == 1), "with a session token")
	var t0: String = tokens[-1][0] if not tokens.is_empty() else ""
	check_eq(await _relogin(server, client, t0), LoginRules.Refusal.NONE, "A reload logs in with it")
	check(await _wait(func() -> bool: return tokens.size() == 2), "and gets a new token")
	var t1: String = tokens[-1][0] if tokens.size() == 2 else ""
	check(t1.length() == 64 and t1 != t0, "another one")
	check_eq(net._last_login, [NetLobby.LOGIN_SESSION, t1], "which a lost connection picks up with")
	check_eq(server.login.session_of(net.api.get_unique_id()), t1.sha256_text(), "The server holds the new session")
	# NET-08: the connection was lost before the new token arrived; the reconnect still sends the old one.
	now[0] += 30
	check_eq(await _relogin(server, client, t0), LoginRules.Refusal.NONE, "Within its grace the old token logs in once more")
	check(await _wait(func() -> bool: return tokens.size() == 3), "and gets a new token")
	var t2: String = tokens[-1][0] if tokens.size() == 3 else ""
	check_eq(await _relogin(server, client, t0), LoginRules.Refusal.SESSION_EXPIRED, "A second login with the old token is refused")
	check_eq(await _relogin(server, client, t1), LoginRules.Refusal.SESSION_EXPIRED, "and so is the token nobody received")
	check_eq(await _relogin(server, client, t2), LoginRules.Refusal.NONE, "The newest token logs in")
	check(await _wait(func() -> bool: return tokens.size() == 4), "and is swapped too")
	var t3: String = tokens[-1][0] if tokens.size() == 4 else ""
	now[0] += ServerLogin.GRACE_SECONDS + 1
	check_eq(await _relogin(server, client, t2), LoginRules.Refusal.SESSION_EXPIRED, "After its grace an old token is refused")
	check_eq(await _relogin(server, client, t3), LoginRules.Refusal.NONE, "while the current one logs in")
	check(await _wait(func() -> bool: return tokens.size() == 5), "and is swapped")
	check_eq(server.accounts.session_count(), 2, "The server keeps the current session and the one just swapped")
	# Used every 29 days, the session still ends SESSION_MAX_DAYS after the first login.
	var token: String = tokens[-1][0]
	for day in [29, 58, 87]:
		now[0] = start + day * ServerLogin.DAY
		var count := tokens.size()
		check_eq(await _relogin(server, client, token), LoginRules.Refusal.NONE, "Day %d: the session logs in" % day)
		await _wait(func() -> bool: return tokens.size() > count)
		token = tokens[-1][0]
	var rows := server.accounts._select("SELECT expires_at FROM sessions WHERE token_hash = ?", [token.sha256_text()])
	check_eq(int(rows[0].expires_at) if not rows.is_empty() else 0, start + ServerLogin.SESSION_MAX_DAYS * ServerLogin.DAY,
			"Its last token expires 90 days after the first login, not 30 days after its use")
	now[0] = start + (ServerLogin.SESSION_MAX_DAYS + 1) * ServerLogin.DAY
	check_eq(await _relogin(server, client, token), LoginRules.Refusal.SESSION_EXPIRED, "Day 91: it is refused")
	NetTestSupport.cleanup(server, [client])


## Đăng xuất mọi nơi (SEC-L2): window B is online on the account with its own token; window A logs in on it, which closes
## B (one connection per account, NET-07). A logs out everywhere: its own connection closes as a logout does, every
## session of the account is gone, B's token no longer brings it back, and another account's session stays.
func _test_logout_everywhere() -> void:
	var server := NetTestSupport.start_server(self)
	var clients: Array = [NetTestSupport.make_client(self, "EverywhereA"), NetTestSupport.make_client(self, "EverywhereB"),
			NetTestSupport.make_client(self, "EverywhereC")]
	var a := clients[0].net as NetClient
	var b := clients[1].net as NetClient
	var c := clients[2].net as NetClient
	var b_tokens := record(b.session_received)
	for net: NetClient in [a, b, c]:
		net.connect_to(NetTestSupport.url(server))
	check(await _wait(func() -> bool: return a.is_online() and b.is_online() and c.is_online()), "Three windows connect")
	check(await NetTestSupport.login(self, clients[1], "Moi Noi"), "B logs in")
	check(await NetTestSupport.login(self, clients[2], "Nguoi Khac"), "C logs in on another account")
	check(await _wait(func() -> bool: return b_tokens.size() == 1), "B has a session token")
	var b_lost := record(b.connection_lost)
	check(await NetTestSupport.login(self, clients[0], "Moi Noi"), "A logs in on B's account")
	check(await _wait(func() -> bool: return b.taken_over and b_lost.size() == 1), "which closes B's connection")
	check_eq(server.accounts.session_count(), 3, "Three sessions: B's, A's and C's")
	var account := server.login.account_of(a.api.get_unique_id())
	var a_gone := record(a.disconnected)
	var a_lost := record(a.connection_lost)
	a.logout_everywhere()
	check(await _wait(func() -> bool: return a_gone.size() == 1), "Đăng xuất mọi nơi: the server closes A's connection")
	check(a_lost.is_empty() and not a.can_resume(), "which is not a lost connection, and nothing is picked up")
	check(await _wait(func() -> bool: return server.login.peer_of(account) == 0), "The account is online nowhere")
	check_eq(server.accounts._select("SELECT token_hash FROM sessions WHERE player_id = ?", [account]).size(), 0,
			"and has no session left")
	check_eq(server.accounts.session_count(), 1, "C's session stays")
	check(c.is_online() and server.login.is_logged_in(c.api.get_unique_id()), "and C stays online")
	check_eq(await _relogin(server, clients[1], str(b_tokens[0][0]) if not b_tokens.is_empty() else ""),
			LoginRules.Refusal.SESSION_EXPIRED, "B's token no longer logs in")
	NetTestSupport.cleanup(server, clients)


## Connects `client` again (a reload, or a lost connection picked up) and logs in with session `token`: NONE once logged
## in, else the refusal (-1 without an answer).
func _relogin(server: NetServer, client: Dictionary, token: String) -> int:
	var net := client.net as NetClient
	var old_peer: int = net.api.get_unique_id() if net.api != null else 0
	net.disconnect_from_server()
	await _wait(func() -> bool: return old_peer == 0 or not server.login.is_logged_in(old_peer))
	net.connect_to(NetTestSupport.url(server))
	if not await _wait(func() -> bool: return net.is_online()):
		return -1
	var answers := []
	var on_in := func(_name: String, _major: String, _is_new: bool, _look: String) -> void: answers.append(LoginRules.Refusal.NONE)
	var on_refused := func(reason: LoginRules.Refusal) -> void: answers.append(reason)
	net.logged_in.connect(on_in)
	net.login_refused.connect(on_refused)
	net.login_session(token)
	await _wait(func() -> bool: return not answers.is_empty())
	net.logged_in.disconnect(on_in)
	net.login_refused.disconnect(on_refused)
	return answers[0] if not answers.is_empty() else -1


## Accounts from outside UIT (PD-100): any verified Google account logs in; its student number is made up once, never
## read from its email, and kept. A UIT account keeps the number in its email. Tokens for another app, expired or
## changed stay refused.
func _test_guests() -> void:
	check_eq(LoginRules.guest_mssv(2026, 1234), "26991234", "A made-up student number: the year, 99, four digits")
	check_eq(LoginRules.guest_mssv(2026, 7), "26990007", "always eight digits")
	check(LoginRules.is_guest_mssv("26991234") and not LoginRules.is_guest_mssv("26521234") and not LoginRules.is_guest_mssv(""),
			"and told apart from a real one")
	var server := (load(NetTestSupport.SERVER_SCENE) as PackedScene).instantiate() as NetServer
	server.name = "Server"
	server.start_on_ready = false
	server.client_id = CLIENT_ID
	var keys := GoogleKeys.new()
	keys.fetch_enabled = false
	keys.set_keys({KID: _public})
	server.google_keys = keys
	server.add_child(keys)
	root.add_child(server)
	check_eq(NetTestSupport.start_on_free_port(server), OK, "The server starts")
	var client: Dictionary = NetTestSupport.make_client(self, "Guest")
	var net := client.net as NetClient
	var refused := record(net.login_refused)
	net.connect_to(NetTestSupport.url(server))
	check(await _wait(func() -> bool: return net.is_online()), "A player connects")
	var parts := _token(_claims()).split(".")
	var changed := GoogleIdToken.base64url_encode(JSON.stringify(_claims({"sub": "999"})).to_utf8_buffer())
	for bad: Array in [[_token(_claims({"aud": "other-client"})), LoginRules.Refusal.BAD_TOKEN, "for another app"],
			[_token(_claims({"exp": int(Time.get_unix_time_from_system()) - 600})), LoginRules.Refusal.EXPIRED, "that expired"],
			[parts[0] + "." + changed + "." + parts[2], LoginRules.Refusal.BAD_TOKEN, "that was changed"]]:
		var before := refused.size()
		net.login_google(bad[0])
		check(await _wait(func() -> bool: return refused.size() == before + 1), "A token %s is refused" % bad[2])
		check_eq(refused[-1][0] if not refused.is_empty() else -1, bad[1], "with its message")
	check_eq(server.accounts.count(), 0, "and makes no account")
	# [sub, hosted domain, email, the student number ("" for a made-up one)]
	for case: Array in [["u1", GoogleIdToken.DOMAIN, "23520001@gm.uit.edu.vn", "23520001"],
			["g1", "", "lan.nguyen@gmail.com", ""],
			["g2", "hcmus.edu.vn", "23120001@student.hcmus.edu.vn", ""],
			["g3", "", "23520001@gmail.com", ""]]:
		var claims := _claims({"sub": case[0], "hd": case[1], "email": case[2]})
		if str(case[1]).is_empty():
			claims.erase("hd")
		var first := await _mssv_after_login(server, client, claims)
		if not str(case[3]).is_empty():
			check_eq(first, case[3], "%s keeps the number in its email" % case[2])
			continue
		check(LoginRules.is_guest_mssv(first), "%s gets a made-up student number (%s)" % [case[2], first])
		check_eq(await _mssv_after_login(server, client, claims), first, "and the same one at the next login")
	check_eq(server.accounts.count(), 4, "Four accounts: the same email name on two services is two players")
	NetTestSupport.cleanup(server, [client])


## The account's student number after logging in with a token of `claims`; then the client leaves and connects again.
func _mssv_after_login(server: NetServer, client: Dictionary, claims: Dictionary) -> String:
	var net := client.net as NetClient
	if not net.is_online():
		net.connect_to(NetTestSupport.url(server))
		await _wait(func() -> bool: return net.is_online())
	net.login_google(_google(server, net, claims))
	await _wait(func() -> bool: return _peer_of(server, client) != 0)
	var mssv := str(server.accounts.player(server.login.account_of(_peer_of(server, client))).get("mssv", ""))
	net.disconnect_from_server()
	await _wait(func() -> bool: return server.login._account_of.is_empty())
	return mssv


func _peer_of(server: NetServer, client: Dictionary) -> int:
	var id: int = (client.net as NetClient).api.get_unique_id()
	return id if server.login.is_logged_in(id) else 0


func _wait(condition: Callable) -> bool:
	return await NetTestSupport.wait_until(self, condition)


## n and e of an RSA key, as base64url, read from its SubjectPublicKeyInfo DER.
func _jwk_of(key: CryptoKey) -> Dictionary:
	var pem := key.save_to_string(true)
	var body := ""
	for line in pem.split("\n"):
		if not line.begins_with("-----"):
			body += line.strip_edges()
	var der := Marshalls.base64_to_raw(body)
	var info := _read(der, 0)  # SEQUENCE
	var algorithm := _read(der, info.start)  # SEQUENCE (algorithm)
	var bits := _read(der, algorithm.end)  # BIT STRING
	var rsa := _read(der, bits.start + 1)  # SEQUENCE { n, e }
	var n := _read(der, rsa.start)
	var e := _read(der, n.end)
	return {"n": GoogleIdToken.base64url_encode(der.slice(n.start, n.end)), "e": GoogleIdToken.base64url_encode(der.slice(e.start, e.end))}


## One DER element at `at`: where its content starts and where the element ends.
func _read(der: PackedByteArray, at: int) -> Dictionary:
	var length := der[at + 1]
	var start := at + 2
	if length & 0x80:
		var count := length & 0x7F
		length = 0
		for i in count:
			length = (length << 8) | der[start + i]
		start += count
	return {"start": start, "end": start + length}


## Collects the warnings printed while it is added (push_warning goes through the loggers).
class WarningLog extends Logger:
	var lines: Array[String] = []

	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String, _editor_notify: bool,
			error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			lines.append(code + " " + rationale)
