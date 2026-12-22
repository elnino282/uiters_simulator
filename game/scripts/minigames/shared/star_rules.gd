class_name StarRules
extends RefCounted
## The three stars of each level against the computer (PX-36): the win, a win that also shows a skill, and a win with one
## fine play. They are kept one by one as bits, so a star once won stays and the three can come from different matches.
## Nothing is stored for them: the server reads them from the rounds it saved (ServerDaily), this device from its own
## matches (MatchEntry). Pure.

const WIN := 1
const SKILL := 2
const PLAY := 4
const ALL := 7
const COUNT_FORMAT := "%d/3 sao"
const MISSING_FORMAT := "%s · còn thiếu: %s"
const FULL := "Đủ 3 sao ở mức này!"

## For each game (MatchEntry's settings section): its ID in the saved rounds, its name, and what each star asks.
const GAMES := {
	"basketball": {"round": "versus_npc", "name": "Bóng rổ", "asks": ["thắng", "ném vào từ 50%", "một cú chặn"]},
	"football": {"round": "football_npc", "name": "Bóng đá", "asks": ["thắng", "hơn 2 bàn", "một cú vô-lê"]},
	"badminton": {"round": "badminton_npc", "name": "Cầu lông", "asks": ["thắng", "hơn 3 điểm", "3 cú đập Hoàn hảo"]},
	"pool": {"round": "pool_npc", "name": "Bida", "asks": ["thắng", "không phạm lỗi", "ăn liền 3 bi"]},
	"pingpong": {"round": "pingpong_npc", "name": "Bóng bàn", "asks": ["thắng", "hơn 4 điểm", "một loạt 6 chạm"]},
}


## The section of the saved rounds' game ID, "" for a game without stars.
static func section_of(round_game: String) -> String:
	for section: String in GAMES:
		if GAMES[section].round == round_game:
			return section
	return ""


## The stars of one match, as bits: `summary` as the match screens report it (VersusResult.show_result).
static func marks(section: String, summary: Dictionary) -> int:
	var me := int(summary.get("my_team", 0))
	if not GAMES.has(section) or me < 0 or int(summary.get("winner", -1)) != me:
		return 0
	var score: Array = summary.get("score", [0, 0])
	return of_win(section, int(score[me]) - int(score[1 - me]), summary.get("stats", {}))


## The stars of a match won by `lead` points, goals or balls with these statistics.
static func of_win(section: String, lead: int, stats: Dictionary) -> int:
	var count := func(key: String) -> int: return int(stats.get(key, 0))
	var skill := false
	var play := false
	match section:
		"basketball":
			skill = count.call("shots") > 0 and count.call("makes") * 2 >= count.call("shots")
			play = count.call("blocks") >= 1
		"football":
			skill = lead >= 2
			play = count.call("volleys") >= 1
		"badminton":
			skill = lead >= 3
			play = count.call("perfect_smashes") >= 3
		"pool":
			skill = count.call("fouls") == 0
			play = count.call("best_run") >= 3
		"pingpong":
			skill = lead >= 4
			play = count.call("best_rally") >= 6
	return WIN | (SKILL if skill else 0) | (PLAY if play else 0)


## How many stars `bits` holds.
static func count(bits: int) -> int:
	return (bits & 1) + (bits >> 1 & 1) + (bits >> 2 & 1)


## "2/3 sao · còn thiếu: một cú chặn", the first star still open; FULL with all three.
static func progress(section: String, bits: int) -> String:
	if bits & ALL == ALL:
		return FULL
	for i in 3:
		if not bits & (1 << i):
			return MISSING_FORMAT % [COUNT_FORMAT % count(bits), GAMES[section].asks[i]]
	return ""
