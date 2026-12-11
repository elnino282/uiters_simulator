class_name DiscordRules
extends RefCounted
## Discord account linking (PD-105): why a link did not happen and what the player reads, in the game and on the
## callback page. Shared by the server (ServerDiscord, HttpCallbackServer) and the Settings page.

enum Refusal { NONE, NOT_LOGGED_IN, DISABLED, RATE_LIMITED, BUSY, STATE_INVALID, CANCELLED, DENIED, ALREADY_LINKED,
		DISCORD_BUSY, DISCORD_UNAVAILABLE, DISCORD_ERROR, BAD_REQUEST }

## What happened, as the status push names it (`event`).
const EVENT_LINKED := "linked"
const EVENT_UNLINKED := "unlinked"
const EVENT_FAILED := "failed"
const EVENT_CANCELLED := "cancelled"
## Discord sent the player back and the server is trading the code.
const EVENT_PROCESSING := "processing"
## The owner changed who sees the link (PR 2): no notice, the row follows `visible`.
const EVENT_VISIBILITY := "visibility"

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
}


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
