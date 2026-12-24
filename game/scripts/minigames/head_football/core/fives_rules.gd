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
const ROLES := ["Thủ môn", "Hậu vệ", "Hậu vệ", "Tiền đạo", "Tiền đạo"]


static func team(player: int) -> int:
	return 0 if player < PER_TEAM else 1


static func keeper(player: int) -> bool:
	return player % PER_TEAM == 0


static func role(player: int) -> String:
	return ROLES[player % PER_TEAM]
