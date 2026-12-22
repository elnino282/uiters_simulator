class_name WelcomeWiring
extends RefCounted
## The end of the first quest in the shell (PX-01): when "Trở thành Uiter" is finished in this session, the student card
## and the confetti show once (Celebration.welcome). Progress loaded from the server completes nothing here
## (QuestTracker emits only for events), so a returning player never sees it again. Finished inside a minigame or a
## conversation, it waits until the player walks again; opening one puts it away.

const QUEST: StringName = ServerProgress.FIRST_QUEST
const LINE_FORMAT := "Chào mừng tân sinh viên khóa %d"
const LINE := "Chào mừng tân sinh viên UIT"

var _gameplay: GameplayRoot
var _celebration: Celebration
## () -> Dictionary: the card's data (StudentCard.show_card).
var _card_data: Callable
var _settings_path: String
var _waiting := false


func _init(gameplay: GameplayRoot, celebration: Celebration, card_data: Callable, settings_path: String) -> void:
	_gameplay = gameplay
	_celebration = celebration
	_card_data = card_data
	_settings_path = settings_path
	gameplay.quest_tracker.quest_completed.connect(_on_quest_completed)
	gameplay.modes.mode_changed.connect(_on_mode_changed)


func _on_quest_completed(quest: QuestDefinition) -> void:
	if quest.quest_id == QUEST and _celebration != null:
		_waiting = true
		_show.call_deferred()


func _on_mode_changed(mode: ModeController.Mode) -> void:
	if mode == ModeController.Mode.EXPLORE:
		if _waiting:
			_show.call_deferred()
	elif _celebration != null and _celebration.is_welcoming():
		_celebration.skip()


func _show() -> void:
	if not _waiting or not _gameplay.modes.is_exploring() or _gameplay.player == null:
		return
	_waiting = false
	var data: Dictionary = _card_data.call()
	var cohort := int(data.get("cohort", 0))
	_celebration.welcome(data, _gameplay.player.paperdoll().look, LINE_FORMAT % cohort if cohort > 0 else LINE,
			ClassroomScreen.reduced_motion(LocalSettings.new(_settings_path)))
