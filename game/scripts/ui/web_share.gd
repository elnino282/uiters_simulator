class_name WebShare
extends RefCounted
## Also the links themselves (PD-115, PX-26): the game's page with the code after `#`, which the browser never sends to
## the server. MATCH leads to a friend's table, ROOM into a private room.
## Hands a text the player passes on (a match link, a match or room code, a Discord name) to the system.
## A phone's browser often refuses the clipboard and has no key to paste with, so there the system's share sheet
## opens as well: it sends the text to another app or copies it. Call copy() from the button's press, which the
## browser asks for.


const MATCH := "#match="
const ROOM := "#room="


## The game's page for a link: the page on show (Web), else the site of the public server; "" for a development server.
static func page(server_url: String) -> String:
	if OS.has_feature("web"):
		return str(JavaScriptBridge.eval("location.origin + location.pathname", true))
	if server_url.begins_with("wss://") and server_url.ends_with(NetConfig.SAME_ORIGIN_PATH):
		return "https://" + server_url.trim_prefix("wss://").trim_suffix(NetConfig.SAME_ORIGIN_PATH) + "/"
	return ""


## The link of `kind` (MATCH or ROOM) for `code` on `base`; "" when there is none to give.
static func link(base: String, kind: String, code: String) -> String:
	if not RoomRules.is_private_code(code) or not (base.begins_with("https://") or base.begins_with("http://")):
		return ""
	return base.get_slice("?", 0).get_slice("#", 0) + kind + code


## The code in the page's `#…` part when it is a link of `kind`, else "".
static func code_from(fragment: String, kind: String) -> String:
	if not fragment.begins_with(kind):
		return ""
	var code := RoomRules.normalize_code(fragment.trim_prefix(kind))
	return code if RoomRules.is_private_code(code) else ""


## The `#…` part of the page's address ("" outside the Web).
static func fragment() -> String:
	return str(JavaScriptBridge.eval("window.location.hash", true)) if OS.has_feature("web") else ""


## A link that did its work leaves the address, so that loading the page again does not follow it again.
static func clear_fragment() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("history.replaceState(history.state, '', location.pathname + location.search)", true)


## Puts `text` in the page's title, which a hidden tab still shows (PX-26); "" gives the title back.
static func call_back(text: String) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval(title_script(text), true)


## The page script of call_back(). The text goes in as JSON, never as script.
static func title_script(text: String) -> String:
	return "(function (text) { window.uitTitle = window.uitTitle || document.title; document.title = text || window.uitTitle; })(%s)" \
			% JSON.stringify(text)


## Puts `text` on the clipboard, as everywhere. On the Web with a touch screen and `navigator.share` it also opens
## the share sheet; true when it did.
static func copy(text: String) -> bool:
	DisplayServer.clipboard_set(text)
	if text.is_empty() or not OS.has_feature("web") or not DisplayServer.is_touchscreen_available():
		return false
	return bool(JavaScriptBridge.eval(share_script(text), true))


## What navigator.share gets: a link as `url` (the other app shows it as one), anything else as `text`.
static func share_data(text: String) -> Dictionary:
	return {"url": text} if text.begins_with("https://") or text.begins_with("http://") else {"text": text}


## The page script of copy(): false without navigator.share, else it opens the sheet (the player closing it is not
## an error) and gives true. The text goes in as JSON, never as script.
static func share_script(text: String) -> String:
	return "(function () { if (!navigator.share) { return false; } navigator.share(%s).catch(function () {}); return true; })()" \
			% JSON.stringify(share_data(text))
