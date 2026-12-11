class_name PlaySpots
extends RefCounted
## Where to go after the first quest (audit 2026-11-24; GDD §2 #1 keeps one quest). Once a quest completes in this
## session the player is "touring": guidance points at the nearest play spot of the level (LevelFacade.play_spots: the
## courts, the pitch, the piano, the doors that lead to them) the player has not stood at yet. Session memory only,
## and no game state: a returning player, whose quest is already done, gets the map's markers but no arrow.
## The shootout court comes first (owner review 2026-12-06, item 2): while `court_first` holds and the player has not
## stood at COURT, guidance points there (through the doors that lead to COURT_LEVEL) instead of the nearest spot.

## The basketball shootout court the tour shows first, and the level it is in.
const COURT := &"loc_basketball_court_1"
const COURT_LEVEL := &"level_campus"

## Set when a quest completes while playing.
var touring: bool = false
## Set with `touring`; the free tour ("Tiếp tục khám phá") clears it.
var court_first: bool = false
## Set with `touring` until An's court offer is made; it waits while the player is at the piano (ONB-04).
var offer_waiting: bool = false
var _seen: Dictionary[StringName, bool] = {}


## What names a spot across level loads: a minigame's place, a door's target level.
static func id_of(spot: Interactable) -> StringName:
	if spot is MinigameEntry:
		return (spot as MinigameEntry).court_id
	if spot is LevelExit:
		return (spot as LevelExit).target_level
	return spot.subject_id


func mark_seen(spot: Interactable) -> void:
	_seen[id_of(spot)] = true


func is_seen(spot: Interactable) -> bool:
	return _seen.has(id_of(spot))


## True while the tour still leads to COURT before the nearest spot.
func court_pending() -> bool:
	return touring and court_first and not _seen.has(COURT)


## The spot of `spots` nearest `from` that the player has not stood at; null when not touring or all are seen.
func next(spots: Array[Interactable], from: Vector2) -> Interactable:
	var best: Interactable = null
	if not touring:
		return best
	for spot in spots:
		if is_seen(spot):
			continue
		if best == null or from.distance_squared_to(spot.global_position) < from.distance_squared_to(best.global_position):
			best = spot
	return best
