class_name DiscordWiring
extends RefCounted
## Discord on the client (PD-105), split from the shell: Cài đặt › Liên kết asks the server to link, cancel or unlink
## (NetClient), opens the pages in the browser and shows what the server answers (DiscordLinkState). Nothing about the
## link is kept on the device: every login brings the status again. Tham gia and the Bạn bè tab's Mở Discord open the
## community invite (the title screen's Discord button does it there). Thẻ SV shows the link with its Bạn bè thấy
## Bật/Tắt, or Liên kết, which opens Cài đặt › Liên kết (PR 2). Huy hiệu Discord's Bật asks for an authorize URL like
## a link; its Tắt waits for the status (PD-107).

## Seconds a press waits for the server before the row says it got no answer.
const ANSWER_SECONDS := 15.0

var net: NetClient
var page: SettingsPage
var toast: Toast
var link := DiscordLinkState.new()
var wardrobe: WardrobeScreen
## Opens a URL outside the game (a new browser tab on the Web); tests replace it.
var open_url: Callable = func(url: String) -> void: OS.shell_open(url)
## The authorize URL of the link that waits, for Mở lại trang Discord.
var _url: String = ""


func _init(net_client: NetClient, settings_page: SettingsPage, hud_toast: Toast, menu: GameMenu = null,
		wardrobe_screen: WardrobeScreen = null) -> void:
	net = net_client
	page = settings_page
	toast = hud_toast
	wardrobe = wardrobe_screen
	if menu != null:
		var friends := menu.page(GameMenu.Tab.FRIENDS) as FriendsPage
		if friends != null:
			friends.community_requested.connect(open_community)
	if wardrobe != null:
		wardrobe.discord_visibility_pressed.connect(_on_visibility)
		wardrobe.discord_settings_requested.connect(page.show_linked.bind(true))
	net.discord_status.connect(_on_status)
	net.discord_link_url.connect(_on_url)
	net.disconnected.connect(func() -> void:
		_url = ""
		link.set_offline()
		_show())
	page.discord_action_requested.connect(_on_action)
	page.community_requested.connect(open_community)
	_show()


## The community's Discord server, in the browser. It does not link an account.
func open_community() -> void:
	var invite := NetConfig.discord_invite_url()
	if not invite.is_empty():
		open_url.call(invite)


func _on_visibility() -> void:
	var value: Variant = link.press_visibility()
	if value == null:
		return
	if not net.request_discord_visibility(bool(value)):
		link.visibility_timed_out()
		link.set_offline()
	else:
		var tree := Engine.get_main_loop() as SceneTree
		if tree != null:
			tree.create_timer(ANSWER_SECONDS).timeout.connect(func() -> void:
				if link.visibility_timed_out():
					_show())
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
		DiscordLinkState.SEND_ROLES_ON:
			if net.request_discord_roles(true):
				_wait_answer()
			else:
				link.set_offline()
		DiscordLinkState.SEND_ROLES_OFF:
			if net.request_discord_roles(false):
				var tree := Engine.get_main_loop() as SceneTree
				if tree != null:
					tree.create_timer(ANSWER_SECONDS).timeout.connect(func() -> void:
						if link.roles_timed_out():
							_show())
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
	if wardrobe != null:
		wardrobe.show_discord(link.profile_view())
