extends SceneTreeTest
## Google's signing keys over HTTP (GoogleKeys, G3) and the login that depends on them: the server fetches a real key set
## from a key server on this machine, keeps it for its max-age, asks again for an unknown key at most once a minute, and
## goes on with what it has when the answer is an error or nonsense.
##   godot --headless --path game --fixed-fps 60 --script res://tests/account_google_test.gd
## GoogleKeys reads the system clock: the suite moves its two times back instead of waiting for minutes and hours.

const AccountServer := preload("res://tests/support/account_server.gd")
const Google := preload("res://tests/support/account_google.gd")

var _first := Google.SigningKey.new("key-1")
var _second := Google.SigningKey.new("key-2")


func run_tests() -> void:
	expect_error("Error parsing key '")  # the broken entry of the key set
	expect_error("Parse JSON failed")
	allow_error("Attempt to call RPC with unknown peer ID", "TB-08, recorded below")
	await _test_key_set()
	await _test_unknown_key()
	await _test_bad_answers()
	await _test_login()


func _test_key_set() -> void:
	var certs := _key_server()
	certs.publish([{"kty": "EC", "kid": "other-kind"}, "nonsense", _first, {"kty": "RSA", "kid": "broken", "n": "", "e": ""}])
	var keys := _keys(certs)
	var known := await _known(keys, "key-1")
	check_eq(certs.requests, 1, "The first login fetches the keys")
	check(known.has("key-1") and (known["key-1"] as CryptoKey).save_to_string(true) == _first.key.save_to_string(true), "The key is the one that was published")
	check(not known.has("other-kind"), "A key of another kind is left out")
	var left := keys._expires_at - Time.get_unix_time_from_system()
	check(left > 7190.0 and left <= 7200.0, "The keys are kept for the answer's max-age (%.0f s left)" % left)
	_age(keys, 7100.0)
	await _known(keys, "key-1")
	check_eq(certs.requests, 1, "Within the max-age they are not fetched again")
	_age(keys, 200.0)
	certs.publish([_first], "")
	await _known(keys, "key-1")
	check_eq(certs.requests, 2, "Past the max-age they are")
	left = keys._expires_at - Time.get_unix_time_from_system()
	check(left > GoogleKeys.DEFAULT_MAX_AGE - 10.0 and left <= GoogleKeys.DEFAULT_MAX_AGE, "An answer without a max-age is kept for the default (%.0f s left)" % left)
	await _free([certs, keys])


func _test_unknown_key() -> void:
	var certs := _key_server()
	certs.publish([_first])
	var keys := _keys(certs)
	# Two logins at once wait for the same answer.
	certs.hold = true
	var answers: Array = []
	for i in 2:
		_ask(keys, "key-1", answers)
	check(await NetTestSupport.wait_until(self, func() -> bool: return certs.requests > 0), "Two logins ask for the keys")
	await ticks(5)
	check(answers.is_empty(), "They wait for the answer")
	certs.hold = false
	check(await NetTestSupport.wait_until(self, func() -> bool: return answers.size() == 2), "Both get it")
	check(certs.requests == 1 and answers.all(func(known: Dictionary) -> bool: return known.has("key-1")), "from one request (%d)" % certs.requests)
	certs.publish([_second])
	for i in 5:
		check(not (await _known(keys, "made-up-%d" % i)).has("key-2"), "An unknown key within a minute of the last request is only looked up")
	check_eq(certs.requests, 1, "Tokens with made-up keys cannot make the server ask Google again and again")
	_age(keys, 61.0)
	var known := await _known(keys, "key-2")
	check(certs.requests == 2 and known.has("key-2") and not known.has("key-1"), "A minute later the new key is fetched and the withdrawn one is gone")
	await _free([certs, keys])


func _test_bad_answers() -> void:
	var certs := _key_server()
	certs.publish([_first])
	var keys := _keys(certs)
	await _known(keys, "key-1")
	var requests := 1
	for answer: Array in [["500 Internal Server Error", "{}"], ["200 OK", "{\"keys\": [{\"kty\""], ["200 OK", "<html>captive portal</html>"],
			["200 OK", "[1, 2]"], ["200 OK", "{\"keys\": []}"], ["", ""]]:
		var label := "%s %s" % [answer[0], answer[1]] if answer[0] != "" else "a connection closed without an answer"
		certs.status = answer[0]
		certs.body = answer[1]
		_age(keys, 7300.0)
		var known := await _known(keys, "key-1")
		requests += 1
		check_eq(certs.requests, requests, "It did ask for new keys: %s" % label)
		check(known.has("key-1"), "The keys it had stay in use after: %s" % label)
		await _known(keys, "key-1")
		check_eq(certs.requests, requests, "It asks again only after a minute: %s" % label)
	certs.publish([_second])
	_age(keys, 61.0)
	check((await _known(keys, "key-2")).has("key-2"), "The next good answer is taken")
	await _free([certs, keys])


func _test_login() -> void:
	var certs := _key_server()
	certs.status = "503 Service Unavailable"
	var keys := GoogleKeys.new()
	keys.certs_url = certs.url()
	root.add_child(keys)
	var server := AccountServer.start(self, AccountStore.MEMORY, keys, Google.CLIENT_ID)
	var clients: Array = []
	for branch: String in ["A", "B", "C"]:
		clients.append(await AccountServer.connect_client(self, NetTestSupport.url(server), branch))
	var a := clients[0].net as NetClient
	var b := clients[1].net as NetClient

	var answer := await _login(server, a, _first)
	check(not answer.in and answer.refusal == LoginRules.Refusal.BAD_TOKEN and server.accounts.count() == 0, "Without any key nobody gets in with a Google token")
	certs.publish([_first])
	_age(keys, 61.0)
	answer = await _login(server, a, _first)
	var row := server.accounts.player(server.login.account_of(a.api.get_unique_id()))
	check(answer.in and row.get("google_sub") == "google:700000000001" and row.get("mssv") == "23990001", "A token signed with a key fetched from the key server logs in")
	check_eq(certs.requests, 2, "with one more request")

	var forged := Google.SigningKey.new("key-1")
	answer = await _login(server, b, forged, {"sub": "700000000002"})
	check(not answer.in and answer.refusal == LoginRules.Refusal.BAD_TOKEN, "A token signed with another key under the same name is refused")
	certs.publish([_second])
	_age(keys, 61.0)
	answer = await _login(server, b, _second, {"sub": "700000000002"})
	check(answer.in and server.accounts.count() == 2, "After Google changed its keys the next login fetches the new one")

	# The player leaves while the server still waits for the keys.
	_age(keys, 7300.0)
	certs.hold = true
	var c := clients[2].net as NetClient
	var peer := c.api.get_unique_id()
	c.login_google(_second.token(server.login.nonce_of(peer), {"sub": "700000000003"}))
	check(await NetTestSupport.wait_until(self, func() -> bool: return certs.requests == 4), "A login waits for the keys")
	c.disconnect_from_server()
	check(await NetTestSupport.wait_until(self, func() -> bool: return not server.api.get_peers().has(peer)), "and its player leaves")
	var refreshed := record(keys.refreshed)
	certs.hold = false
	check(await NetTestSupport.wait_until(self, func() -> bool: return refreshed.size() == 1), "The keys come")
	await ticks(3)
	check(server.accounts.count() == 2 and server.login.logged_in_peers().size() == 2, "No account is made for a player who left")
	known_bug("TB-08", not _error_log.errors.keys().any(func(text: String) -> bool: return text.contains("unknown peer ID")),
			"The server answers the login of a player who left while it waited for Google's keys: the engine logs an error")
	NetTestSupport.cleanup(server, clients)
	await _free([certs, keys])


# --- helpers ---

func _key_server() -> Google.KeyServer:
	var certs := Google.KeyServer.new()
	root.add_child(certs)
	return certs


func _keys(certs: Google.KeyServer) -> GoogleKeys:
	var keys := GoogleKeys.new()
	keys.certs_url = certs.url()
	root.add_child(keys)
	return keys


func _ask(keys: GoogleKeys, kid: String, answers: Array) -> void:
	answers.append(await keys.keys_for(kid))


## The keys a login with `kid` gets; the suite fails when the login would wait forever.
func _known(keys: GoogleKeys, kid: String) -> Dictionary:
	var answers: Array = []
	_ask(keys, kid, answers)
	check(await NetTestSupport.wait_until(self, func() -> bool: return answers.size() == 1), "The keys are answered (%s)" % kid)
	return answers[0] if not answers.is_empty() else {}


## As if `seconds` had passed since the keys were fetched.
func _age(keys: GoogleKeys, seconds: float) -> void:
	keys._expires_at -= seconds
	keys._last_fetch -= seconds


func _login(server: NetServer, net: NetClient, key: Google.SigningKey, claims: Dictionary = {}) -> Dictionary:
	return await AccountServer.answer(self, net, net.login_google.bind(key.token(server.login.nonce_of(net.api.get_unique_id()), claims)))


## A frame later: the answer awaited last may have come from the signal of one of them.
func _free(nodes: Array) -> void:
	await ticks(1)
	for node: Node in nodes:
		node.free()
