class_name LoginScreen
extends Control
## The login screen (G3, Figma 56:42 "01 · Vào game", half scale): the gate under a sky, the UITERS logo and a wood
## panel. On the Web build Google's own sign-in button sits over the "Đăng nhập Google UIT" slot (GoogleSignInWeb);
## a desktop build cannot show Google's sign-in, so a development server offers a name field instead. Only a view: it
## emits what the player chose and shows the server's answer. The guest button and Cài đặt are hidden for now.

signal dev_login_requested(display_name: String)
signal token_received(token: String)

const WAITING := "Đang đăng nhập…"
const WEB_ONLY := "Đăng nhập Google chỉ có trên bản Web"
const NO_CLIENT_ID := "Máy chủ chưa cấu hình đăng nhập Google"

var _client_id: String = ""
var _web: bool = false
var _touch_enabled: bool = false

@onready var _google: Button = %Google
@onready var _dev_row: Control = %DevRow
@onready var _dev_name: LineEdit = %DevName
@onready var _dev_button: Button = %DevLogin
@onready var _status: Label = %Status
@onready var _sign_in: GoogleSignInWeb = %SignIn


func _ready() -> void:
	hide()
	_dev_button.pressed.connect(_submit_dev)
	_dev_name.text_submitted.connect(func(_text: String) -> void: _submit_dev())
	_sign_in.token_received.connect(_on_token)
	_google.pressed.connect(func() -> void:
		if not _sign_in.is_available():
			_set_status(WEB_ONLY))
	# Google's button follows the slot: after the panel's first layout, and when the page resizes the canvas.
	_google.item_rect_changed.connect(_place_google_button)
	get_tree().root.size_changed.connect(_place_google_button)


## Shows the screen for a server that allows `dev_login`, with the OAuth `client_id`; `web` is the Web build.
func open(dev_login: bool, client_id: String, saved_name: String = "", web: bool = OS.has_feature("web")) -> void:
	_client_id = client_id
	_web = web
	_google.visible = web
	_dev_row.visible = dev_login
	_dev_name.text = saved_name
	_set_busy(false)
	if web and client_id.is_empty():
		_set_status(NO_CLIENT_ID)
	elif not web and not dev_login:
		_set_status(WEB_ONLY)
	else:
		_set_status("")
	show()
	if dev_login:
		_dev_name.grab_focus()
	_place_google_button.call_deferred()


## Adapts the Google sign-in button slot for touch screens (Figma A04: 44 px tall) while keeping desktop 30 px.
func set_touch_enabled(on: bool) -> void:
	_touch_enabled = on
	if _google != null:
		TouchUi.apply_min_height(_google, _touch_enabled)
		_place_google_button.call_deferred()


func close() -> void:
	_sign_in.hide_button()
	var focused := get_viewport().gui_get_focus_owner()
	if focused != null and is_ancestor_of(focused):
		focused.release_focus()
	hide()


func show_refusal(reason: LoginRules.Refusal) -> void:
	_set_busy(false)
	_set_status(LoginRules.refusal_text(reason))
	_place_google_button()


func status_text() -> String:
	return _status.text


func _submit_dev() -> void:
	var name := RoomRules.clean_name(_dev_name.text)
	if not RoomRules.is_valid_name(name):
		show_refusal(LoginRules.Refusal.BAD_NAME)
		return
	_set_busy(true)
	dev_login_requested.emit(name)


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
	if busy:
		_set_status(WAITING)
		_sign_in.hide_button()


func _place_google_button() -> void:
	if visible and _web and not _client_id.is_empty() and not _google.disabled:
		_sign_in.show_button(_client_id, _google)
