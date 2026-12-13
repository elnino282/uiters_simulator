class_name AndroidSignIn
extends RefCounted
## The Android plugin of android/uiters_signin (PD-100): Google sign-in through Credential Manager, and the session token
## kept under an Android Keystore key. The plugin is only in the Gradle export ("Android Hosted"): find() is null in
## every other build. Tests pass their own object as the plugin.

signal token_received(token: String)
## `kind` is one of the plugin's reasons: "cancelled" by the player, "cancelled_away" when the game was out of sight
## meanwhile (Google's own pages, such as adding an account, end that way even when an account was added),
## "no_account" on the phone, or "unavailable".
signal failed(kind: String)

const PLUGIN := &"UitersSignIn"

var _plugin: Object


func _init(plugin: Object) -> void:
	_plugin = plugin
	# Deferred: the plugin emits from Android's own threads.
	_plugin.connect(&"token_received", _on_token, CONNECT_DEFERRED)
	_plugin.connect(&"sign_in_failed", _on_failed, CONNECT_DEFERRED)


static func is_installed() -> bool:
	return Engine.has_singleton(PLUGIN)


static func find() -> AndroidSignIn:
	return AndroidSignIn.new(Engine.get_singleton(PLUGIN)) if is_installed() else null


## Opens Google's account sheet; token_received or failed follows. `client_id` is the server's OAuth Web client; the ID
## token will carry `nonce` (PD-109).
func sign_in(client_id: String, nonce: String) -> void:
	_plugin.call(&"signIn", client_id, nonce)


## Logout: the next sign-in asks which Google account to use.
func sign_out() -> void:
	_plugin.call(&"signOut")


## Keeps the session token; an empty one erases it.
func save_session(token: String) -> void:
	_plugin.call(&"saveSession", token)


func load_session() -> String:
	return str(_plugin.call(&"loadSession"))


func _on_token(token: String) -> void:
	token_received.emit(token)


func _on_failed(kind: String) -> void:
	failed.emit(kind)
