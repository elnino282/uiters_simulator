class_name QuickTravel
extends RefCounted
## Đi nhanh: the places the map's column moves the player to at once, and the first play offer's choices
## (DialogueChoice.travel_to). Each is a spawn of a level (LevelFacade.spawns), so the move goes through LevelHost.enter
## like a door. Online the server places the first position in a shared level near one of its arrival points
## (SharedLevels.arrivals, NetMovementRules.ARRIVAL_REACH), so every spawn here is also an arrival there, and remote
## players clear their interpolation when a player changes level (RemotePlayer.level_id): nobody slides across the map.
## A jump inside the level the player is in would be cut down to the walking budget by the server (SEC-M2) and seen as a
## slide, so online it is not offered (can_go); offline it just moves the player.

## Target ID → {name: the row's text, level, spawn, court: the MinigameEntry.court_id the first play offer opens there
## ("" for none)}.
const TARGETS := {
	&"pool": {"name": "Bida", "level": &"level_toa_a_f2", "spawn": &"pool", "court": &"loc_pool_toa_a_1"},
	&"pingpong": {"name": "Bóng bàn", "level": &"level_toa_a_f2", "spawn": &"pingpong", "court": &"loc_pingpong_toa_a_1"},
	&"piano": {"name": "Piano", "level": &"level_toa_a", "spawn": &"piano", "court": &"loc_piano_toa_a"},
	&"classroom": {"name": "Lớp học", "level": &"level_toa_c_classroom", "spawn": &"front_door", "court": &""},
}
## The order of the rows.
const ORDER: Array[StringName] = [&"pool", &"pingpong", &"piano", &"classroom"]


static func has(id: StringName) -> bool:
	return TARGETS.has(id)


static func level_of(id: StringName) -> StringName:
	return TARGETS[id].level


static func spawn_of(id: StringName) -> StringName:
	return TARGETS[id].spawn


static func court_of(id: StringName) -> StringName:
	return TARGETS[id].court


static func name_of(id: StringName) -> String:
	return TARGETS[id].name


## Whether the player in level `here` can go to `id` now: always offline; online not inside the same level.
static func can_go(id: StringName, here: StringName, online: bool) -> bool:
	return has(id) and not (online and level_of(id) == here)
