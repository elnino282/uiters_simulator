class_name DiscordRules
extends RefCounted
## Discord account linking (PD-105): why a link did not happen and what the player reads, in the game and on the
## callback page. Shared by the server (ServerDiscord, HttpCallbackServer) and the Settings page.

enum Refusal { NONE, NOT_LOGGED_IN, DISABLED, RATE_LIMITED, BUSY, STATE_INVALID, CANCELLED, DENIED, ALREADY_LINKED,
		DISCORD_BUSY, DISCORD_UNAVAILABLE, DISCORD_ERROR, BAD_REQUEST, NOT_LINKED, WRONG_ACCOUNT, GRANT_REVOKED,
		WRONG_BROWSER }

## What happened, as the status push names it (`event`).
const EVENT_LINKED := "linked"
const EVENT_UNLINKED := "unlinked"
const EVENT_FAILED := "failed"
const EVENT_CANCELLED := "cancelled"
## Discord sent the player back and the server is trading the code.
const EVENT_PROCESSING := "processing"
## The owner changed who sees the link (PR 2): no notice, the row follows `visible`.
const EVENT_VISIBILITY := "visibility"
## Huy hiệu Discord (PD-107) was turned on (this op) or off: the row follows `roles`.
const EVENT_ROLES := "roles"

## Seconds a link transaction waits for Discord's callback.
const TRANSACTION_SECONDS := 600

const REFUSAL_TEXT := {
	Refusal.NOT_LOGGED_IN: "Cần đăng nhập trước khi liên kết Discord.",
	Refusal.DISABLED: "Liên kết Discord đang tạm tắt trên máy chủ. Thử lại sau.",
	Refusal.RATE_LIMITED: "Bạn thử quá nhiều lần. Đợi một phút rồi thử lại.",
	Refusal.BUSY: "Máy chủ đang bận. Đợi một chút rồi thử lại.",
	Refusal.STATE_INVALID: "Phiên liên kết đã hết hạn hoặc đã được dùng. Quay lại game và bấm Kết nối lần nữa.",
	Refusal.CANCELLED: "Bạn đã hủy liên kết này trong game. Bấm Kết nối nếu muốn thử lại.",
	Refusal.DENIED: "Bạn chưa đồng ý trên Discord nên chưa liên kết. Bấm Kết nối nếu muốn thử lại.",
	Refusal.ALREADY_LINKED: "Tài khoản Discord này đã liên kết với một tài khoản UITERS khác. Ngắt kết nối ở tài khoản kia trước.",
	Refusal.DISCORD_BUSY: "Discord đang giới hạn yêu cầu. Đợi vài phút rồi thử lại.",
	Refusal.DISCORD_UNAVAILABLE: "Không kết nối được tới Discord. Thử lại sau ít phút.",
	Refusal.DISCORD_ERROR: "Discord trả về dữ liệu không hợp lệ. Thử lại sau.",
	Refusal.BAD_REQUEST: "Đường dẫn liên kết không hợp lệ. Quay lại game và bấm Kết nối lần nữa.",
	Refusal.NOT_LINKED: "Cần liên kết Discord trước khi bật huy hiệu.",
	Refusal.WRONG_ACCOUNT: "Bạn vừa đồng ý bằng một tài khoản Discord khác tài khoản đã liên kết. Đăng nhập đúng tài khoản rồi thử lại.",
	Refusal.GRANT_REVOKED: "Discord đã thu hồi quyền huy hiệu của UITERS nên huy hiệu đã tắt. Ngắt kết nối rồi Kết nối lại nếu muốn nhận lại.",
	Refusal.WRONG_BROWSER: "Trang Discord này không được mở từ game trên trình duyệt này nên chưa liên kết. Quay lại game, bấm Kết nối và làm tiếp trong cùng trình duyệt.",
}

## Huy hiệu Discord (PD-107): the five values a player's Discord roles can require, as registered by
## tools/discord/role_metadata.mjs (keys and types must match it).
const ROLE_YEAR := "year"
const ROLE_GRADUATED := "graduated"
const ROLE_DRL := "drl"
const ROLE_BEST_ELO := "best_elo"
const ROLE_FIRST_PLAYED := "first_played"
const ROLE_PLATFORM := "UITERS SIMULATOR"
## Seconds between two pushes of one player; a change of ĐRL alone waits a day.
const ROLE_PUSH_GAP := 600
const ROLE_DRL_GAP := 86400


static func refusal_text(reason: Refusal) -> String:
	return REFUSAL_TEXT.get(reason, "")


## A Discord user ID (a snowflake): 1 to 20 digits.
static func is_user_id(value: String) -> bool:
	return value.length() >= 1 and value.length() <= 20 and value.is_valid_int() and not value.begins_with("-") \
			and not value.begins_with("+")


## The names Discord sent, trimmed to a sane length: username is 2-32 characters, global_name up to 32.
static func clean_name(value: Variant) -> String:
	if not value is String:
		return ""
	return (value as String).strip_edges().left(32)


## The metadata of a player (Discord takes every value as a string): the school year and graduation follow
## DrlRules, `first_played` is the account's creation as ISO 8601.
static func role_values(drl: int, best_elo: int, created_at: int) -> Dictionary:
	return {ROLE_YEAR: str(DrlRules.year_of(drl)), ROLE_GRADUATED: "1" if DrlRules.graduated(drl) else "0",
			ROLE_DRL: str(maxi(drl, 0)), ROLE_BEST_ELO: str(maxi(best_elo, 0)),
			ROLE_FIRST_PLAYED: Time.get_datetime_string_from_unix_time(maxi(created_at, 0)) + "Z"}


## Whether `values` should go to Discord now: never sent, a change but ĐRL after ROLE_PUSH_GAP, ĐRL alone after
## ROLE_DRL_GAP.
static func role_push_due(last: Dictionary, values: Dictionary, last_push_at: int, now: int) -> bool:
	if last.is_empty():
		return true
	if last == values:
		return false
	var since := now - last_push_at
	for key: String in values:
		if key != ROLE_DRL and str(last.get(key, "")) != str(values[key]):
			return since >= ROLE_PUSH_GAP
	return since >= ROLE_DRL_GAP
