class_name FivesSnapshot
extends RefCounted
## Fixed-width visual state. Player coordinates use quarter pitch pixels.
const HEADER := 13
const LENGTH := HEADER + 2 * 11


static func pack(game: FivesMatch, away: int = 0) -> PackedByteArray:
	var words := PackedInt32Array([game.ticks_left, game.countdown, game.score[0], game.score[1],
			game.owner, game.last_goal, game.last_kicker, game.release_ticks, away])
	words.append_array(PackedInt32Array(game.controlled))
	for point in game.positions:
		words.append(roundi(point.x * 4))
		words.append(roundi(point.y * 4))
	words.append(roundi(game.ball.x * 4))
	words.append(roundi(game.ball.y * 4))
	return words.to_byte_array()


static func unpack(bytes: PackedByteArray, game: FivesMatch) -> int:
	if bytes.size() != LENGTH * 4:
		return -1
	var words := bytes.to_int32_array()
	if words[4] < -1 or words[4] >= 10 or words[5] < -1 or words[5] > 1 or words[6] < -1 or words[6] >= 10 or words[8] < 0:
		return -1
	for seat in FivesRules.SEATS:
		var index := words[9 + seat]
		if index < 0 or index >= 10 or FivesRules.keeper(index) or FivesRules.team(index) != (seat >> 1) or index == words[9 + (seat ^ 1)]:
			return -1
	game.ticks_left = words[0]
	game.countdown = words[1]
	game.score = [words[2], words[3]]
	game.owner = words[4]
	game.last_goal = words[5]
	game.last_kicker = words[6]
	game.release_ticks = words[7]
	for seat in FivesRules.SEATS:
		game.controlled[seat] = words[9 + seat]
	for i in game.positions.size():
		game.positions[i] = Vector2(words[HEADER + i * 2], words[HEADER + i * 2 + 1]) * 0.25
	game.ball = Vector2(words[-2], words[-1]) * 0.25
	return words[8]
