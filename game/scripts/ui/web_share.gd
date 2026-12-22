class_name WebShare
extends RefCounted
## Hands a text the player passes on (a match link, a match or room code, a Discord name) to the system.
## A phone's browser often refuses the clipboard and has no key to paste with, so there the system's share sheet
## opens as well: it sends the text to another app or copies it. Call copy() from the button's press, which the
## browser asks for.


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
