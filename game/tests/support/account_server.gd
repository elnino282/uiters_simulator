extends RefCounted
## A real server on a database file, for the account_* suites (NetTestSupport.start_server keeps its accounts in memory).

## A dev-login server on `db_path`, with Google's keys from `keys` when given.
static func start(tree: SceneTree, db_path: String, keys: GoogleKeys = null, client_id: String = "") -> NetServer:
	var server := (load(NetTestSupport.SERVER_SCENE) as PackedScene).instantiate() as NetServer
	server.name = "Server"
	server.start_on_ready = false
	server.dev_login = true
	server.db_path = db_path
	server.client_id = client_id
	server.google_keys = keys
	tree.root.add_child(server)
	NetTestSupport.start_on_free_port(server)
	return server


## A client connected to `url`, not logged in.
static func connect_client(tree: SceneTree, url: String, branch: String) -> Dictionary:
	var client := NetTestSupport.make_client(tree, branch)
	var net := client.net as NetClient
	net.connect_to(url)
	await NetTestSupport.wait_until(tree, net.is_online)
	return client


## Sends a login with `send` and waits for the server's answer: {in: logged in, refusal, name, token}. `token_wait`: how
## long a token that may never come is waited for; a suite that needs it gives it longer.
static func answer(tree: SceneTree, net: NetClient, send: Callable, token_wait: float = 0.5) -> Dictionary:
	var out := {"in": false, "refusal": LoginRules.Refusal.NONE, "name": "", "token": ""}
	var on_in := func(name: String, _major: String, _new: bool, _look: String) -> void:
		out.merge({"in": true, "name": name}, true)
	var on_refused := func(reason: LoginRules.Refusal) -> void: out.refusal = reason
	var on_token := func(token: String) -> void: out.token = token
	net.logged_in.connect(on_in)
	net.login_refused.connect(on_refused)
	net.session_received.connect(on_token)
	send.call()
	await NetTestSupport.wait_until(tree, func() -> bool: return out.in or out.refusal != LoginRules.Refusal.NONE)
	if out.in:
		# The token follows the answer at once, unless the server could not save the session: then "" is the answer.
		out.has_token = await NetTestSupport.wait_until(tree, func() -> bool: return out.token != "", token_wait)
	net.logged_in.disconnect(on_in)
	net.login_refused.disconnect(on_refused)
	net.session_received.disconnect(on_token)
	return out


static func drop(client: Dictionary) -> void:
	(client.net as NetClient).disconnect_from_server()
	(client.holder as Node).free()
