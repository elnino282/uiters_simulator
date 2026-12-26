class_name ServerProgress
extends RefCounted
## The server's copy of each logged-in player's progress (G5, PD-048: only the server writes). For every peer it keeps
## a GameState with its own InventorySystem and QuestTracker, built from the same quest and item data as the client.
## A client reports each quest event that moved a quest on in its own tracker; the server replays it here, and only
## when the server's copy moves on too does it save the progress. Only the student card adds the lanyard to the
## saved look (AvatarLook.receive_item). Either way the peer gets the server's progress
## back, so a client that went wrong is put right. A talk, a visit or a photo counts only where it happens (SEC-M4): the
## peer's node in its room must be in the target's level and close to it (SPOTS), as the gate check-in is.

## The look of `peer_id` changed (its room shows the new look to the others).
signal look_changed(peer_id: int, avatar_json: String)
## The saved progress of `peer_id` moved on (a quest step, a first visit): ServerDrl awards what it now holds (G12a).
signal progress_changed(peer_id: int)
## `peer_id` just finished `quest_id` (never for progress that was loaded).
signal quest_finished(peer_id: int, quest_id: StringName)

## The quest every new account starts with.
const FIRST_QUEST: StringName = &"quest_orientation_day"
const EVENT_KINDS: Array[StringName] = [QuestTracker.TALKED_TO, QuestTracker.VISITED, QuestTracker.PHOTOGRAPHED,
		QuestTracker.EQUIPPED]
## Where the targets of the talks and visits that count stand: ID -> [level ID (&"" the campus), position in that
## level's coordinates, as the server keeps net_position]. Every quest's giver and target, every place of the
## exploration list (G10) and every court Đi nhanh opens after a first visit (PX-17), read off the level scenes: the NPC, the gate's GateCheckpoint (whose subject is the guard),
## the LocationTrigger or the court's MinigameEntry. progress_test keeps them equal to the scenes.
const SPOTS := {
	&"npc_gate_guard": [&"", Vector2(-4, 6)],
	&"npc_dau_dau": [&"", Vector2(-92, -58)],
	&"npc_guide_an": [&"level_toa_a", Vector2(524, 534)],
	&"npc_desk_staff": [&"level_toa_a", Vector2(548, 534)],
	&"loc_toa_a_piano": [&"level_toa_a", Vector2(664, 516)],
	&"loc_toa_a_lobby": [&"level_toa_a", Vector2(800, 616)],
	&"loc_gate_a_arrival": [&"", Vector2(-4, -70)],
	&"loc_toa_b_door": [&"", Vector2(-853, -1435)],
	&"loc_toa_c_door": [&"", Vector2(-207, -1890)],
	&"loc_toa_d_door": [&"", Vector2(164, -2460)],
	&"loc_toa_e_door": [&"", Vector2(-75, -1182)],
	&"loc_nha_an_door": [&"", Vector2(-1119, -2193)],
	&"loc_cafe_voi": [&"", Vector2(-492, -2278)],
	&"loc_basketball_court_1": [&"", Vector2(478, -1886)],
	&"loc_nha_xe": [&"", Vector2(-2064, -20)],
	&"loc_football_pitch": [&"", Vector2(30, -2175)],
	&"loc_badminton_court_1": [&"", Vector2(-2006, -1920)],
}
## How close to a spot a talk or a visit counts: a trigger's radius (at most 40 px) and the few steps the server's
## position can be behind the player's (NetMovementRules), with room to spare.
const REACH := 128.0
## A photo is taken from farther: within a landmark's photo_radius (at most 112 px) of a subject drawn off its anchor.
const PHOTO_REACH := 256.0

var lobby: NetLobby
var accounts: AccountStore
var login: ServerLogin
var quests: Array[QuestDefinition] = []
var items: Array[ItemDefinition] = []
var catalog: AvatarCatalog = preload("res://data/avatar/avatar_catalog.tres")
## The places a first visit is saved for (G10).
var places: ExplorationPlaces = preload("res://data/exploration/places.tres")
## The room code of a peer ("" outside a room), for its node there (NetServer.room_of). Unset, no talk, visit or photo
## that SPOTS places counts.
var room_of: Callable
## peer → [GameState, InventorySystem, QuestTracker].
var _players: Dictionary[int, Array] = {}


func _init(progress_lobby: NetLobby, store: AccountStore, server_login: ServerLogin, quest_list: Array[QuestDefinition],
		item_list: Array[ItemDefinition]) -> void:
	lobby = progress_lobby
	accounts = store
	login = server_login
	quests = quest_list
	items = item_list


## Loads (or starts) the progress of a peer that just logged in and sends it.
func load_player(peer_id: int) -> void:
	var state := GameState.new()
	var inventory := InventorySystem.new(state, items)
	var tracker := QuestTracker.new(state, quests, inventory)
	_players[peer_id] = [state, inventory, tracker]
	tracker.quest_completed.connect(_on_quest_completed.bind(peer_id))
	var stored := str(accounts.player(login.account_of(peer_id)).get("progress_json", ""))
	if not state.apply_progress_json(stored):
		tracker.start_auto_quests()
		_save(peer_id)
	_send(peer_id)


func _on_quest_completed(quest: QuestDefinition, peer_id: int) -> void:
	quest_finished.emit(peer_id, quest.quest_id)


func state_of(peer_id: int) -> GameState:
	return _players[peer_id][0] if _players.has(peer_id) else null


## The avatar options the peer's items unlock (the UIT polo, the freshman cap), for the strict look check.
func owned_options(peer_id: int) -> Array[StringName]:
	var owned: Array[StringName] = []
	var state := state_of(peer_id)
	if state != null:
		for definition in items:
			if state.items.has(definition.item_id) and not definition.avatar_option.is_empty():
				owned.append(definition.avatar_option)
			if state.items.has(definition.item_id) and not definition.title_text.is_empty():
				owned.append(definition.item_id)  # a title item (G12b): the wardrobe's title choice
	return owned


## The title items the peer holds, item ID → title text, in the order of `order` (the ĐRL road, G12b).
func owned_titles(peer_id: int, order: Array[StringName]) -> Dictionary:
	var out := {}
	var state := state_of(peer_id)
	if state == null:
		return out
	for item_id in order:
		for definition in items:
			if definition.item_id == item_id and not definition.title_text.is_empty() and state.items.has(item_id):
				out[item_id] = definition.title_text
	return out


func has_card(peer_id: int) -> bool:
	var state := state_of(peer_id)
	return state != null and state.has_student_card


## Whether Đi nhanh is open to the peer.
func may_travel(peer_id: int) -> bool:
	return _players.has(peer_id) and QuickTravel.unlocked(_players[peer_id][2], true)


## Replays a reported quest event on the server's copy; answers with the server's progress. An event reported away from
## where it happens (is_there) is only answered, and so is one about an ID no quest, place or Đi nhanh knows: it moves
## nothing, and GameState.record would keep every made-up ID.
func report(peer_id: int, kind: String, id: String) -> void:
	if not _players.has(peer_id) or not EVENT_KINDS.has(StringName(kind)):
		return
	var target := StringName(id)
	var known := SPOTS.has(target) or places.has(target) or _is_quest_target(target) or QuickTravel.opens_with(target)
	if not known or not is_there(peer_id, StringName(kind), target):
		_send(peer_id)
		return
	if not _record(peer_id, StringName(kind), target):
		_send(peer_id)


## The peer played a game to its end and the server saved it: a quest step that accepts any game is done (PX-09).
## Clients cannot report this one (EVENT_KINDS).
func played(peer_id: int) -> void:
	if _players.has(peer_id):
		_record(peer_id, QuestTracker.PLAYED, &"")


## Records an event on the server's copy; when it moved something on, saves it, sends the progress and says so.
func _record(peer_id: int, kind: StringName, id: StringName) -> bool:
	var inventory: InventorySystem = _players[peer_id][1]
	var given: Array[StringName] = []
	var on_added := func(item_id: StringName) -> void: given.append(item_id)
	inventory.item_added.connect(on_added)
	var changed := (_players[peer_id][2] as QuestTracker).record_event(kind, id)
	# A first visit to a place of the exploration list counts (G10), whether a quest wanted it or not; one to a court
	# opens its Đi nhanh (PX-17).
	if kind == QuestTracker.VISITED and (places.has(id) or QuickTravel.opens_with(id)):
		changed = (_players[peer_id][0] as GameState).mark_visited(id) or changed
	inventory.item_added.disconnect(on_added)
	if changed:
		_save(peer_id)
		_wear(peer_id, given)
		_send(peer_id)
		progress_changed.emit(peer_id)
	return changed


## Whether the peer can have had event `kind` `id` where its node stands (SEC-M4). A talk, visit or photo of a target in
## SPOTS needs the node in the target's level and within REACH of it (PHOTO_REACH for a photo). A target the server
## cannot place counts only when it would move nothing that is kept: not a place of the exploration list, a quest's giver
## or target, nor a photo. Equipping is about the inventory and is always there.
func is_there(peer_id: int, kind: StringName, id: StringName) -> bool:
	if kind == QuestTracker.EQUIPPED:
		return true
	if not SPOTS.has(id):
		return kind != QuestTracker.PHOTOGRAPHED and not places.has(id) and not _is_quest_target(id)
	var node := _node_of(peer_id)
	var spot: Array = SPOTS[id]
	var reach := PHOTO_REACH if kind == QuestTracker.PHOTOGRAPHED else REACH
	return node != null and node.level_id == spot[0] and node.net_position.distance_to(spot[1]) <= reach


func _node_of(peer_id: int) -> RemotePlayer:
	var code: String = room_of.call(peer_id) if room_of.is_valid() else ""
	var room: NetRoom = lobby.room(code) if not code.is_empty() else null
	return room.player_node(peer_id) if room != null else null


func _is_quest_target(id: StringName) -> bool:
	for quest in quests:
		if quest.giver_id == id:
			return true
		for objective in quest.objectives:
			if objective.targets().has(id):
				return true
	return false


## Gives `item_id` to the peer outside the quests (the headband for 20 makes, G6b): saves and sends the progress.
## False if the peer is unknown or has it already. Accessories are only unlocked, never put on. With `notify` false the
## progress is saved but not sent (several items at once: the caller sends once with send_progress).
func grant(peer_id: int, item_id: StringName, notify: bool = true) -> bool:
	if not _players.has(peer_id) or not (_players[peer_id][1] as InventorySystem).give(item_id):
		return false
	_save(peer_id)
	if notify:
		_send(peer_id)
	return true


func send_progress(peer_id: int) -> void:
	if _players.has(peer_id):
		_send(peer_id)


func forget(peer_id: int) -> void:
	_players.erase(peer_id)


## Items received change a look that exists already (a player who has not made a character yet gets the lanyard
## when the character is saved: ServerLogin.save_profile).
func _wear(peer_id: int, given: Array[StringName]) -> void:
	var stored := login.avatar_of(peer_id)
	if given.is_empty() or stored.is_empty():
		return
	var look := AvatarLook.from_json(stored, catalog)
	var changed := false
	for item_id in given:
		changed = look.receive_item(item_id) or changed
	if changed:
		accounts.set_avatar(login.account_of(peer_id), look.to_json())
		look_changed.emit(peer_id, look.to_json())


func _save(peer_id: int) -> void:
	accounts.set_progress(login.account_of(peer_id), (_players[peer_id][0] as GameState).to_progress_json())


func _send(peer_id: int) -> void:
	lobby.send_progress(peer_id, (_players[peer_id][0] as GameState).to_progress_json(), login.avatar_of(peer_id))
