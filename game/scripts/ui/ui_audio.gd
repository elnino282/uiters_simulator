class_name UiAudio
extends Node
## The sounds of the shell's UI (audit 2026-11-24): a tick when a button takes the focus, a blip when it is pressed, a
## bell for a notice, a chime for an item and for a finished quest, a thump for a door. A small pool of players on the
## SFX bus (the Hiệu ứng slider of Cài đặt); the streams are synthesised by tools/audio/make_ui_sfx.py (PD-060).
## One cue per frame: when two events land together (an item and its notice, a press and the next button's focus), the
## more important one sounds. It watches the buttons under its parent, the shell's HUD, as they enter the tree, so no
## screen has to wire its own.

const SFX_BUS := &"SFX"
const VOICES := 4
## How many played cues `played` keeps for tests.
const HISTORY := 32
const CUES: Dictionary[StringName, AudioStream] = {
	&"focus": preload("res://assets/audio/ui/focus.wav"),
	&"confirm": preload("res://assets/audio/ui/confirm.wav"),
	&"notice": preload("res://assets/audio/ui/notice.wav"),
	&"door": preload("res://assets/audio/ui/door.wav"),
	&"item": preload("res://assets/audio/ui/item.wav"),
	&"quest_done": preload("res://assets/audio/ui/quest_done.wav"),
}
## Least to most important: within one frame a later cue replaces an earlier one.
const PRIORITY: Array[StringName] = [&"focus", &"confirm", &"notice", &"door", &"item", &"quest_done"]
const LEVEL_DB: Dictionary[StringName, float] = {&"focus": -8.0, &"confirm": -6.0, &"notice": -6.0, &"door": -4.0}

## The cues played so far, newest last (at most HISTORY).
var played: Array[StringName] = []
var _players: Array[AudioStreamPlayer] = []
var _next: int = 0
var _frame: int = -1
var _rank: int = -1
var _voice: AudioStreamPlayer
## The first level loads with the game, not through a door.
var _entered: bool = false


func _ready() -> void:
	for index in VOICES:
		var player := AudioStreamPlayer.new()
		if AudioServer.get_bus_index(SFX_BUS) >= 0:
			player.bus = SFX_BUS
		add_child(player)
		_players.append(player)
	_watch(get_parent())
	get_tree().node_added.connect(_on_node_added)


## The events of the shell that have a sound: a notice, an item, a finished quest, a door.
func bind(toast: Toast, inventory: InventorySystem, tracker: QuestTracker, level_host: LevelHost) -> void:
	toast.message_shown.connect(play.bind(&"notice"))
	inventory.item_added.connect(func(_id: StringName) -> void: play(&"item"))
	tracker.quest_completed.connect(func(_quest: QuestDefinition) -> void: play(&"quest_done"))
	level_host.level_loaded.connect(_on_level_loaded)


## Plays `cue`; false when there is no such cue or a more important one already sounds this frame.
func play(cue: StringName) -> bool:
	var rank := PRIORITY.find(cue)
	if rank < 0:
		return false
	var frame := Engine.get_process_frames()
	if frame == _frame:
		if rank <= _rank:
			return false
		_voice.stop()
		played.pop_back()
	else:
		_voice = _players[_next]
		_next = (_next + 1) % _players.size()
	_frame = frame
	_rank = rank
	_voice.stream = CUES[cue]
	_voice.volume_db = LEVEL_DB.get(cue, 0.0)
	_voice.play()
	played.append(cue)
	if played.size() > HISTORY:
		played.remove_at(0)
	return true


func _on_level_loaded(_facade: LevelFacade) -> void:
	if _entered:
		play(&"door")
	_entered = true


func _on_node_added(node: Node) -> void:
	if node is BaseButton and get_parent().is_ancestor_of(node):
		_hook(node)


func _watch(node: Node) -> void:
	if node is BaseButton:
		_hook(node)
	for child in node.get_children():
		_watch(child)


## A button that leaves and enters the tree again is hooked once.
func _hook(button: BaseButton) -> void:
	if button.has_meta(&"ui_audio"):
		return
	button.set_meta(&"ui_audio", true)
	button.pressed.connect(play.bind(&"confirm"))
	button.focus_entered.connect(play.bind(&"focus"))
