class_name NotebookPage
extends PanelContainer
## The menu's Sổ tay tab (G10, Figma 101:150, half scale): three cards. Nhiệm vụ: the quest and its steps (done, the
## current one, to come), or once the quests are done, today's challenges. Khám phá: the share of the campus visited
## and the places. Thành tích: in a room the year and the ĐRL (with today's), then the bests of the minigames and
## the accessories unlocked (UX audit 2026-12-02). A view only: the shell gives it the numbers when the tab opens.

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
const YEAR_DRL_FORMAT := "%s · %d ĐRL"
const YEAR_FORMAT := "Năm %d"
const GRADUATED := "Tốt nghiệp"
const TODAY_FORMAT := "ĐRL hôm nay +%d/%d"
const DAILY_TITLE := "Thử thách hôm nay · %d/%d"
const DAILY_PROGRESS := "%d/%d"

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


## Today's challenges ({text, progress, target, done}, as DailyWiring keeps them) in place of the finished quest.
func show_daily(challenges: Array) -> void:
	var rows: Array = []
	var done := 0
	for challenge: Dictionary in challenges:
		var finished := bool(challenge.get("done", false))
		done += int(finished)
		rows.append([str(challenge.get("text", "")), DONE if finished
				else DAILY_PROGRESS % [int(challenge.get("progress", 0)), int(challenge.get("target", 0))], finished])
	_quest_title.text = DAILY_TITLE % [done, challenges.size()]
	MapSide._fill(_steps, rows)


## Bests: a negative number or an empty letter shows as "—". `drl`: the ĐRL state of the room (DrlWiring.state;
## empty outside one, and then no ĐRL rows).
func show_records(shootout_best: int, piano_letter: String, elo: int, accessories: int, accessories_total: int,
		drl: Dictionary = {}) -> void:
	var rows: Array = []
	if not drl.is_empty():
		var badge := int(drl.get("badge", 1))
		var points := int(drl.get("drl", 0))
		rows.append([YEAR_DRL_FORMAT % [GRADUATED if badge > DrlRules.MAX_YEAR else YEAR_FORMAT % badge, points], "", points > 0])
		var today := int(drl.get("today_drl", 0))
		rows.append([TODAY_FORMAT % [today, int(drl.get("today_cap", DrlRules.DAY_TARGET))], "", today > 0])
	MapSide._fill(_records, rows + [
		[SHOOTOUT_FORMAT % (str(shootout_best) if shootout_best >= 0 else NONE), "", shootout_best >= 0],
		[PIANO_FORMAT % (piano_letter if not piano_letter.is_empty() else NONE), "", not piano_letter.is_empty()],
		[VERSUS_FORMAT % (str(elo) if elo >= 0 else NONE), "", elo >= 0],
		[ACCESSORY_FORMAT % [accessories, accessories_total], "", accessories > 0]])
