class_name ConnectionWiring
extends RefCounted
## What happens when the server cannot be reached or the connection drops (audit 2026-11-24), created by the shell:
## the ConnectionScreen holds the controls (MENU) until the player connects again (Thử lại) or chooses to walk the
## campus without a server (Xem thử trường). Before this the game went on silently after a short notice.

## The player chose to go on without a server: nothing is saved.
signal offline_started

var net: NetClient
var screen: ConnectionScreen
var modes: ModeController
## True while this screen, not the login or room screen, is what holds MENU.
var _holds_menu: bool = false


func _init(client: NetClient, connection_screen: ConnectionScreen, mode_controller: ModeController) -> void:
	net = client
	screen = connection_screen
	modes = mode_controller
	net.connect_failed.connect(_on_failed)
	net.connection_lost.connect(_open.bind(NetClient.LOST_TEXT))
	net.connected.connect(_on_connected)
	screen.retry_requested.connect(_on_retry)
	screen.offline_requested.connect(_on_offline)


func _open(title: String) -> void:
	# Another overlay may hold the controls (a minigame, a dialogue): the screen still shows above it.
	_holds_menu = modes.request(ModeController.Mode.MENU) or _holds_menu
	screen.open(title, true, net.outdated)


## An old build (PD-082) is told to load the page again; anything else may try again.
func _on_failed() -> void:
	_open(NetClient.OUTDATED_TEXT if net.outdated else NetClient.FAILED_TEXT)


## Thử lại connects again; for an old build on the Web it loads the page again, which brings the new build.
func _on_retry() -> void:
	if net.outdated and OS.has_feature("web"):
		JavaScriptBridge.eval("window.location.reload()")
		return
	net.connect_to(net.server_url)


## Connected: the shell opens the login screen, which holds MENU from here on.
func _on_connected() -> void:
	_holds_menu = false
	screen.close()


func _on_offline() -> void:
	screen.close()
	if _holds_menu:
		_holds_menu = false
		modes.release(ModeController.Mode.MENU)
	offline_started.emit()
