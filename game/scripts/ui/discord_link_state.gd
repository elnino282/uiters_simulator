class_name DiscordLinkState
extends RefCounted
## What the Discord row of Cài đặt › Liên kết shows (PD-105), as a small state machine with no nodes, so tests drive it
## directly. The server is the only judge: a press only asks (and disables the button until an answer), and every
## status the server sends settles the state. A link the player did not start in this session (another device, a
## login) never makes a notice; only the end of this session's own operation (`op`) does.
## Huy hiệu Discord (PD-107) is a second row of the card, shown while linked when the server offers it: Bật runs the
## same request, wait and process states as a link (then back to LINKED, Hủy included); Tắt only waits for the status.

enum State { OFFLINE, DISABLED, UNLINKED, REQUESTING, WAITING, PROCESSING, LINKED, UNLINKING, FAILED, EXPIRED }

## What a press asks the server for.
const SEND_LINK := "link"
const SEND_CANCEL := "cancel"
const SEND_UNLINK := "unlink"
const SEND_ROLES_ON := "roles_on"
const SEND_ROLES_OFF := "roles_off"
## The action button's meaning.
const ACTION_CONNECT := "connect"
const ACTION_REOPEN := "reopen"
const ACTION_UNLINK := "unlink"
const ACTION_CANCEL := "cancel"
const ACTION_ROLES_ON := "roles_on"
const ACTION_ROLES_OFF := "roles_off"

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
const UNLINKED_TOAST := "Đã ngắt kết nối Discord"
## The Huy hiệu Discord row.
const ROLES_NAME := "Huy hiệu Discord"
const ROLES_ON_TEXT := "Đang bật: Discord nhận năm học, ĐRL và Elo của bạn"
const ROLES_OFF_TEXT := "Tắt: bật để nhận vai trò theo tiến độ trong game"
const ROLES_ON_TOAST := "Đã bật huy hiệu Discord"
const ROLES_OFF_TOAST := "Đã tắt huy hiệu Discord"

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
## Huy hiệu Discord: whether the server offers it, whether it is on, and a Tắt waiting for its answer.
var roles_available: bool = false
var roles: bool = false
var roles_pending: bool = false
## The request, wait and process states belong to turning the badges on, not to a link.
var roles_flow: bool = false


func set_offline() -> void:
	state = State.OFFLINE
	op = 0
	hint = ""
	roles_flow = false
	roles_pending = false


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
				state = State.LINKED if roles_flow else State.UNLINKED
				roles_flow = false
				op = 0
				hint = _linked_hint() if state == State.LINKED else ""
				return SEND_CANCEL
		ACTION_ROLES_ON:
			if state == State.LINKED and roles_available and not roles and not roles_pending:
				state = State.REQUESTING
				roles_flow = true
				hint = ""
				return SEND_ROLES_ON
		ACTION_ROLES_OFF:
			if state == State.LINKED and roles and not roles_pending:
				roles_pending = true
				return SEND_ROLES_OFF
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
	if roles_flow:
		roles_flow = false
		state = State.LINKED
		hint = DiscordRules.refusal_text(DiscordRules.Refusal.STATE_INVALID)
		return true
	state = State.EXPIRED
	hint = EXPIRED_HINT
	return true


## No answer to a press in time.
func timed_out() -> bool:
	if state not in [State.REQUESTING, State.UNLINKING]:
		return false
	state = State.LINKED if state == State.UNLINKING or roles_flow else State.FAILED
	roles_flow = false
	hint = NO_ANSWER
	return true


## No answer to Tắt in time: the row shows the last value the server sent.
func roles_timed_out() -> bool:
	var was := roles_pending
	roles_pending = false
	if was:
		hint = NO_ANSWER
	return was


## A status from the server (ServerDiscord.status_of). Returns the notice to show ("" for none).
func on_status(status: Dictionary) -> String:
	if not bool(status.get("enabled", false)):
		state = State.DISABLED
		op = 0
		hint = ""
		roles_flow = false
		roles_pending = false
		roles_available = false
		roles = false
		return ""
	var linked := bool(status.get("linked", false))
	roles_available = bool(status.get("roles_available", false))
	var roles_were := roles
	roles = bool(status.get("roles", false))
	var off_was_mine := roles_pending
	username = str(status.get("username", ""))
	display_name = str(status.get("display_name", ""))
	visible = bool(status.get("visible", false))
	visibility_pending = false
	roles_pending = false
	var event := str(status.get("event", ""))
	var status_op := int(status.get("op", 0))
	var mine := op != 0 and status_op == op
	match event:
		DiscordRules.EVENT_LINKED:
			if linked:
				state = State.LINKED
				hint = _linked_hint()
				op = 0 if mine else op
				return LINKED_TOAST % username if mine else ""
		DiscordRules.EVENT_PROCESSING:
			if mine:
				state = State.PROCESSING
				hint = ""
				return ""
		DiscordRules.EVENT_FAILED:
			if mine or (status_op == 0 and state == State.REQUESTING):
				op = 0
				roles_flow = false
				state = State.LINKED if linked else State.FAILED
				hint = DiscordRules.refusal_text(int(status.get("refusal", 0)) as DiscordRules.Refusal)
				return ""
		DiscordRules.EVENT_ROLES:
			if mine and roles:
				op = 0
				roles_flow = false
				state = State.LINKED
				hint = _linked_hint()
				return ROLES_ON_TOAST
			if not roles and roles_were:
				if state == State.LINKED or not linked:
					_settle(linked, bool(status.get("pending", false)))
				if off_was_mine:
					return ROLES_OFF_TOAST
				hint = DiscordRules.refusal_text(DiscordRules.Refusal.GRANT_REVOKED)
				return ""
		DiscordRules.EVENT_UNLINKED:
			var was_mine := state == State.UNLINKING
			state = State.UNLINKED
			op = 0
			roles_flow = false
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
	if state == State.PROCESSING and linked and roles_flow:
		return
	if linked:
		state = State.LINKED
		roles_flow = false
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


## What the row shows: {status, action, action_text, action_enabled, cancel_visible, hint, roles_shown, roles_status,
## roles_action, roles_text, roles_enabled}.
func view() -> Dictionary:
	var out := {"status": TEXT.get(state, ""), "action": ACTION_CONNECT, "action_text": CONNECT, "action_enabled": false,
			"cancel_visible": false, "hint": hint}
	var in_flow := roles_flow and state in [State.REQUESTING, State.WAITING, State.PROCESSING]
	out["roles_shown"] = roles_available and (state == State.LINKED or in_flow)
	out["roles_status"] = TEXT.get(state, "") if in_flow else (ROLES_ON_TEXT if roles else ROLES_OFF_TEXT)
	out["roles_action"] = ACTION_ROLES_OFF if roles else ACTION_ROLES_ON
	out["roles_text"] = OFF if roles else ON
	out["roles_enabled"] = state == State.LINKED and not roles_pending
	if in_flow:
		# The link row stays as it is; the wait belongs to the badges row.
		out.status = "@" + username
		out.action = ACTION_REOPEN if state == State.WAITING else ACTION_UNLINK
		out.action_text = REOPEN if state == State.WAITING else UNLINK
		out.action_enabled = state == State.WAITING
		out.cancel_visible = state in [State.REQUESTING, State.WAITING]
		return out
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
