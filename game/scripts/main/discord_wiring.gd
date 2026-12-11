class_name DiscordWiring
extends RefCounted
## Discord on the client (PD-104), split from the shell: Cài đặt › Liên kết asks the server to link, cancel or unlink
## (NetClient), opens the pages in the browser and shows what the server answers (DiscordLinkState). Nothing about the
## link is kept on the device: every login brings the status again. Vào server opens the community invite.

## Seconds a press waits for the server before the row says it got no answer.
const ANSWER_SECONDS := 15.0

var net: NetClient
var page: SettingsPage
var toast: Toast
var link := DiscordLinkState.new()
## Opens a URL outside the game (a new browser tab on the Web); tests replace it.
var open_url: Callable = func(url: String) -> void: OS.shell_open(url)
## The authorize URL of the link that waits, for Mở lại trang Discord.
var _url: String = ""


func _init(net_client: NetClient, settings_page: SettingsPage, hud_toast: Toast) -> void:
	net = net_client
	page = settings_page
	toast = hud_toast
	net.discord_status.connect(_on_status)
	net.discord_link_url.connect(_on_url)
	net.disconnected.connect(func() -> void:
		_url = ""
		link.set_offline()
		_show())
	page.discord_action_requested.connect(_on_action)
	page.community_requested.connect(func() -> void:
		var invite := NetConfig.discord_invite_url()
		if not invite.is_empty():
			open_url.call(invite))
	_show()


func _on_action(action: String) -> void:
	if action == DiscordLinkState.ACTION_REOPEN:
		if not _url.is_empty():
			open_url.call(_url)
		return
	var send := link.press(action)
	match send:
		DiscordLinkState.SEND_LINK:
			if net.request_discord_link():
				_wait_answer()
			else:
				link.set_offline()
		DiscordLinkState.SEND_CANCEL:
			_url = ""
			net.request_discord_cancel()
		DiscordLinkState.SEND_UNLINK:
			if net.request_discord_unlink():
				_wait_answer()
			else:
				link.set_offline()
	_show()


func _on_url(url: String, op: int) -> void:
	if not link.on_url(op):
		return
	_url = url
	open_url.call(url)
	_show()
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		tree.create_timer(DiscordRules.TRANSACTION_SECONDS).timeout.connect(func() -> void:
			if link.expire(op):
				_url = ""
				_show())


func _on_status(status: Dictionary) -> void:
	var notice := link.on_status(status)
	if link.state != DiscordLinkState.State.WAITING:
		_url = ""
	if not notice.is_empty() and toast != null:
		toast.show_message(notice)
	_show()


func _wait_answer() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		tree.create_timer(ANSWER_SECONDS).timeout.connect(func() -> void:
			if link.timed_out():
				_show())


func _show() -> void:
	page.show_discord(link.view())
