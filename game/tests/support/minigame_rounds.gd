extends RefCounted
## The games of ServerScores for the minigame_*_test suites: the rounds a client plays itself and sends (the minigames
## against the computer, Ném bóng, piano), each with a good and a poor summary the game's own rules accept.

const SHOOTOUT: ShootoutParams = preload("res://data/minigames/basketball/shootout.tres")
const PIANO: PianoParams = preload("res://data/minigames/piano/piano.tres")
const SONG := &"song_ode_to_joy_v2"
const KEY := "song_ode_to_joy_v2:easy"
const AT_PIANO := Vector2(664, 512)
## Game → {variant, level, at, place, good, poor}: `good` and `poor` are the scores [the player's, the computer's] of
## the matches; good finishes any daily challenge of its game and wins, poor loses and is no record after it.
const ROUNDS := {
	"basketball_shootout": {"variant": "", "level": &"", "place": &"loc_basketball_court_1", "at": Vector2(478, -1886)},
	"versus_npc": {"variant": "normal", "level": &"", "place": &"loc_basketball_court_1", "at": Vector2(478, -1886), "good": [12, 7], "poor": [3, 8]},
	"football_npc": {"variant": "hard", "level": &"", "place": &"loc_football_pitch", "at": Vector2(118, -2268), "good": [4, 1], "poor": [0, 2]},
	"badminton_npc": {"variant": "easy", "level": &"", "place": &"loc_badminton_court_1", "at": Vector2(-2081, -1992), "good": [11, 4], "poor": [6, 11]},
	"pool_npc": {"variant": "normal", "level": &"level_toa_a_f2", "place": &"loc_pool_toa_a_1", "at": Vector2(272, 604), "good": [8, 3], "poor": [2, 8]},
	"pingpong_npc": {"variant": "easy", "level": &"level_toa_a_f2", "place": &"loc_pingpong_toa_a_1", "at": Vector2(80, 121), "good": [11, 9], "poor": [5, 11]},
	"piano": {"variant": KEY, "level": &"level_toa_a", "place": &"loc_piano_toa_a", "at": AT_PIANO},
}


## The summary of a round of `game` as its screen sends it.
static func summary(game: String, good: bool) -> Dictionary:
	if game == ShootoutRules.GAME_ID:
		var grades: Array = []
		for throw in 20 if good else 10:
			grades.append(ShootoutRules.Grade.PERFECT if good else ShootoutRules.Grade.RIM_IN if throw % 2 == 0 else ShootoutRules.Grade.MISS)
		return ShootoutThrows.summary_of(SHOOTOUT, grades).merged({"mode": "arcade"}, true)
	if game == PianoRules.GAME_ID:
		var total := PianoChart.load_song(SONG).note_count(&"easy")
		var hits := piano_hits(good)
		var score := PianoRules.best_score(total, 0, PIANO) if good else hits * PIANO.perfect_points
		return {"total": total, "perfect": hits, "good": 0, "miss": total - hits, "stray": 0, "max_combo": hits if good else 5,
				"score": score, "accuracy": PianoRules.accuracy(hits, 0, total, 0, PIANO), "song": String(SONG), "difficulty": "easy"}
	var score: Array = ROUNDS[game].good if good else ROUNDS[game].poor
	return {"winner": 0 if good else 1, "my_team": 0, "score": score, "mode": "npc_1v1", "difficulty": ROUNDS[game].variant,
			"seconds": 61, "stats": {"shots": 9}, "opponent_stats": {"shots": 12}, "opponent": "Máy", "rated": false}


static func piano_hits(good: bool) -> int:
	var total := PianoChart.load_song(SONG).note_count(&"easy")
	return total if good else ceili(total * 0.4)


## The score its row has.
static func score_of(game: String, sent: Dictionary) -> int:
	return int(sent.points) if game == ShootoutRules.GAME_ID else int(sent.score) if game == PianoRules.GAME_ID else int(sent.score[0])
