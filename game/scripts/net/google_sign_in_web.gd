class_name GoogleSignInWeb
extends Node
## Google Sign-In on the Web build (G3): the HTML shell (game/web/shell.html) loads Google Identity Services and
## exposes `window.uitersGoogle`. This node asks it to draw Google's own button over a rect of the game (the "Đăng
## nhập bằng Google" slot of the login screen) and receives the ID token through a JavaScriptBridge callback. Outside the
## Web build, or when the shell lacks the bridge, it does nothing.

signal token_received(token: String)

var _callback: JavaScriptObject = null


func is_available() -> bool:
	return _bridge() != null


## Shows Google's button over `control` (its rect in the game's 640×360 viewport), for OAuth client `client_id`; the
## ID token will carry `nonce` (PD-109).
func show_button(client_id: String, nonce: String, control: Control) -> void:
	if not is_available():
		return
	if _callback == null:
		_callback = JavaScriptBridge.create_callback(_on_credential)
	# The page maps game coordinates to the canvas itself (integer scale, centred: window/stretch/* in project.godot),
	# since only it knows the canvas size in pixels.
	var rect := control.get_global_rect()
	var base := control.get_viewport().get_visible_rect().size
	var bridge = _bridge()  # Untyped: JavaScriptObject methods are called dynamically.
	bridge.show(client_id, nonce, rect.position.x, rect.position.y, rect.size.x, rect.size.y, base.x, base.y, _callback)


## WEB-01: the slot was pressed with a key, so the focus is on the canvas, not on Google's button. The page asks Google
## for its account chooser, or moves the page focus to Google's button when Google does not show it.
func prompt() -> void:
	var bridge = _bridge()
	if bridge != null:
		bridge.prompt()


func hide_button() -> void:
	var bridge = _bridge()
	if bridge != null:
		bridge.hide()


## Logout (PD-088): Google no longer picks this account by itself on the next sign-in. Does nothing off the Web.
static func sign_out() -> void:
	var bridge = JavaScriptBridge.get_interface("uitersGoogle") if OS.has_feature("web") else null
	if bridge != null:
		bridge.signOut()


func _bridge() -> JavaScriptObject:
	return JavaScriptBridge.get_interface("uitersGoogle") if OS.has_feature("web") else null


func _on_credential(args: Array) -> void:
	if not args.is_empty():
		token_received.emit(str(args[0]))
