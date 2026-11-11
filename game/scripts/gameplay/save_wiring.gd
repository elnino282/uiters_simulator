class_name SaveWiring
extends RefCounted
## Autosave and resume (PD-019/022), split from GameplayRoot by feature (PD-002). Saves after a quest change, a gate
## pass and a new album photo (at most once per frame), and at once when the player leaves for the title screen.
## resume() loads the save into GameState before the quests start, then puts the player and the views where the
## state says. Without a SaveService (running main.tscn directly, tests) it does nothing. Method connections only:
## a lambda here would hold this object strongly from the systems it listens to.

var _service: SaveService
var _state: GameState
var _player: Player
var _guidance: GuidanceWiring
var _hud: QuestHud
var _toast: Toast
var _pending: bool = false
## Snapshots written so far (tests read it).
var saves: int = 0


func _init(service: SaveService, state: GameState, player: Player, tracker: QuestTracker, journal: JournalSystem,
		gate: GateCheckpoint, pause_menu: PauseMenu, guidance: GuidanceWiring, hud: QuestHud, toast: Toast) -> void:
	_service = service
	_state = state
	_player = player
	_guidance = guidance
	_hud = hud
	_toast = toast
	if _service == null:
		return
	tracker.quest_started.connect(_on_quest_event)
	tracker.quest_updated.connect(_on_quest_updated)
	tracker.quest_completed.connect(_on_quest_event)
	journal.entry_unlocked.connect(_on_entry_unlocked)
	if gate != null:
		gate.passage_granted.connect(request_save)
	if pause_menu != null:
		pause_menu.title_requested.connect(save_now)
	if not _service.is_persistent() and _toast != null:
		_toast.show_message(Toast.SAVE_NOT_PERSISTENT)


func is_enabled() -> bool:
	return _service != null


## Loads the save, if there is one. A save that cannot be read is moved aside and the game starts fresh.
func resume() -> bool:
	if _service == null or not _service.has_save():
		return false
	if not _state.restore(_service.load()):
		_service.quarantine()
		if _toast != null:
			_toast.show_message(Toast.SAVE_UNREADABLE)
		return false
	# Deferred: the level root's own _ready (it runs after this one) puts the player on the spawn point first.
	_place_player.call_deferred()
	_player.set_uniform(not _state.outfit.is_empty())
	_guidance.refresh()
	_hud.show_current()
	return true


## Saves at the end of this frame; more requests in the same frame share that save.
func request_save() -> void:
	if _service == null or _pending:
		return
	_pending = true
	_save_deferred.call_deferred()


func save_now() -> void:
	if _service == null:
		return
	_state.player_position = _player.global_position
	if _service.save(_state.to_snapshot()):
		saves += 1


func _place_player() -> void:
	_player.global_position = _state.player_position
	_guidance.refresh()


func _save_deferred() -> void:
	_pending = false
	save_now()


func _on_quest_event(_quest: QuestDefinition) -> void:
	request_save()


func _on_quest_updated(_quest: QuestDefinition, _step: int) -> void:
	request_save()


func _on_entry_unlocked(_location_id: StringName) -> void:
	request_save()
