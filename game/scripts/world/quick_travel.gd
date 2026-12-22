class_name QuickTravel
extends RefCounted
## Đi nhanh: the places the map's column moves the player to at once, and the first play offer's choices
## (DialogueChoice.travel_to). Each is a spawn of a level (LevelFacade.spawns), so the move goes through LevelHost.enter
## like a door. Online the server places the first position in a shared level near one of its arrival points
## (SharedLevels.arrivals, NetMovementRules.ARRIVAL_REACH), so every spawn inside a building is also an arrival there, and
## remote players clear their interpolation when a player changes level (RemotePlayer.level_id): nobody slides across the
## map. A jump inside the level the player is in would be cut down to the walking budget by the server (SEC-M2), so online
## it is not offered (can_go), except to a court on the campus (NetMovementRules.CAMPUS_ARRIVALS): the client asks for
## that one (NetLobby.TRAVEL) and the server itself moves the player there (PX-17).
## Online the rows come only once the orientation quest's step with the first play offer (Huy's polo, after the student
## card) is done, or the quest is over (unlocked); offline (Xem thử trường) they are always there. A court on the campus
## opens on the map after the player walked there once (is_known); a game that invites the player (Huy's offer, Chơi
## tiếp) takes them there anyway.

## Target ID → {name: the row's text, level, spawn, court: the MinigameEntry.court_id the first play offer opens there
## ("" for none), place: the location to have been to once before the map offers it ("" for none)}.
const TARGETS := {
	&"pool": {"name": "Bida", "level": &"level_toa_a_f2", "spawn": &"pool", "court": &"loc_pool_toa_a_1", "place": &""},
	&"pingpong": {"name": "Bóng bàn", "level": &"level_toa_a_f2", "spawn": &"pingpong", "court": &"loc_pingpong_toa_a_1", "place": &""},
	&"piano": {"name": "Piano", "level": &"level_toa_a", "spawn": &"piano", "court": &"loc_piano_toa_a", "place": &""},
	&"classroom": {"name": "Lớp học", "level": &"level_toa_c_classroom", "spawn": &"front_door", "court": &"", "place": &""},
	&"shootout": {"name": "Bóng rổ", "level": QuestObjective.CAMPUS, "spawn": &"court_1", "court": &"loc_basketball_court_1", "place": &"loc_basketball_court_1"},
	&"football": {"name": "Bóng đá", "level": QuestObjective.CAMPUS, "spawn": &"football", "court": &"loc_football_pitch", "place": &"loc_football_pitch"},
	&"badminton": {"name": "Cầu lông", "level": QuestObjective.CAMPUS, "spawn": &"badminton", "court": &"loc_badminton_court_1", "place": &"loc_badminton_court_1"},
}
## The quest whose step with a follow-up (the first play offer) unlocks Đi nhanh online.
const UNLOCK_QUEST: StringName = &"quest_orientation_day"
## The order of the map's rows.
const ORDER: Array[StringName] = [&"shootout", &"football", &"badminton", &"pool", &"pingpong", &"piano", &"classroom"]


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


## Whether the player in level `here` can go to `id` now: always offline; online not inside the same building.
static func can_go(id: StringName, here: StringName, online: bool) -> bool:
	return has(id) and not (online and level_of(id) == here and here != QuestObjective.CAMPUS)


## Whether the map offers `id` to a player who has been to `visited`: a court on the campus has to be walked to once.
static func is_known(id: StringName, visited: Array[StringName]) -> bool:
	return TARGETS[id].place == &"" or visited.has(TARGETS[id].place)


## Whether `location_id` is a place whose first visit opens a row of the map (the server keeps it, ServerProgress).
static func opens_with(location_id: StringName) -> bool:
	return location_id != &"" and TARGETS.values().any(func(target: Dictionary) -> bool: return target.place == location_id)


## Whether Đi nhanh is open: always offline; online once `tracker`'s orientation quest is past its step with the first
## play offer (QuestObjective.follow_up, the polo) or completed. A tracker without that quest leaves it open.
static func unlocked(tracker: QuestTracker, online: bool) -> bool:
	if not online or tracker == null:
		return true
	for quest in tracker.quests():
		if quest.quest_id != UNLOCK_QUEST:
			continue
		match tracker.state.status_of(quest.quest_id):
			GameState.QuestStatus.COMPLETED:
				return true
			GameState.QuestStatus.ACTIVE:
				var offer := -1
				for step in quest.objectives.size():
					if quest.objectives[step].follow_up != null:
						offer = step
						break
				return tracker.state.step_of(quest.quest_id) > offer
		return false
	return true
