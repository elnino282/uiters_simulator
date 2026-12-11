class_name DiscordCallbackPage
extends RefCounted
## The page the player's browser shows when Discord sends it back to the server (PD-104): the result of the link in
## Vietnamese, in the colours of privacy.html (UI_STYLE paper and ink), with the way back to the game. No script; every
## value from outside is escaped.

const TITLE_OK := "Đã liên kết Discord"
const TITLE_FAILED := "Chưa liên kết được Discord"
const BACK := "Quay lại tab UITERS SIMULATOR để tiếp tục chơi. Bạn có thể đóng tab này."


## A successful link to `username` (`display_name` may be "").
static func linked(username: String, display_name: String) -> String:
	var who := "@" + username + ("" if display_name.is_empty() else " (" + display_name + ")")
	return render(true, TITLE_OK, "Tài khoản UITERS của bạn đã liên kết với " + who + ".")


static func refused(reason: DiscordRules.Refusal) -> String:
	return render(false, TITLE_FAILED, DiscordRules.refusal_text(reason))


## The page for a request the HTTP layer turned away (400, 404, 429, 503, 504…).
static func for_status(status: int) -> String:
	match status:
		429:
			return refused(DiscordRules.Refusal.RATE_LIMITED)
		503:
			return refused(DiscordRules.Refusal.BUSY)
		504:
			return refused(DiscordRules.Refusal.DISCORD_UNAVAILABLE)
		404:
			return render(false, "Không tìm thấy trang", "Trang này không có trên máy chủ UITERS SIMULATOR.")
	return refused(DiscordRules.Refusal.BAD_REQUEST)


static func render(ok: bool, title: String, message: String) -> String:
	return """<!DOCTYPE html>
<html lang="vi">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<meta name="robots" content="noindex">
<title>%s · UITERS SIMULATOR</title>
<style>
body { margin: 0; min-height: 100vh; display: flex; align-items: center; justify-content: center; background: #222034;
	color: #222034; font: 17px/1.6 system-ui, sans-serif; }
main { max-width: 26rem; margin: 1rem; padding: 1.5rem; background: #eee5cf; border: 3px solid #674c3b;
	box-shadow: 0 0 0 1px #222034; text-align: center; }
img { width: 64px; height: 64px; image-rendering: pixelated; }
h1 { font-size: 1.4rem; line-height: 1.3; margin: .5rem 0; color: %s; }
p { margin: .5rem 0; }
.back { color: #3f3f55; }
</style>
</head>
<body>
<main>
<img src="/opening/logo.png" alt="">
<p class="back"><strong>UITERS SIMULATOR</strong></p>
<h1>%s</h1>
<p>%s</p>
<p class="back">%s</p>
</main>
</body>
</html>
""" % [escape(title), "#527a49" if ok else "#914b4b", escape(title), escape(message), escape(BACK)]


static func escape(text: String) -> String:
	return text.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace("\"", "&quot;") \
			.replace("'", "&#39;")
