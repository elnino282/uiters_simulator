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
