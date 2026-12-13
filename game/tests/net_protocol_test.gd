extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/net_protocol_test.gd
## PD-082: the protocol version. The hello bytes; the RPC list still matches the fingerprint kept with VERSION; a
## client of the same version connects; a client of another version is not let in and is told its build is old, which
## the shell shows as "Tải lại trang".

const GAME_SCENE := "res://scenes/main/game.tscn"
const TEST_SETTINGS := "user://net_protocol_test_settings.cfg"


func run_tests() -> void:
	_test_hello()
	await _test_versions()
	await _test_shell()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


func _test_hello() -> void:
	check(NetProtocol.matches(NetProtocol.hello()), "This build's hello matches itself")
	check_eq(NetProtocol.version_of(NetProtocol.hello()), NetProtocol.VERSION, "and carries the version")
	check_eq(NetProtocol.version_of(("upl:%d" % (NetProtocol.VERSION + 1)).to_utf8_buffer()), NetProtocol.VERSION + 1, "Another version reads as that version")
	for junk: String in ["", "hello", "upl:", "upl:x", "1"]:
		check(not NetProtocol.matches(junk.to_utf8_buffer()), "'%s' is not this version" % junk)
	check_eq(NetProtocol.fingerprint(), NetProtocol.RPC_FINGERPRINT,
			"The @rpc list is the one of VERSION %d. If an RPC changed: raise NetProtocol.VERSION and set RPC_FINGERPRINT to '%s'" % [NetProtocol.VERSION, NetProtocol.fingerprint()])


func _test_versions() -> void:
	var server := NetTestSupport.start_server(self)
	var a: Dictionary = NetTestSupport.make_client(self, "A")
	var net_a := a.net as NetClient
	net_a.connect_to(NetTestSupport.url(server))
	check(await NetTestSupport.wait_until(self, func() -> bool: return net_a.is_online()), "A client of the same version connects")
	check(await NetTestSupport.login(self, a, "Minh Khoa") and not net_a.outdated, "and logs in")

	# The server moves on to the next version.
	server.protocol_version = NetProtocol.VERSION + 1
	var b: Dictionary = NetTestSupport.make_client(self, "B")
	var net_b := b.net as NetClient
	var joined := record(server.peer_joined)
	var failed := record(net_b.connect_failed)
	var connected := record(net_b.connected)
	net_b.connect_to(NetTestSupport.url(server))
	check(await NetTestSupport.wait_until(self, func() -> bool: return failed.size() >= 1), "A client of another version fails to connect")
	check(net_b.outdated and connected.is_empty() and not net_b.is_online(), "and knows its build is old; it never counts as connected")
	check(joined.is_empty(), "The server never treats it as a peer: no RPC reaches it")
	check(net_a.is_online(), "The client that was let in stays")
	NetTestSupport.cleanup(server, [a, b])
	await ticks(2)


func _test_shell() -> void:
	var server := NetTestSupport.start_server(self)
	server.protocol_version = NetProtocol.VERSION + 1
	var game := (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	game.net.server_url = NetTestSupport.url(server)
	root.add_child(game)
	var screen := game.connection_screen
	# The startup cover is visible before the server has replied.
	var card := screen.get_node("Card") as Control
	check(await NetTestSupport.wait_until(self, card.is_visible_in_tree), "An old build gets the connection error card")
	check_eq(screen.title_text(), NetClient.OUTDATED_TEXT, "which says the game has a new build")
	check_eq((screen.get_node("%Retry") as Button).text, ConnectionScreen.RELOAD, "and offers to load the page again")
	check_eq((screen.get_node("%Body") as Label).text, ConnectionScreen.RELOAD_BODY, "with the reason")
	check(not game.login_screen.visible, "The login screen does not open")
	screen.open(NetClient.FAILED_TEXT)
	check_eq((screen.get_node("%Retry") as Button).text, ConnectionScreen.RETRY, "Any other failure offers Thử lại as before")
	check_eq((screen.get_node("%Body") as Label).text, ConnectionScreen.BODY, "with the usual text")
	game.queue_free()
	NetTestSupport.cleanup(server, [])
	await ticks(2)
