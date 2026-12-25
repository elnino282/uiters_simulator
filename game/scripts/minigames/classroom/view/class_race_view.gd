class_name ClassRaceView
extends RefCounted
## Presentation of a private contest snapshot on the classroom stage.
const A := ClassRules.Action
const INK := ClassroomScreen.INK
const PAPER := ClassroomScreen.PAPER
const GOLD := ClassroomScreen.GOLD
const DIM := ClassroomScreen.DIM


static func _lineup(ui: ClassroomScreen, race: Dictionary, area: Rect2, compact: bool) -> void:
	var rows: Array = race.rows
	var width := floorf(area.size.x / rows.size())
	for i in rows.size():
		var row: Dictionary = rows[i]
		var card := Rect2(area.position.x + width * i, area.position.y, width - 4, area.size.y)
		var highlighted: bool = row.won if race.phase == "result" else row.mine
		var ink := INK if highlighted else PAPER
		ui._fill(card, GOLD if highlighted else DIM)
		var doll := ClassroomScreen.DOLL.instantiate() as Paperdoll
		doll.look = AvatarLook.from_json(row.look, doll.catalog)
		doll.raising_hand = row.won
		doll.scale = Vector2.ONE if compact else Vector2.ONE * 2
		doll.position = card.position + Vector2(17, 36) if compact else Vector2(floorf(card.get_center().x), card.end.y - 42)
		ui._body.add_child(doll)
		var x := card.position.x + (32 if compact else 4)
		var y := card.position.y + 3 if compact else card.end.y - 39
		var name_rect := Rect2(x, y, card.end.x - x - 4, 18)
		var name := ui._text(row.name, name_rect, &"OnlineTitle", ink)
		name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var detail := "%d điểm" % row.score
		if race.phase == "waiting":
			detail = "Trưởng nhóm" if i == 0 else "Sẵn sàng"
		elif race.number > ClassRace.QUESTIONS and not row.active and race.phase != "result":
			detail += " · Xem"
		if row.mine:
			detail = "Bạn · " + detail
		ui._text(detail, Rect2(x, y + 17, name_rect.size.x, 18), &"OnlineMeta", ink)
