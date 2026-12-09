class_name MeetRules
extends RefCounted
## Meeting invitations (PD-085, PD-098): where one player may ask a room member to come, how long an invitation lasts,
## the states it goes through and how it reads, and what two players have in common (the mini card's line that helps
## start a conversation). Pure data and functions, shared by the server (ServerMeets) and the client (MeetWiring).

## What happened to an invitation; the server tells both players. WAITING: it was delivered and waits for an answer.
## The rest end it, except ACCEPTED (the invited player is on the way). REPLACED: the inviter asked the same player
## again. STOPPED: the invited player gave up on the way. REFUSED: the server did not take it (with a
## FriendRules.Refusal). GONE: an answer came too late. REVOKED: one of the two blocked the other.
enum State { WAITING, ACCEPTED, DECLINED, EXPIRED, LEFT, REPLACED, STOPPED, ARRIVED, REFUSED, GONE, REVOKED }
## What the invited player answers; STOP and ARRIVED come after YES.
enum Answer { NO, YES, STOP, ARRIVED }

## The inviter's own spot: the invited player is guided to the inviter.
const HERE := "here"
const BASKETBALL := "court_basketball_1"
const PIANO := "door_toa_a"
## Place id → [button label, what and where]. Ids other than HERE are play spots' `subject_id`s
## (LevelFacade.play_spots): the client offers those its level has. Only basketball says two players can play each
## other: the football and badminton matches are against the computer.
const SPOTS := {
	HERE: ["Chỗ mình", ""],
	BASKETBALL: ["Bóng rổ", "Đấu bóng rổ · Sân bóng rổ"],
	"pitch_football": ["Bóng đá", "Gặp ở sân bóng đá"],
	"court_badminton_1": ["Cầu lông", "Gặp ở sân cầu lông"],
	PIANO: ["Piano", "Piano · Sảnh Tòa A"],
	"door_toa_c_classroom": ["Lớp học", "Gặp ở lớp học · Tòa C"],
}
## Place id → the play spot that stands for that place inside its building (the campus door "Piano" leads to the piano
## in the Tòa A lobby). The Tòa C lobby's CLC door has the campus door's own id.
const INSIDE := {
	PIANO: "piano_toa_a",
}
## Place id → the level that is the place: being in that level is being there, and the doors with the place's id (the
## campus door, the lobby's CLC door) are only on the way.
const LEVEL := {
	"door_toa_c_classroom": &"level_toa_c_classroom",
}
const INVITE_FORMAT := "%s rủ bạn\n%s"
const HERE_FORMAT := "Gặp %s"
## The inviter and the level they are in, when it is another one: "Gặp Lan · Tòa C tầng 2".
const PLACE_FORMAT := "%s · %s"
## How long an invitation waits for an answer, and how many may wait for one player.
const WAIT_SECONDS := 120.0
const MAX_WAITING := 5
## How long a guided player has to arrive, and how close (pixels) is there.
const GUIDE_SECONDS := 120.0
const ARRIVED_DISTANCE := 28.0
const SAME_MAJOR := "Cùng ngành"
const SAME_COHORT_FORMAT := "Cùng khóa %d"


static func is_spot(spot: String) -> bool:
	return SPOTS.has(spot)


static func label(spot: String) -> String:
	return str(SPOTS[spot][0]) if SPOTS.has(spot) else ""


## The place id a level's play spot stands for ("" for none): its own, or the one it is inside of.
static func spot_of(subject: String) -> String:
	if SPOTS.has(subject):
		return subject
	return str(INSIDE.find_key(subject)) if INSIDE.find_key(subject) != null else ""


## The level that is the place `spot` (&"" when the place is a spot in a level).
static func level_of(spot: String) -> StringName:
	return LEVEL.get(spot, &"")


## What and where: "Piano · Sảnh Tòa A", "Gặp Lan · Tòa C tầng 2" (`level` when it is not the player's own).
static func place_text(spot: String, inviter: String, level: String = "") -> String:
	if not SPOTS.has(spot):
		return ""
	if spot != HERE:
		return str(SPOTS[spot][1])
	var text := HERE_FORMAT % inviter
	return text if level.is_empty() else PLACE_FORMAT % [text, level]


## Who asks, and on the next line what and where.
static func invite_text(inviter: String, spot: String, level: String = "") -> String:
	return INVITE_FORMAT % [inviter, place_text(spot, inviter, level)] if SPOTS.has(spot) else ""


## What two players share, for the mini card: the same major, the same cohort.
static func common(my_major: String, their_major: String, my_cohort: int, their_cohort: int) -> PackedStringArray:
	var out := PackedStringArray()
	if not my_major.is_empty() and my_major == their_major:
		out.append(SAME_MAJOR)
	if my_cohort > 0 and my_cohort == their_cohort:
		out.append(SAME_COHORT_FORMAT % my_cohort)
	return out
