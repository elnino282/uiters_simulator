class_name MatchAdvice
extends RefCounted
## The line under a match's statistics against the computer (PX-03): one thing the player did well, from a number that
## is not zero, and after a match that was not won one thing to try next. Fixed rules over the summary's statistics
## (VersusResult.show_result): the praise is the statistic furthest above what a usual match has, the tip is the first
## rule that holds. Never a reproach. Pure.

const PRAISE_FORMAT := "%s, hay đó!"
## For each game (MatchEntry's settings section): [statistic, how many a usual match has, what to say].
const PRAISES := {
	"basketball": [["steals", 2.0, "Cướp được %d bóng"], ["blocks", 1.0, "Chặn được %d cú"], ["threes", 1.0, "Ném vào %d quả 3 điểm"],
			["dunks", 2.0, "Úp rổ %d lần"], ["supers", 1.0, "Tung %d cú siêu ném"], ["makes", 4.0, "Ném vào %d quả"]],
	"football": [["saves", 2.0, "Cứu thua %d lần"], ["headers", 5.0, "Đánh đầu %d lần"], ["volleys", 1.0, "Vô-lê %d cú"],
			["supers", 1.0, "Tung %d cú siêu sút"], ["traps", 2.0, "Đệm bóng %d lần"], ["on_target", 4.0, "Sút trúng đích %d cú"]],
	"badminton": [["perfects", 4.0, "Đánh %d cú Hoàn hảo"], ["smashes", 4.0, "Đập cầu %d lần"], ["saves", 1.0, "Cứu cầu %d lần"],
			["winners", 3.0, "Ăn điểm trực tiếp %d lần"], ["hits", 25.0, "Trả được %d quả cầu"]],
	"pool": [["best_run", 2.0, "Ăn liền %d bi"], ["potted", 4.0, "Đưa %d bi vào lỗ"], ["shots", 20.0, "Đánh đủ %d cú"]],
	"pingpong": [["winners", 3.0, "Ăn điểm trực tiếp %d lần"], ["best_rally", 6.0, "Có loạt bóng dài %d chạm"],
			["strokes", 25.0, "Đánh trúng %d quả bóng"]],
}


static func line(game: String, summary: Dictionary) -> String:
	var mine: Dictionary = summary.get("stats", {})
	var parts := PackedStringArray()
	var said := praise(game, mine)
	if not said.is_empty():
		parts.append(PRAISE_FORMAT % said)
	if int(summary.get("winner", -1)) != int(summary.get("my_team", 0)):
		parts.append(tip(game, mine, summary.get("opponent_stats", {}), int(summary.get("ending", 0))))
	return " ".join(parts)


## What the player did best ("" when every number is zero).
static func praise(game: String, mine: Dictionary) -> String:
	var best := 0.0
	var said := ""
	for rule: Array in PRAISES.get(game, []):
		var count := int(mine.get(rule[0], 0))
		if count / float(rule[1]) > best:
			best = count / float(rule[1])
			said = str(rule[2]) % count
	return said


## What to try next time, from the player's statistics and the opponent's; `ending` is pool's (PoolRules.Ending).
static func tip(game: String, mine: Dictionary, theirs: Dictionary, ending: int = 0) -> String:
	var me := func(key: String) -> int: return int(mine.get(key, 0))
	var them := func(key: String) -> int: return int(theirs.get(key, 0))
	var rules: Array = []
	match game:
		"basketball":
			rules = [
				[me.call("shots") < 4, "Lần tới có bóng thì thử ném sớm hơn."],
				[me.call("makes") * 3 < me.call("shots"), "Thả nút ném đúng lúc chuông kêu thì bóng dễ vào hơn."],
				[them.call("steals") >= 4, "Đối thủ áp sát thì thử lướt qua rồi mới ném."],
				[them.call("dunks") >= 3, "Thử đứng gần rổ khi đối thủ có bóng để chặn úp rổ."],
				[me.call("blocks") == 0, "Thử nhảy chặn ngay khi đối thủ vừa bật lên."],
				[me.call("steals") == 0, "Thử đứng sát trước mặt đối thủ rồi mới cướp bóng."],
				[me.call("supers") == 0, "Thanh Siêu ném đầy thì thử tung một cú."],
				[true, "Thử ném từ xa hơn: vào là được 3 điểm."],
			]
		"football":
			rules = [
				[me.call("own_goals") > 0, "Thử đứng giữa bóng và khung thành mình rồi mới phá bóng."],
				[me.call("shots") < 5, "Lần tới thử chạy sát bóng và sút nhiều hơn."],
				[me.call("on_target") * 2 < me.call("shots"), "Lùi xa bóng một chút thì cú sút thấp và căng hơn."],
				[me.call("saves") == 0, "Thử nhảy đón bóng sớm khi đối thủ sút."],
				[me.call("headers") == 0, "Bóng bay cao thì thử nhảy lên đánh đầu."],
				[me.call("supers") == 0, "Thanh Siêu sút đầy thì thử tung một cú khi bóng ở trước chân."],
				[true, "Thử lùi về gần khung thành khi đối thủ có bóng."],
			]
		"badminton":
			rules = [
				[me.call("whiffs") * 4 > me.call("hits"), "Thử đợi cầu tới gần vợt rồi mới đánh."],
				[me.call("tired") >= 2, "Gần hết sức thì thử phông cao để có thời gian nghỉ."],
				[me.call("errors") >= 5, "Thử giữ cầu trong sân trước, đập cầu sau."],
				[me.call("smashes") == 0, "Cầu bay cao thì thử nhảy lên đập."],
				[them.call("smashes") >= 6, "Thử bỏ nhỏ sát lưới: đối thủ khó đập cầu hơn."],
				[me.call("saves") == 0, "Cầu thấp và xa thì thử trượt tới cứu."],
				[true, "Thử đánh lúc xa lúc gần để đối thủ phải chạy."],
			]
		"pool":
			rules = [
				[ending == PoolRules.Ending.EIGHT_EARLY, "Lần tới chừa bi 8 tới khi hết bi của nhóm mình."],
				[ending == PoolRules.Ending.EIGHT_FOUL, "Tới cú bi 8 thì thử đánh nhẹ để bi cái không rơi theo."],
				[me.call("fouls") >= 3, "Thử ngắm để bi cái chạm bi nhóm mình trước."],
				[me.call("potted") * 3 < me.call("shots"), "Thử chọn bi nằm gần lỗ trước."],
				[me.call("best_run") < 3, "Trước khi đánh, thử đoán xem bi cái sẽ dừng ở đâu."],
				[true, "Thử kéo chấm đỏ trên bi trắng để xoáy bi cái về chỗ dễ đánh."],
			]
		"pingpong":
			rules = [
				[me.call("strokes") < 10, "Thử để vợt gần chỗ bóng sắp nảy tới."],
				[me.call("best_rally") < 4, "Thử đợi bóng nảy bên mình rồi mới vung vợt."],
				[me.call("errors") >= 6, "Thử vung nhẹ hơn một chút để bóng rơi trong bàn."],
				[them.call("winners") >= 5, "Bóng tới mạnh thì thử giữ yên vợt để chặn."],
				[me.call("winners") < 2, "Bóng nảy cao thì thử vung nhanh hơn để ăn điểm."],
				[true, "Thử vung chéo để bóng đi sang góc trống."],
			]
	for rule: Array in rules:
		if rule[0]:
			return rule[1]
	return ""
