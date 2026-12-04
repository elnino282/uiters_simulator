class_name MeetRules
extends RefCounted
## Meeting invitations (PD-085): where one player may ask a room member to come, how the invitation reads, and what
## two players have in common (the mini card's line that helps start a conversation). Pure data and functions, shared
## by the server (ServerFriends checks the place) and the client (MiniCard's choices, InviteCard's line).

## The inviter's own spot: the invited player is guided to the inviter.
const HERE := "here"
## Place id → [button label, the place in a sentence]. Ids other than HERE are play spots' `subject_id`s
## (LevelFacade.play_spots): the client offers those its level has.
const SPOTS := {
	HERE: ["Chỗ mình", "tới chỗ bạn ấy"],
	"court_basketball_1": ["Bóng rổ", "ra sân bóng rổ"],
	"pitch_football": ["Bóng đá", "ra sân bóng đá"],
	"court_badminton_1": ["Cầu lông", "ra sân cầu lông"],
	"door_toa_a": ["Piano", "chơi piano ở Tòa A"],
	"door_toa_c_classroom": ["Lớp học", "vào lớp học CLC"],
}
const INVITE_FORMAT := "%s rủ bạn %s"
## How long the invitation card waits for an answer, and how long a guided player has to arrive.
const ANSWER_SECONDS := 15.0
const GUIDE_SECONDS := 120.0
## Close enough to the place (pixels) to have arrived.
const ARRIVED_DISTANCE := 28.0
const SAME_MAJOR := "Cùng ngành"
const SAME_COHORT_FORMAT := "Cùng khóa %d"


static func is_spot(spot: String) -> bool:
	return SPOTS.has(spot)


static func label(spot: String) -> String:
	return str(SPOTS[spot][0]) if SPOTS.has(spot) else ""


## "Lan rủ bạn ra sân bóng rổ".
static func invite_text(inviter: String, spot: String) -> String:
	return INVITE_FORMAT % [inviter, str(SPOTS[spot][1])] if SPOTS.has(spot) else ""


## What two players share, for the mini card: the same major, the same cohort.
static func common(my_major: String, their_major: String, my_cohort: int, their_cohort: int) -> PackedStringArray:
	var out := PackedStringArray()
	if not my_major.is_empty() and my_major == their_major:
		out.append(SAME_MAJOR)
	if my_cohort > 0 and my_cohort == their_cohort:
		out.append(SAME_COHORT_FORMAT % my_cohort)
	return out
