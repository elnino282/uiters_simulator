class_name UiAudio
extends Node
## The sounds of the shell's UI (audit 2026-11-24): a tick when a button takes the focus, a blip when it is pressed, a
## bell for a notice, a chime for an item and for a finished quest, a thump for a door. A small pool of players on the
## SFX bus (the Hiệu ứng slider of Cài đặt); the streams are synthesised by tools/audio/make_ui_sfx.py (PD-060).
## One cue per frame: when two events land together (an item and its notice, a press and the next button's focus), the
## more important one sounds. It watches the buttons under its parent, the shell's HUD, as they enter the tree, so no
## screen has to wire its own. The cues heard most (focus, confirm) are under 150 ms and play at a pitch a little off
## each time (PITCH_JITTER), so they do not tire the ear; CampusAudio ducks the music under the jingles (cue_played).

## A cue sounded.
signal cue_played(cue: StringName)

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
## How far off the pitch of a cue heard often may be, either way (a share of the pitch).
const PITCH_JITTER: Dictionary[StringName, float] = {&"focus": 0.04, &"confirm": 0.04}

## The cues played so far, newest last (at most HISTORY).
var played: Array[StringName] = []
var _players: Array[AudioStreamPlayer] = []
var _next: int = 0
var _frame: int = -1
var _rank: int = -1
var _voice: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	for index in VOICES:
		var player := AudioStreamPlayer.new()
		if AudioServer.get_bus_index(SFX_BUS) >= 0:
			player.bus = SFX_BUS
		add_child(player)
		_players.append(player)
	_watch(get_parent())
	get_tree().node_added.connect(_on_node_added)


## The events of the shell that have a sound: a notice, an item, a finished quest. The shell plays a door's own
## sound (LevelExit.sound) when the player goes through it.
func bind(toast: Toast, inventory: InventorySystem, tracker: QuestTracker) -> void:
	toast.message_shown.connect(play.bind(&"notice"))
	inventory.item_added.connect(func(_id: StringName) -> void: play(&"item"))
	tracker.quest_completed.connect(func(_quest: QuestDefinition) -> void: play(&"quest_done"))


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
	var jitter: float = PITCH_JITTER.get(cue, 0.0)
	_voice.pitch_scale = 1.0 + _rng.randf_range(-jitter, jitter)
	_voice.play()
	played.append(cue)
	if played.size() > HISTORY:
		played.remove_at(0)
	cue_played.emit(cue)
	return true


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
	if not button.has_meta(&"custom_press_sound"):
		button.pressed.connect(play.bind(&"confirm"))
	button.focus_entered.connect(play.bind(&"focus"))
