class_name QuestHud
extends Label
## Shows the current quest objective. Observes QuestTracker; owns no quest state.

var _tracker: QuestTracker


func _ready() -> void:
	hide()


func bind(tracker: QuestTracker) -> void:
	_tracker = tracker
	_tracker.quest_started.connect(_on_progress)
	_tracker.quest_updated.connect(_on_progress.unbind(1))
	_tracker.quest_completed.connect(_on_completed)


func _on_progress(quest: QuestDefinition) -> void:
	var objective := _tracker.current_objective(quest)
	text = "Nhiệm vụ: %s\n• %s" % [quest.title, objective.description if objective else ""]
	show()


func _on_completed(quest: QuestDefinition) -> void:
	text = "Hoàn thành: %s" % quest.title
	show()
