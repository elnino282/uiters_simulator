class_name FriendRules
extends RefCounted
## Rules of the friends system (G10, PD-058), shared by the server (which decides and is the only writer) and the
## client (which shows the refusal). At most MAX_FRIENDS friends and MAX_PENDING requests waiting in each direction.
## Static, no state.

## New values go last so the others keep their numbers. TOO_MANY_REPORTS: the reporter has
## ModerationRules.MAX_OPEN_REPORTS reports the owner has not handled yet (OPS-02).
enum Refusal { NONE, NOT_LOGGED_IN, SELF, UNKNOWN_PLAYER, ALREADY_FRIENDS, ALREADY_ASKED, FULL, THEIR_FULL,
		TOO_MANY_PENDING, THEIR_PENDING_FULL, TOO_FAST, DECLINED_RECENTLY, NO_REQUEST, NOT_HERE, BLOCKED, NOT_SAVED,
		TOO_MANY_REPORTS }

const MAX_FRIENDS := 50
const MAX_PENDING := 10
## A player whose request was declined may not ask the same player again for this long (seconds).
const DECLINE_COOLDOWN := 600.0
## A player who took back its request to a player may not ask that player again for this long (seconds), so asking and
## taking back over and over does not keep sending the other notices (SEC-L4). It is refused as TOO_FAST.
const WITHDRAW_COOLDOWN := 120.0
const TEXT := {
	Refusal.NOT_LOGGED_IN: "Chưa đăng nhập",
	Refusal.SELF: "Không thể kết bạn với chính mình",
	Refusal.UNKNOWN_PLAYER: "Không thấy người chơi này trong phòng",
	Refusal.ALREADY_FRIENDS: "Hai bạn đã là bạn bè",
	Refusal.ALREADY_ASKED: "Đã có lời mời giữa hai bạn",
	Refusal.FULL: "Danh sách bạn bè đã đầy (50)",
	Refusal.THEIR_FULL: "Danh sách bạn bè của người kia đã đầy",
	Refusal.TOO_MANY_PENDING: "Bạn đang có 10 lời mời chờ trả lời",
	Refusal.THEIR_PENDING_FULL: "Người kia đang có quá nhiều lời mời",
	Refusal.TOO_FAST: "Gửi chậm lại một chút nhé",
	Refusal.DECLINED_RECENTLY: "Người kia vừa từ chối · thử lại sau",
	Refusal.NO_REQUEST: "Không còn lời mời này",
	Refusal.NOT_HERE: "Bạn ấy không ở cùng phòng với bạn",
	Refusal.BLOCKED: "Không gửi được tới người này",
	Refusal.NOT_SAVED: "Máy chủ bị lỗi, bạn thử lại nhé",
	Refusal.TOO_MANY_REPORTS: "Bạn đang có 10 báo cáo chờ xử lý",
}


static func refusal_text(reason: int) -> String:
	return TEXT.get(reason, "Không thực hiện được")


## Whether `me` may ask `them`: both have room for a friend, neither side has too many requests waiting, and
## there is nothing between the two yet. `relation` is the pair's row status (-1: none, 0: pending, 1: friends).
static func check_request(same_player: bool, relation: int, my_friends: int, their_friends: int, my_pending: int,
		their_pending: int) -> Refusal:
	if same_player:
		return Refusal.SELF
	if relation == AccountStore.FRIEND_ACCEPTED:
		return Refusal.ALREADY_FRIENDS
	if relation == AccountStore.FRIEND_PENDING:
		return Refusal.ALREADY_ASKED
	if my_friends >= MAX_FRIENDS:
		return Refusal.FULL
	if their_friends >= MAX_FRIENDS:
		return Refusal.THEIR_FULL
	if my_pending >= MAX_PENDING:
		return Refusal.TOO_MANY_PENDING
	if their_pending >= MAX_PENDING:
		return Refusal.THEIR_PENDING_FULL
	return Refusal.NONE
