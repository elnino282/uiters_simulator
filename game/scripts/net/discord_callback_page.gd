class_name DiscordCallbackPage
extends RefCounted
## The page the player's browser shows when Discord sends it back to the server (PD-105): the result of the link in
## Vietnamese, in the colours of privacy.html (UI_STYLE paper and ink), with the way back to the game. The Discord
## symbol (white on Blurple, its brand colours) is inline SVG, so the page loads nothing else and looks the same on a
## local server and behind Caddy. No script; every value from outside is escaped.

const TITLE_OK := "Đã liên kết Discord"
const TITLE_FAILED := "Chưa liên kết được Discord"
const LINKED_TEXT := "Tài khoản UITERS của bạn đã liên kết với tài khoản Discord này."
## Before the in-game name of the account the Discord account was linked to (SEC-M7: a player who opened someone else's
## link sees that the name is not theirs).
const LINKED_TO := "Liên kết Discord với tài khoản"
## The start page (SEC-M7): whose account is about to be linked, before anything goes to Discord.
const TITLE_CONFIRM := "Liên kết Discord"
## What the player agrees to when the link also turns on Huy hiệu Discord (PD-107), before anything goes to Discord.
const BADGES_NOTICE := "Bạn cũng nhận huy hiệu Discord: Discord sẽ biết tên trong game, năm học, tốt nghiệp, ĐRL, Elo cao nhất và ngày bắt đầu chơi của bạn. Không muốn nữa thì bấm Ngắt kết nối trong Cài đặt."
const BADGES_ON := "Để nhận vai trò theo tiến độ trong game, mở server UITERS trên Discord, bấm tên server rồi chọn Linked Roles."
const NOT_YOURS := "Nếu đây không phải tài khoản của bạn, hãy đóng trang này."
const CONTINUE := "Tiếp tục"
const BACK := "Quay lại tab UITERS SIMULATOR để tiếp tục chơi. Bạn có thể đóng tab này."
const BLURPLE := "#5865f2"
## The official Discord symbol (discord.com/branding, "Symbol, white"), viewBox 0 0 126.644 96.
const SYMBOL_PATH := "M81.15,0c-1.2376,2.1973-2.3489,4.4704-3.3591,6.794-9.5975-1.4396-19.3718-1.4396-28.9945,0-.985-2.3236-2.1216-4.5967-3.3591-6.794-9.0166,1.5407-17.8059,4.2431-26.1405,8.0568C2.779,32.5304-1.6914,56.3725.5312,79.8863c9.6732,7.1476,20.5083,12.603,32.0505,16.0884,2.6014-3.4854,4.8998-7.1981,6.8698-11.0623-3.738-1.3891-7.3497-3.1318-10.8098-5.1523.9092-.6567,1.7932-1.3386,2.6519-1.9953,20.281,9.547,43.7696,9.547,64.0758,0,.8587.7072,1.7427,1.3891,2.6519,1.9953-3.4601,2.0457-7.0718,3.7632-10.835,5.1776,1.97,3.8642,4.2683,7.5769,6.8698,11.0623,11.5419-3.4854,22.3769-8.9156,32.0509-16.0631,2.626-27.2771-4.496-50.9172-18.817-71.8548C98.9811,4.2684,90.1918,1.5659,81.1752.0505l-.0252-.0505ZM42.2802,65.4144c-6.2383,0-11.4159-5.6575-11.4159-12.6535s4.9755-12.6788,11.3907-12.6788,11.5169,5.708,11.4159,12.6788c-.101,6.9708-5.026,12.6535-11.3907,12.6535ZM84.3576,65.4144c-6.2637,0-11.3907-5.6575-11.3907-12.6535s4.9755-12.6788,11.3907-12.6788,11.4917,5.708,11.3906,12.6788c-.101,6.9708-5.026,12.6535-11.3906,12.6535Z"


## A successful link to `username` (`display_name` may be "", and is left out when it repeats the username): the
## game account it was linked to (`game_name`, the in-game name) and the Discord account on a card under the title; with
## `badges`, how to get the roles.
static func linked(username: String, display_name: String, game_name: String = "", badges: bool = false) -> String:
	var card := """<div class="account">%s<div class="who"><strong>@%s</strong>%s</div></div>""" % [
			_symbol("small"), escape(username),
			"" if display_name in ["", username] else "<span>" + escape(display_name) + "</span>"]
	if badges:
		card += """<p class="note">%s</p>""" % escape(BADGES_ON)
	if game_name.strip_edges().is_empty():
		return render(true, TITLE_OK, LINKED_TEXT, card)
	var lead := """<p class="lead">%s <strong class="game">%s</strong></p>""" % [escape(LINKED_TO), escape(game_name)]
	return render(true, TITLE_OK, "", lead + card)


## The start page: names the game account (`game_name`) and posts the one-time `start_id` back to `action` with
## Tiếp tục; with `badges` it says what Discord will receive. The page's referrer policy is `origin`, so the POST keeps its Origin header (ServerDiscord checks it).
static func confirm(game_name: String, start_id: String, action: String, badges: bool = false) -> String:
	var lead := """<p class="lead">%s <strong class="game">%s</strong></p>""" % [escape(LINKED_TO),
			escape(game_name if not game_name.strip_edges().is_empty() else "?")]
	if badges:
		lead += """<p class="note">%s</p>""" % escape(BADGES_NOTICE)
	var form := ("""<form method="post" action="%s"><input type="hidden" name="t" value="%s">""" % [escape(action),
			escape(start_id)]) + """<button class="go" type="submit">%s</button></form>""" % escape(CONTINUE)
	return render(true, TITLE_CONFIRM, "", lead + form, NOT_YOURS, true)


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


## `title`, `message` and `back` are plain text; `extra` is HTML this class built (its outside values already escaped).
## `pending` is the start page: an arrow in the wood colour instead of the result mark.
static func render(ok: bool, title: String, message: String, extra: String = "", back: String = BACK,
		pending: bool = false) -> String:
	var mark := """<svg class="mark-icon" viewBox="0 0 16 16" aria-hidden="true"><path d="%s"/></svg>""" % (
			"M3.5 8h9M9 4.5l3.5 3.5-3.5 3.5" if pending else "M3.5 8.5l3 3 6-7" if ok else "M4.5 4.5l7 7M11.5 4.5l-7 7")
	var body := ("" if message.is_empty() else "<p class=\"lead\">%s</p>" % escape(message)) + extra if ok \
			else "<p class=\"reason\">%s</p>" % escape(message)
	return """<!DOCTYPE html>
<html lang="vi">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<meta name="robots" content="noindex">
%s<title>%s · UITERS SIMULATOR</title>
<style>
:root { --paper: #eee5cf; --ink: #222034; --soft: #3f3f55; --meta: #987051; --wood: #674c3b; --line: #c49a6c;
	--state: %s; --blurple: %s; }
* { box-sizing: border-box; }
body { margin: 0; min-height: 100vh; display: flex; align-items: center; justify-content: center; padding: 1rem;
	background: var(--ink); color: var(--ink); font: 16px/1.55 system-ui, -apple-system, "Segoe UI", sans-serif; }
main { width: 100%%; max-width: 24rem; padding: 2rem 1.75rem 1.25rem; background: var(--paper);
	border: 3px solid var(--wood); border-radius: 6px; box-shadow: 0 0 0 1px var(--ink), 0 12px 32px rgba(0, 0, 0, .35);
	text-align: center; }
.badge { position: relative; width: 64px; height: 64px; margin: 0 auto 1rem; }
.tile { display: flex; align-items: center; justify-content: center; width: 64px; height: 64px; border-radius: 14px;
	background: var(--blurple); }
.tile svg { width: 40px; fill: #fff; }
.mark { position: absolute; right: -8px; bottom: -8px; display: flex; align-items: center; justify-content: center;
	width: 28px; height: 28px; border-radius: 50%%; background: var(--state); border: 3px solid var(--paper); }
.mark-icon { width: 14px; height: 14px; fill: none; stroke: #fff; stroke-width: 2.4; stroke-linecap: round;
	stroke-linejoin: round; }
h1 { margin: 0 0 .5rem; font-size: 1.35rem; line-height: 1.3; color: var(--state); }
p { margin: 0; }
.lead { color: var(--soft); }
.lead .game { color: var(--ink); overflow-wrap: anywhere; }
.reason { padding: .75rem 1rem; background: #f6f0e1; border: 1px solid var(--line); border-radius: 4px;
	color: var(--soft); }
.note { margin-top: 1rem; color: var(--soft); font-size: .95rem; }
.account { display: flex; align-items: center; gap: .75rem; margin: 1rem 0 0; padding: .75rem 1rem; text-align: left;
	background: #f6f0e1; border: 1px solid var(--line); border-radius: 4px; }
.account .tile { flex: none; width: 36px; height: 36px; border-radius: 8px; }
.account .tile svg { width: 22px; }
.who { display: flex; flex-direction: column; min-width: 0; line-height: 1.35; }
.who strong, .who span { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.who span { color: var(--meta); font-size: .9rem; }
.go { width: 100%%; margin-top: 1rem; padding: .7rem 1rem; border: 0; border-radius: 4px; background: var(--blurple);
	color: #fff; font: inherit; font-weight: 700; cursor: pointer; }
.go:hover { filter: brightness(1.1); }
.go:focus-visible { outline: 3px solid var(--ink); outline-offset: 2px; }
.back { margin-top: 1.25rem; padding-top: 1rem; border-top: 1px solid var(--line); color: var(--soft);
	font-size: .95rem; }
footer { margin-top: 1rem; color: var(--meta); font-size: .75rem; font-weight: 700; letter-spacing: .12em; }
</style>
</head>
<body>
<main>
<div class="badge">%s<span class="mark">%s</span></div>
<h1>%s</h1>
%s
<p class="back">%s</p>
<footer>UITERS SIMULATOR</footer>
</main>
</body>
</html>
""" % ["<meta name=\"referrer\" content=\"origin\">\n" if pending else "", escape(title),
			"#674c3b" if pending else "#527a49" if ok else "#914b4b", BLURPLE, _symbol(""), mark, escape(title), body,
			escape(back)]


## The Discord symbol on its Blurple tile.
static func _symbol(size_class: String) -> String:
	return """<span class="tile%s"><svg viewBox="0 0 126.644 96" aria-hidden="true"><path d="%s"/></svg></span>""" % [
			"" if size_class.is_empty() else " " + size_class, SYMBOL_PATH]


static func escape(text: String) -> String:
	return text.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace("\"", "&quot;") \
			.replace("'", "&#39;")
