class_name NotebookPage
extends PanelContainer
## The menu's Sổ tay tab (G10, Figma 101:150, half scale): three cards. Nhiệm vụ: the quest and its steps (done, the
## current one, to come). Khám phá: the share of the campus visited and the places. Thành tích: the bests of the
## minigames and the accessories unlocked. A view only: the shell gives it the numbers when the tab opens.

const NO_QUEST := "Chưa có nhiệm vụ"
const DONE := "Xong"
const NOW := "Đang làm"
const EXPLORE_FORMAT := "%d %%"
const VISITED := "Đã đến"
const NOT_YET := "—"
const SHOOTOUT_FORMAT := "Ném bóng — kỷ lục %s"
const PIANO_FORMAT := "Piano — hạng %s"
const VERSUS_FORMAT := "Đối kháng — Elo %s"
const ACCESSORY_FORMAT := "Phụ kiện đã mở %d/%d"
const NONE := "—"

@onready var _quest_title: Label = %QuestTitle
@onready var _steps: VBoxContainer = %Steps
@onready var _explore: Label = %ExplorePercent
@onready var _bar: UiProgressBar = %NotebookBar
@onready var _places: VBoxContainer = %NotebookPlaces
@onready var _records: VBoxContainer = %Records


## The quest's title and its steps as [text, state] with state -1 done, 0 current, 1 to come; "" for no quest.
func show_quest(title: String, steps: Array) -> void:
	_quest_title.text = title if not title.is_empty() else NO_QUEST
	var rows: Array = []
	for step: Array in steps:
		rows.append([step[0], DONE if int(step[1]) < 0 else (NOW if int(step[1]) == 0 else ""), int(step[1]) <= 0])
	MapSide._fill(_steps, rows)


func show_explored(places: ExplorationPlaces, visited: Array[StringName]) -> void:
	var percent := places.percent(visited)
	_explore.text = EXPLORE_FORMAT % percent
	_bar.percent = percent
	MapSide._fill(_places, places.names.keys().map(func(id: StringName) -> Array:
		return [places.names[id], VISITED if visited.has(id) else NOT_YET, visited.has(id)]))


## Bests: a negative number or an empty letter shows as "—".
func show_records(shootout_best: int, piano_letter: String, elo: int, accessories: int, accessories_total: int) -> void:
	MapSide._fill(_records, [
		[SHOOTOUT_FORMAT % (str(shootout_best) if shootout_best >= 0 else NONE), "", shootout_best >= 0],
		[PIANO_FORMAT % (piano_letter if not piano_letter.is_empty() else NONE), "", not piano_letter.is_empty()],
		[VERSUS_FORMAT % (str(elo) if elo >= 0 else NONE), "", elo >= 0],
		[ACCESSORY_FORMAT % [accessories, accessories_total], "", accessories > 0]])
