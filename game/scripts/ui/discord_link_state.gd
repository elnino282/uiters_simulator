class_name DiscordLinkState
extends RefCounted
## What the Discord row of Cài đặt › Liên kết shows (PD-105), as a small state machine with no nodes, so tests drive it
## directly. The server is the only judge: a press only asks (and disables the button until an answer), and every
## status the server sends settles the state. A link the player did not start in this session (another device, a
## login) never makes a notice; only the end of this session's own operation (`op`) does.
## Huy hiệu Discord (PD-107) has no row: the badges come with a link and end with Ngắt kết nối. Only the link's toast and
## Discord ending them on its own are told.

enum State { OFFLINE, DISABLED, UNLINKED, REQUESTING, WAITING, PROCESSING, LINKED, UNLINKING, FAILED, EXPIRED }

## What a press asks the server for.
const SEND_LINK := "link"
const SEND_CANCEL := "cancel"
const SEND_UNLINK := "unlink"
## The action button's meaning.
const ACTION_CONNECT := "connect"
const ACTION_REOPEN := "reopen"
const ACTION_UNLINK := "unlink"
const ACTION_CANCEL := "cancel"

const TEXT := {
	State.OFFLINE: "Cần vào game trực tuyến để liên kết",
	State.DISABLED: "Tạm tắt trên máy chủ",
	State.UNLINKED: "Chưa kết nối",
	State.REQUESTING: "Đang tạo liên kết…",
	State.WAITING: "Đang chờ bạn đồng ý trên Discord",
	State.PROCESSING: "Đang xác minh với Discord…",
	State.UNLINKING: "Đang ngắt kết nối…",
	State.FAILED: "Chưa liên kết được",
	State.EXPIRED: "Phiên liên kết đã hết hạn",
}
const CONNECT := "Kết nối"
const RETRY := "Thử lại"
const REOPEN := "Mở lại trang Discord"
const UNLINK := "Ngắt kết nối"
const CANCEL := "Hủy"
const WAITING_HINT := "Trang Discord mở ở tab mới. Không thấy? Bấm Mở lại trang Discord: trình duyệt có thể đã chặn cửa sổ bật lên."
const LINKED_HINT := "Tên Discord của bạn đang ẩn với người chơi khác. Bật “Bạn bè thấy” ở Thẻ SV."
const SHOWN_HINT := "Bạn bè thấy tên Discord của bạn trên thẻ khi bấm vào nhân vật."
## Thẻ SV's Discord row (PD-105).
const FRIENDS_SEE := "Bạn bè thấy"
const ON := "Bật"
const OFF := "Tắt"
const NOT_LINKED := "Chưa liên kết"
const LINK := "Liên kết"
const EXPIRED_HINT := "Bấm Thử lại để mở trang Discord lần nữa."
const NO_ANSWER := "Máy chủ chưa trả lời. Kiểm tra kết nối rồi thử lại."
const LINKED_TOAST := "Đã liên kết Discord @%s"
const LINKED_BADGES_TOAST := "Đã liên kết Discord @%s và bật huy hiệu"
const UNLINKED_TOAST := "Đã ngắt kết nối Discord"

var state: State = State.OFFLINE
## The op id of the link this session started (0: none).
var op: int = 0
var username: String = ""
var display_name: String = ""
## Whether friends see the link (the server's discord_visible).
var visible: bool = false
## Hiện/Ẩn was pressed and the server has not answered yet.
var visibility_pending: bool = false
## The line under the row: a refusal's text or what to do next.
var hint: String = ""
## Whether Huy hiệu Discord is on.
var roles: bool = false


func set_offline() -> void:
	state = State.OFFLINE
	op = 0
	hint = ""


## A button was pressed: what to send to the server ("" for nothing). Presses that do not fit the state are ignored,
## so a button pressed twice sends once.
func press(action: String) -> String:
	match action:
		ACTION_CONNECT:
			if state in [State.UNLINKED, State.FAILED, State.EXPIRED]:
				state = State.REQUESTING
				hint = ""
				return SEND_LINK
		ACTION_CANCEL:
			if state in [State.REQUESTING, State.WAITING]:
				state = State.UNLINKED
				op = 0
				hint = ""
				return SEND_CANCEL
		ACTION_UNLINK:
			if state == State.LINKED:
				state = State.UNLINKING
				hint = ""
				return SEND_UNLINK
	return ""


## The server sent the authorize URL of the link this session asked for. False if nothing was waiting for it.
func on_url(url_op: int) -> bool:
	if state != State.REQUESTING:
		return false
	state = State.WAITING
	op = url_op
	hint = WAITING_HINT
	return true


## The link of `url_op` waited its ten minutes on this side (the server forgets it at the same time).
func expire(url_op: int) -> bool:
	if state != State.WAITING or op != url_op:
		return false
	op = 0
	state = State.EXPIRED
	hint = EXPIRED_HINT
	return true


## No answer to a press in time.
func timed_out() -> bool:
	if state not in [State.REQUESTING, State.UNLINKING]:
		return false
	state = State.LINKED if state == State.UNLINKING else State.FAILED
	hint = NO_ANSWER
	return true


## A status from the server (ServerDiscord.status_of). Returns the notice to show ("" for none).
func on_status(status: Dictionary) -> String:
	if not bool(status.get("enabled", false)):
		state = State.DISABLED
		op = 0
		hint = ""
		roles = false
		return ""
	var linked := bool(status.get("linked", false))
	var roles_were := roles
	roles = bool(status.get("roles", false))
	username = str(status.get("username", ""))
	display_name = str(status.get("display_name", ""))
	visible = bool(status.get("visible", false))
	visibility_pending = false
	var event := str(status.get("event", ""))
	var status_op := int(status.get("op", 0))
	var mine := op != 0 and status_op == op
	match event:
		DiscordRules.EVENT_LINKED:
			if linked:
				state = State.LINKED
				hint = _linked_hint()
				op = 0 if mine else op
				return (LINKED_BADGES_TOAST if roles else LINKED_TOAST) % username if mine else ""
		DiscordRules.EVENT_PROCESSING:
			if mine:
				state = State.PROCESSING
				hint = ""
				return ""
		DiscordRules.EVENT_FAILED:
			if mine or (status_op == 0 and state == State.REQUESTING):
				op = 0
				hint = DiscordRules.refusal_text(int(status.get("refusal", 0)) as DiscordRules.Refusal)
				state = State.LINKED if linked else State.FAILED
				return ""
		DiscordRules.EVENT_ROLES:
			if not roles and roles_were:
				_settle(linked, bool(status.get("pending", false)))
				hint = DiscordRules.refusal_text(DiscordRules.Refusal.GRANT_REVOKED)
				return ""
		DiscordRules.EVENT_UNLINKED:
			var was_mine := state == State.UNLINKING
			state = State.UNLINKED
			op = 0
			hint = ""
			return UNLINKED_TOAST if was_mine else ""
		DiscordRules.EVENT_CANCELLED:
			if mine or status_op == 0:
				op = 0
	_settle(linked, bool(status.get("pending", false)))
	return ""


## A status with nothing that ended (a login, a reconnect, someone else's operation): the stored link decides, and a
## link this session waited for that the server no longer has (a restart) reads as expired.
func _settle(linked: bool, pending: bool) -> void:
	if state == State.WAITING and pending:
		return
	if linked:
		state = State.LINKED
		hint = _linked_hint()
	elif state in [State.WAITING, State.PROCESSING]:
		state = State.EXPIRED
		op = 0
		hint = EXPIRED_HINT
	elif state not in [State.REQUESTING, State.FAILED, State.EXPIRED]:
		state = State.UNLINKED
		hint = ""


func _linked_hint() -> String:
	return SHOWN_HINT if visible else LINKED_HINT


## Thẻ SV's Hiện/Ẩn: the value to send (null when the press does not fit: no link, or an answer is awaited).
func press_visibility() -> Variant:
	if state != State.LINKED or visibility_pending:
		return null
	visibility_pending = true
	return not visible


## No answer to Hiện/Ẩn in time: the row shows the last value the server sent.
func visibility_timed_out() -> bool:
	var was := visibility_pending
	visibility_pending = false
	return was


## What Thẻ SV's Discord row shows: {shown, linked, username, visible, enabled}. Hidden offline and when the server has
## linking off; `enabled` is off while a Bật/Tắt waits for the server.
func profile_view() -> Dictionary:
	var linked := state == State.LINKED
	return {"shown": state not in [State.OFFLINE, State.DISABLED], "linked": linked, "username": username if linked else "",
			"visible": linked and visible, "enabled": linked and not visibility_pending}


## What the row shows: {status, action, action_text, action_enabled, cancel_visible, hint}.
func view() -> Dictionary:
	var out := {"status": TEXT.get(state, ""), "action": ACTION_CONNECT, "action_text": CONNECT, "action_enabled": false,
			"cancel_visible": false, "hint": hint}
	match state:
		State.UNLINKED:
			out.action_enabled = true
		State.FAILED, State.EXPIRED:
			out.action_text = RETRY
			out.action_enabled = true
		State.WAITING:
			out.action = ACTION_REOPEN
			out.action_text = REOPEN
			out.action_enabled = true
			out.cancel_visible = true
		State.REQUESTING:
			out.cancel_visible = true
		State.LINKED:
			out.status = "@" + username + ("" if display_name in ["", username] else " (" + display_name + ")")
			out.action = ACTION_UNLINK
			out.action_text = UNLINK
			out.action_enabled = true
		State.UNLINKING:
			out.action = ACTION_UNLINK
			out.action_text = UNLINK
	return out
