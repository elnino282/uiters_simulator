class_name FivesRules
extends RefCounted
## Two people per side. Player indices are stable throughout the match.
const MODE := &"friend_2v2"
const PER_TEAM := 5
const SEATS := 4
const NAMES := [
	"Trung Kiên", "Đức Anh", "Thành Chung", "Đình Bắc", "Văn Tùng",
	"Lê Giang Patrik", "Chí Khải", "Văn Hậu", "Thanh Nhàn", "Xuân Son",
]
const SIZE := Vector2(552, 244)
const MID := SIZE * 0.5
const MOUTH := 39.0
const HOMES := [Vector2(15, 122), Vector2(122, 66), Vector2(122, 178), Vector2(226, 83), Vector2(226, 161)]
const ROLES := ["Thủ môn", "Hậu vệ", "Hậu vệ", "Tiền đạo", "Tiền đạo"]


static func team(player: int) -> int:
	return 0 if player < PER_TEAM else 1


static func keeper(player: int) -> bool:
	return player % PER_TEAM == 0


static func role(player: int) -> String:
	return ROLES[player % PER_TEAM]


static func oriented(point: Vector2, side: int) -> Vector2:
	return point if side == 0 else Vector2(SIZE.x - point.x, point.y)


static func home(player: int) -> Vector2:
	return oriented(HOMES[player % PER_TEAM], team(player))


static func in_play(point: Vector2) -> Vector2:
	return point.clamp(Vector2(6, 6), SIZE - Vector2(6, 6))
