class_name ServerProgress
extends RefCounted
## The server's copy of each logged-in player's progress (G5, PD-048: only the server writes). For every peer it keeps
## a GameState with its own InventorySystem and QuestTracker, built from the same quest and item data as the client.
## A client reports each quest event that moved a quest on in its own tracker; the server replays it here, and only
## when the server's copy moves on too does it save the progress and, for items received, the look (the student card
## brings the lanyard, the UIT polo is put on: AvatarLook.receive_item). Either way the peer gets the server's progress
## back, so a client that went wrong is put right.

## The look of `peer_id` changed (its room shows the new look to the others).
signal look_changed(peer_id: int, avatar_json: String)
## The saved progress of `peer_id` moved on (a quest step, a first visit): ServerDrl awards what it now holds (G12a).
signal progress_changed(peer_id: int)

const EVENT_KINDS: Array[StringName] = [QuestTracker.TALKED_TO, QuestTracker.VISITED, QuestTracker.PHOTOGRAPHED,
		QuestTracker.EQUIPPED]

var lobby: NetLobby
var accounts: AccountStore
var login: ServerLogin
var quests: Array[QuestDefinition] = []
var items: Array[ItemDefinition] = []
var catalog: AvatarCatalog = preload("res://data/avatar/avatar_catalog.tres")
## The places a first visit is saved for (G10).
var places: ExplorationPlaces = preload("res://data/exploration/places.tres")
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
	var stored := str(accounts.player(login.account_of(peer_id)).get("progress_json", ""))
	if not state.apply_progress_json(stored):
		tracker.start_auto_quests()
		_save(peer_id)
	_send(peer_id)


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


## Replays a reported quest event on the server's copy; answers with the server's progress.
func report(peer_id: int, kind: String, id: String) -> void:
	if not _players.has(peer_id) or not EVENT_KINDS.has(StringName(kind)):
		return
	var inventory: InventorySystem = _players[peer_id][1]
	var given: Array[StringName] = []
	var on_added := func(item_id: StringName) -> void: given.append(item_id)
	inventory.item_added.connect(on_added)
	var changed := (_players[peer_id][2] as QuestTracker).record_event(StringName(kind), StringName(id))
	# A first visit to a place of the exploration list counts (G10), whether a quest wanted it or not.
	if StringName(kind) == QuestTracker.VISITED and places.has(StringName(id)):
		changed = (_players[peer_id][0] as GameState).mark_visited(StringName(id)) or changed
	inventory.item_added.disconnect(on_added)
	if changed:
		_save(peer_id)
		_wear(peer_id, given)
	_send(peer_id)
	if changed:
		progress_changed.emit(peer_id)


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
		changed = look.receive_item(item_id, _players[peer_id][1], catalog) or changed
	if changed:
		accounts.set_avatar(login.account_of(peer_id), look.to_json())
		look_changed.emit(peer_id, look.to_json())


func _save(peer_id: int) -> void:
	accounts.set_progress(login.account_of(peer_id), (_players[peer_id][0] as GameState).to_progress_json())


func _send(peer_id: int) -> void:
	lobby.send_progress(peer_id, (_players[peer_id][0] as GameState).to_progress_json(), login.avatar_of(peer_id))
