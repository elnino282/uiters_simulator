class_name LoginRules
extends RefCounted
## Why the server refused a login (G3) and what the login screen says. Shared by NetServer and the login screen.

enum Refusal { NONE, DEV_LOGIN_OFF, BAD_NAME, BAD_TOKEN, EXPIRED, UNVERIFIED_EMAIL, ALREADY_ONLINE, NO_DATABASE,
		NOT_LOGGED_IN, BAD_MAJOR, BAD_LOOK, BANNED, SESSION_EXPIRED }

const REFUSAL_TEXT := {
	Refusal.DEV_LOGIN_OFF: "Máy chủ không bật đăng nhập thử",
	Refusal.BAD_NAME: "Tên cần 2–16 ký tự: chữ, số, khoảng trắng",
	Refusal.BAD_TOKEN: "Không xác minh được tài khoản Google",
	Refusal.EXPIRED: "Phiên đăng nhập đã hết hạn, thử lại",
	Refusal.UNVERIFIED_EMAIL: "Email Google chưa được xác minh",
	Refusal.ALREADY_ONLINE: "Tài khoản này đang ở trong game",
	Refusal.NO_DATABASE: "Máy chủ chưa sẵn sàng, thử lại sau",
	Refusal.NOT_LOGGED_IN: "Cần đăng nhập trước",
	Refusal.BAD_MAJOR: "Chọn một ngành trong danh sách",
	Refusal.BAD_LOOK: "Ngoại hình không hợp lệ, thử lại",
	Refusal.BANNED: "Tài khoản đang bị tạm khóa",
	Refusal.SESSION_EXPIRED: "Phiên đăng nhập đã hết hạn, đăng nhập lại",
}

## The third and fourth digit of a made-up student number (guest_mssv).
const GUEST_MARK := "99"


static func refusal_text(reason: Refusal) -> String:
	return REFUSAL_TEXT.get(reason, "")


## The login refusal for a token check (GoogleIdToken.Reason).
static func from_token(reason: GoogleIdToken.Reason) -> Refusal:
	match reason:
		GoogleIdToken.Reason.NONE:
			return Refusal.NONE
		GoogleIdToken.Reason.EXPIRED:
			return Refusal.EXPIRED
		GoogleIdToken.Reason.UNVERIFIED_EMAIL:
			return Refusal.UNVERIFIED_EMAIL
	return Refusal.BAD_TOKEN


## A default display name from Google's profile: kept only if it is a valid room name (RoomRules). Google writes
## `name` given name first ("Quỳnh Hồ Ngọc"); with both parts known the name is put the Vietnamese way, family name
## first ("Hồ Ngọc Quỳnh").
static func default_name(google_name: String, family_name: String = "", given_name: String = "") -> String:
	var ordered := google_name
	if not family_name.strip_edges().is_empty() and not given_name.strip_edges().is_empty():
		ordered = family_name + " " + given_name
	var name := RoomRules.clean_name(ordered)
	return name if RoomRules.is_valid_name(name) else ""


## The student number (MSSV) in a UIT email (G12c): the part before "@" when it is exactly 8 digits, else "". Only for an
## account GoogleIdToken.is_uit() accepts: anyone may have 8 digits before the "@" of another mail service.
static func mssv_from_email(email: String) -> String:
	var local := email.get_slice("@", 0).strip_edges()
	if local.length() != 8:
		return ""
	for ch in local:
		if not ch in "0123456789":
			return ""
	return local


## The made-up student number of a player from outside UIT (PD-100): the year of their account, GUEST_MARK and four digits
## picked by `roll`. UIT's own numbers have another pair of digits there, so it is never a real student's.
static func guest_mssv(year: int, roll: int) -> String:
	return "%02d%s%04d" % [posmod(year, 100), GUEST_MARK, posmod(roll, 10000)]


static func is_guest_mssv(mssv: String) -> bool:
	return mssv.length() == 8 and mssv.substr(2, 2) == GUEST_MARK


## The intake year (Khoá) of a student (G12c): 2000 + the first two digits of the MSSV; without an MSSV, the year the
## account was made (`created_at`, "YYYY-MM-DD…"); 0 if neither is known.
static func cohort(mssv: String, created_at: String) -> int:
	if mssv.length() == 8:
		return 2000 + int(mssv.substr(0, 2))
	var year := created_at.substr(0, 4)
	return int(year) if year.is_valid_int() else 0


## The default display name for a verified Google ID token's claims.
static func name_from_claims(claims: Dictionary) -> String:
	return default_name(str(claims.get("name", "")), str(claims.get("family_name", "")), str(claims.get("given_name", "")))
