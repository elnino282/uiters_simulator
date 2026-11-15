class_name LoginRules
extends RefCounted
## Why the server refused a login (G3) and what the login screen says. Shared by NetServer and the login screen.

enum Refusal { NONE, DEV_LOGIN_OFF, BAD_NAME, BAD_TOKEN, EXPIRED, WRONG_DOMAIN, ALREADY_ONLINE, NO_DATABASE,
		NOT_LOGGED_IN, BAD_MAJOR, BAD_LOOK }

const REFUSAL_TEXT := {
	Refusal.DEV_LOGIN_OFF: "Máy chủ không bật đăng nhập thử",
	Refusal.BAD_NAME: "Tên cần 2–16 ký tự: chữ, số, khoảng trắng",
	Refusal.BAD_TOKEN: "Không xác minh được tài khoản Google",
	Refusal.EXPIRED: "Phiên đăng nhập đã hết hạn, thử lại",
	Refusal.WRONG_DOMAIN: "Chỉ nhận email @gm.uit.edu.vn",
	Refusal.ALREADY_ONLINE: "Tài khoản này đang ở trong game",
	Refusal.NO_DATABASE: "Máy chủ chưa sẵn sàng, thử lại sau",
	Refusal.NOT_LOGGED_IN: "Cần đăng nhập trước",
	Refusal.BAD_MAJOR: "Chọn một ngành trong danh sách",
	Refusal.BAD_LOOK: "Ngoại hình không hợp lệ, thử lại",
}


static func refusal_text(reason: Refusal) -> String:
	return REFUSAL_TEXT.get(reason, "")


## The login refusal for a token check (GoogleIdToken.Reason).
static func from_token(reason: GoogleIdToken.Reason) -> Refusal:
	match reason:
		GoogleIdToken.Reason.NONE:
			return Refusal.NONE
		GoogleIdToken.Reason.EXPIRED:
			return Refusal.EXPIRED
		GoogleIdToken.Reason.WRONG_DOMAIN, GoogleIdToken.Reason.UNVERIFIED_EMAIL:
			return Refusal.WRONG_DOMAIN
	return Refusal.BAD_TOKEN


## A default display name from Google's `name` claim: kept only if it is a valid room name (RoomRules).
static func default_name(google_name: String) -> String:
	var name := RoomRules.clean_name(google_name)
	return name if RoomRules.is_valid_name(name) else ""
