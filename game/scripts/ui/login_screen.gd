class_name LoginScreen
extends Control
## The login screen (G3; owner 2026-11-28): the shared UIT student card (StudentCard, G12c) over the Sân cờ key art,
## the card of the mascot Đậu Đậu until the player signs in. Beside it (PX-07) stand the game's name, one line and three
## framed pictures with a label that say what the game is. On the Web build Google's own sign-in button sits over the
## "Đăng nhập bằng Google" slot (GoogleSignInWeb); on Android the slot itself opens Google's account sheet
## (AndroidSignIn, PD-100). A desktop build cannot show Google's sign-in, so a development server offers a name field. Only a view: it
## emits what the player chose and shows the server's answer. Cài đặt (bottom right) asks for the settings page over this
## screen (MENU-03).

signal dev_login_requested(display_name: String)
signal token_received(token: String)
signal offline_requested
signal back_requested
signal settings_requested

const WAITING := "Đang đăng nhập…"
## The photo of the card before signing in: Đậu Đậu, the UIT panda mascot (owner, 2026-11-28).
const MASCOT := preload("res://assets/ui/login/ui_portrait_dau_dau_v01.png")
const MASCOT_NAME := "Đậu Đậu"
const WEB_ONLY := "Đăng nhập Google chỉ có trên bản Web"
## An Android build without the sign-in plugin (the "Android" debug preset).
const ANDROID_NO_PLUGIN := "Bản Android này chưa có đăng nhập Google"
const NO_ACCOUNT := "Máy chưa có tài khoản Google nào"
const SIGN_IN_AGAIN := "Vừa thêm tài khoản Google? Bấm đăng nhập lần nữa nhé"
const SIGN_IN_FAILED := "Không đăng nhập Google được, bạn thử lại nhé"
const NO_CLIENT_ID := "Máy chủ chưa cấu hình đăng nhập Google"
## Whose looks the two people of the "gặp bạn" picture wear (%An, %Huy).
const AN: NPCDefinition = preload("res://data/npcs/npc_guide_an.tres")
const HUY: NPCDefinition = preload("res://data/npcs/npc_desk_staff.tres")

var _client_id: String = ""
## The nonce the server gave this connection (PD-109): Google writes it into the ID token.
var _nonce: String = ""
var _web: bool = false
var _android_sign_in: AndroidSignIn
var _touch_enabled: bool = false
var _compose_bar: TouchComposeBar
## The settings page is open over this screen: Google's own button (a page element, Web) stays hidden under it.
var _covered_by_settings: bool = false

@onready var _panel: Control = $Panel
@onready var _google: Button = %Google
@onready var _card: StudentCard = %Card
@onready var _dev_row: Control = %DevRow
@onready var _dev_name: LineEdit = %DevName
@onready var _dev_button: Button = %DevLogin
@onready var _status: Label = %Status
@onready var _offline: Button = %Offline
@onready var _sign_in: GoogleSignInWeb = %SignIn
@onready var _settings: Button = $Settings
@onready var _back: Button = $Back


func _ready() -> void:
	hide()
	_card.show_card({"name": MASCOT_NAME})
	_card.show_picture(MASCOT)
	for person: Array in [[%An, AN], [%Huy, HUY]]:
		var doll := person[0] as Paperdoll
		doll.apply(AvatarLook.from_json((person[1] as NPCDefinition).avatar_json, doll.catalog))
	_dev_button.pressed.connect(_submit_dev)
	_dev_name.text_submitted.connect(func(_text: String) -> void: _submit_dev())
	_offline.pressed.connect(offline_requested.emit)
	_back.pressed.connect(back_requested.emit)
	_settings.pressed.connect(_on_settings_pressed)
	(%Privacy as LinkButton).pressed.connect(PrivacyPage.open)
	_sign_in.token_received.connect(_on_token)
	use_android_sign_in(AndroidSignIn.find())
	_google.pressed.connect(_on_google_pressed)
	# Google's button follows the slot: after the panel's first layout, when the centred panel grows or shrinks (the
	# status line moves the slot without changing its rect in the panel), and when the page resizes the canvas.
	_google.item_rect_changed.connect(_place_google_button)
	_panel.item_rect_changed.connect(_place_google_button)
	get_tree().root.size_changed.connect(_place_google_button)
	_compose_bar = TouchUi.ensure_compose_bar(self)
	_compose_bar.bind_field(_dev_name, {"action_text": "Vào", "bar_top": 8.0, "on_submit": func(_t: String) -> void: _submit_dev()})
	_compose_bar.opened.connect(func(_target: LineEdit) -> void: _sign_in.hide_button())
	_compose_bar.closed.connect(func(_target: LineEdit) -> void: _place_google_button.call_deferred())


## Shows the screen for a server that allows `dev_login`, with the OAuth `client_id` and the connection's `nonce`;
## `web` is the Web build.
## On Android without dev login it also offers offline exploration, and says so when the build has no sign-in plugin.
func open(dev_login: bool, client_id: String, nonce: String, saved_name: String = "", web: bool = OS.has_feature("web"),
		android: bool = MobilePlatform.is_android()) -> void:
	_client_id = client_id
	_nonce = nonce
	_web = web
	_covered_by_settings = false
	var native := android and _android_sign_in != null
	_google.visible = web or native
	_dev_row.visible = dev_login
	_dev_name.text = saved_name
	_offline.visible = android and not web and not dev_login
	_set_busy(false)
	if _google.visible:
		_set_status(NO_CLIENT_ID if client_id.is_empty() else "")
	elif not dev_login:
		_set_status(ANDROID_NO_PLUGIN if android else WEB_ONLY)
	else:
		_set_status("")
	show()
	if dev_login and not _touch_enabled:
		_dev_name.grab_focus()
	_place_google_button.call_deferred()


## Adapts the Google sign-in button slot, offline fallback, dev login row, and dev name compose bar for touch screens.
func set_touch_enabled(on: bool) -> void:
	_touch_enabled = on
	if _compose_bar != null:
		_compose_bar.enabled = on
	if _google != null:
		TouchUi.apply_min_height(_google, _touch_enabled)
		_place_google_button.call_deferred()
	if _dev_name != null:
		TouchUi.apply_min_height(_dev_name, _touch_enabled)
	if _dev_button != null:
		TouchUi.apply_min_height(_dev_button, _touch_enabled)
	if _offline != null:
		TouchUi.apply_min_height(_offline, _touch_enabled)
	for button: Button in [_back, _settings]:
		if button != null:
			TouchUi.apply_min_height(button, on)
			button.offset_top = -59.0 if on else -45.0


func close() -> void:
	if _compose_bar != null and _compose_bar.visible:
		_compose_bar.dismiss(false)
	_sign_in.hide_button()
	var focused := get_viewport().gui_get_focus_owner()
	if focused != null and is_ancestor_of(focused):
		focused.release_focus()
	hide()


func show_refusal(reason: LoginRules.Refusal) -> void:
	_set_busy(false)
	_set_status(LoginRules.refusal_text(reason))
	_place_google_button()


## The server did not answer the login in time (UI-02): the buttons come back with `text`.
func show_no_answer(text: String) -> void:
	_set_busy(false)
	_set_status(text)
	_place_google_button()


## The settings page over this screen closed: Google's own button (Web) shows again.
func settings_closed() -> void:
	_covered_by_settings = false
	_place_google_button()


func status_text() -> String:
	return _status.text


## The Android plugin, null when the build has none; tests pass their own.
func use_android_sign_in(sign_in: AndroidSignIn) -> void:
	_android_sign_in = sign_in
	if sign_in != null:
		sign_in.token_received.connect(_on_token)
		sign_in.failed.connect(_on_android_failed)


func _submit_dev() -> void:
	var name := RoomRules.clean_name(_dev_name.text)
	if not RoomRules.is_valid_name(name):
		show_refusal(LoginRules.Refusal.BAD_NAME)
		return
	_set_busy(true)
	dev_login_requested.emit(name)


## Google's own button is a page element over the game (Web): it would cover the settings page.
func _on_settings_pressed() -> void:
	_covered_by_settings = true
	_sign_in.hide_button()
	settings_requested.emit()


## On the Web Google's button covers this one, so a press gets here from the keyboard (WEB-01: Google opens its
## account chooser) or when the page could not draw it.
func _on_google_pressed() -> void:
	if _web or _android_sign_in == null:
		if not _sign_in.is_available():
			_set_status(WEB_ONLY)
		elif not _client_id.is_empty():
			_sign_in.prompt()
		return
	if not _client_id.is_empty():
		_set_busy(true)
		_android_sign_in.sign_in(_client_id, _nonce)


func _on_android_failed(kind: String) -> void:
	_set_busy(false)
	match kind:
		"cancelled":
			_set_status("")
		"cancelled_away":
			_set_status(SIGN_IN_AGAIN)
		"no_account":
			_set_status(NO_ACCOUNT)
		_:
			_set_status(SIGN_IN_FAILED)


func _on_token(token: String) -> void:
	_set_busy(true)
	token_received.emit(token)


## An empty status takes no room in the panel.
func _set_status(text: String) -> void:
	_status.text = text
	_status.visible = not text.is_empty()


func _set_busy(busy: bool) -> void:
	_dev_button.disabled = busy
	_google.disabled = busy
	# Google's own button (Web) has its own frame: without the slot's frame it is not a button inside a button. While the
	# player waits Google's button is away, and the slot is a disabled button of the game.
	_google.flat = _web and not _client_id.is_empty() and not busy
	_offline.disabled = busy
	if busy:
		_set_status(WAITING)
		_sign_in.hide_button()


## Also runs when the page resizes the canvas (a phone's address bar, a rotation, the keyboard): under the settings
## page that must not draw the button again.
func _place_google_button() -> void:
	if _covered_by_settings:
		_sign_in.hide_button()
		return
	if visible and _web and not _client_id.is_empty() and not _google.disabled:
		_sign_in.show_button(_client_id, _nonce, _google)
