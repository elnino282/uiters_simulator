class_name TitleRules
extends RefCounted
## Which title shows over a name (G12b, PD-076; PROGRESSION.md §2.4). Static and pure. The player chooses one in the
## wardrobe (`avatar_json.title`) or AUTO (the default): Thủ khoa > Chăm chỉ > the highest ĐRL title. A chosen title
## the player no longer holds (a temporary one that ran out) falls back to AUTO.

const AUTO := &"auto"
## The temporary titles, as choices: the classroom's "Thủ khoa <môn>" of last week and the daily "Chăm chỉ".
const CHAMPION := &"temp_champion"
const DILIGENT := &"temp_diligent"


## `choice`: AUTO, CHAMPION, DILIGENT or a title item ID. `champion`: the Thủ khoa text held now ("" for none).
## `diligent`: whether "Chăm chỉ" is held now. `owned`: the title items held, item ID → text, in road order (lowest
## milestone first).
static func pick(choice: StringName, champion: String, diligent: bool, owned: Dictionary) -> String:
	if choice == CHAMPION and not champion.is_empty():
		return champion
	if choice == DILIGENT and diligent:
		return DailyRules.TITLE
	if owned.has(choice):
		return str(owned[choice])
	if not champion.is_empty():
		return champion
	if diligent:
		return DailyRules.TITLE
	return str(owned.values().back()) if not owned.is_empty() else ""


## Whether `choice` is one the player may save: AUTO, a temporary title, or a title item in `owned_ids`.
static func is_valid_choice(choice: StringName, owned_ids: Array) -> bool:
	return choice in [AUTO, CHAMPION, DILIGENT] or owned_ids.has(choice)
