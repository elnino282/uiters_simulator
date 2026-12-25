class_name FivesRules
extends RefCounted
## Two active outfield slots per side. Player indices are stable throughout the match.
enum Key { LEFT = 1, RIGHT = 2, UP = 4, DOWN = 8, PASS = 16, SHOOT = 32, SWITCH = 64, SPRINT = 128 }
const PRESSES := Key.PASS | Key.SHOOT | Key.SWITCH
const MASK := 255
const MODE := &"friend_2v2"
const SOLO := &"solo_fives"
const COOP := {&"coop_easy": &"easy", &"coop_normal": &"normal", &"coop_hard": &"hard"}
const PER_TEAM := 5
const SEATS := 4
const NAMES := [
	"Trung Kiên", "Đức Anh", "Thành Chung", "Đình Bắc", "Văn Tùng",
	"Lê Giang Patrik", "Chí Khải", "Văn Hậu", "Thanh Nhàn", "Xuân Son",
]
const SIZE := Vector2(552, 244)
const MID := SIZE * 0.5
const MOUTH := 39.0
const KEEPER_SPACE := 22.0
const THROW_START := 10.0
const THROW_LANDING := 42.0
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


## Keep predicted and authoritative runners outside the keeper's stance.
static func avoid_keeper(point: Vector2, points: Array[Vector2]) -> Vector2:
	var side := 0 if point.x < MID.x else 1
	var keeper_at := points[side * PER_TEAM]
	var offset := point - keeper_at
	if absf(offset.x) >= KEEPER_SPACE:
		return point
	var distance := Vector2(offset.x, offset.y * 0.75).length()
	if distance >= KEEPER_SPACE:
		return point
	if distance < 0.001:
		return keeper_at + Vector2(KEEPER_SPACE * (1 - 2 * side), 0)
	var result := keeper_at + offset * (KEEPER_SPACE / distance)
	# If pinned between the keeper and the goal line, slide around the post.
	if result.x < 6.0 or result.x > SIZE.x - 6.0:
		result = in_play(result)
		var x := result.x - keeper_at.x
		var y := sqrt(maxf(0.0, KEEPER_SPACE * KEEPER_SPACE - x * x)) / 0.75
		result.y = keeper_at.y + (y if offset.y >= 0 else -y)
	return result


static func direction(mask: int) -> Vector2:
	var x := int(bool(mask & Key.RIGHT)) - int(bool(mask & Key.LEFT))
	var y := int(bool(mask & Key.DOWN)) - int(bool(mask & Key.UP))
	return Vector2(x, y).normalized()


## With no aim, pass to the partner. Aim to pick a better lane.
static func receiver(points: Array[Vector2], player: int, partner: int, aim: Vector2) -> int:
	if aim.is_zero_approx():
		return partner
	var target := partner
	var best := -INF
	for i in points.size():
		if i == player or team(i) != team(player) or keeper(i):
			continue
		var offset := points[i] - points[player]
		var value := aim.dot(offset.normalized()) - offset.length() / 1400.0
		if i == partner:
			value += 0.12
		if value > best:
			best = value
			target = i
	return target


static func motion(mask: int, carrier: bool) -> Vector2:
	var speed := 148.0 if mask & Key.SPRINT else 114.0
	return direction(mask) * (speed * 0.83 if carrier else speed)
