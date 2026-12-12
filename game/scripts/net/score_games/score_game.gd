class_name ScoreGame
extends RefCounted
## One minigame as ServerScores sees it (PD-056): where a round may be played, how long it lasts at least, whether a
## summary fits, and what it is worth. ServerScores keeps one per game ID and does everything else (rounds, saving,
## leaderboards) the same way for all of them. `variant` names what was played inside the game (a piano song and
## difficulty); games without variants only take "".


func game_id() -> String:
	return ""


## Whether `variant` exists in this game.
func has_variant(variant: String) -> bool:
	return variant.is_empty()


## Whether the player `node` stands where rounds at `place` are played.
func is_at(_node: RemotePlayer, _place: String) -> bool:
	return false


## The shortest a round of `variant` can take (seconds).
func min_seconds(_variant: String) -> int:
	return 0


## Whether `summary` (from a client) could come from a real round of `variant`.
func is_possible(_summary: Variant, _variant: String) -> bool:
	return false


## Whether `summary`, which is_possible() took, fits what the server saw of the round (audit 2026-12-11, SEC-02):
## `played` = {seconds: the round's length as the server measured it, notes: PackedInt32Array [t_ms, midi, …] the
## client sent while the round was open (the piano's)}.
func fits_play(_summary: Dictionary, _variant: String, _played: Dictionary) -> bool:
	return true


## The summary the server saves for `summary`, which is_possible() and fits_play() took: the client's own by default. A
## game that can count the round from what the client sent (Ném bóng replays every throw, SEC-H2) returns its own count;
## {} refuses the round as impossible.
func recount(summary: Dictionary, _variant: String, _played: Dictionary) -> Dictionary:
	return summary


func score(_summary: Dictionary) -> int:
	return 0


func accuracy(_summary: Dictionary) -> float:
	return 0.0


## What is kept with the score (detail_json).
func detail(_summary: Dictionary) -> Dictionary:
	return {}


## Whether this week's leaderboard adds up a player's rounds (the classroom) instead of taking the best one.
func week_adds_up() -> bool:
	return false


## More for the board of `variant` as `player_id` sees it, in the week starting at Unix time `week`.
func board_extra(_accounts: AccountStore, _player_id: int, _variant: String, _week: int) -> Dictionary:
	return {}


## Items the round earns.
func rewards(_summary: Dictionary) -> Array[StringName]:
	return []
