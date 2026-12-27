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
		if compact:
			doll.position = card.position + Vector2(17, 31)
		else:
			# The feet extend 7 px below the origin. Centre the 2× figure above both text rows.
			doll.position = Vector2(floorf(card.get_center().x), floorf(card.get_center().y) - 2)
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
		if row.mine and (not compact or name_rect.size.x >= 108 or row.active):
			detail = "Bạn · " + detail
		ui._text(detail, Rect2(x, y + 17, name_rect.size.x, 18), &"OnlineMeta", ink)


static func _stage(ui: ClassroomScreen, race: Dictionary, w: float, h: float) -> void:
	var result: bool = race.phase == "result"
	var waiting: bool = race.phase == "waiting"
	var count: int = race.rows.size()
	var area := Rect2(4, 48, w - 8, h - 104)
	ui._panel(area)
	var title := "Sẵn sàng thi đấu!"
	if waiting:
		title = "Nhóm thi đấu  ·  %d / 4" % count
	elif result:
		title = "%s chiến thắng!" % race.winner
	var title_rect := Rect2(12, 52, w - 24, 34)
	ui._text(title, title_rect, &"OnlineSubheading", INK).name = "RaceTitle"
	_lineup(ui, race, Rect2(14, 88, w - 24, h - 186), false)
	var rules := "15 câu · Đúng nhanh nhất +1 · Sai không trừ điểm · Không trợ giúp"
	if result:
		rules = "Bốc thăm sau 3 câu phụ không có điểm" if race.drawn else "Kết quả trận đấu"
	elif waiting:
		rules += "\nHòa điểm cao nhất thì đấu tối đa 3 câu phụ. Vẫn hòa thì bốc thăm."
	ui._text(rules, Rect2(14, h - 98, w - 28, 36), &"OnlineTitle", INK)
	var action := Rect2(4, h - 50, w - 8, 46)
	if result:
		ui._button("Về sảnh lớp", action, ui._race_act.bind(A.RACE_LEAVE), &"OnlinePrimary", "cl_lock")
	elif waiting and race.captain:
		var ready := count >= ClassRace.MIN_PLAYERS
		var start := ui._button("Bắt đầu" if ready else "Chờ thêm ít nhất 1 bạn", action,
				ui._race_act.bind(A.RACE_START), &"OnlinePrimary", "cl_lock")
		start.disabled = not ready
	else:
		var line := "Chờ %s bắt đầu…" % race.rows[0].name if waiting else "Chọn đáp án để gửi ngay."
		ui._text(line, action, &"UiSection", PAPER)


static func _answers(ui: ClassroomScreen, race: Dictionary, w: float, h: float) -> void:
	var reveal: bool = race.phase == "reveal"
	var watching_playoff: bool = not reveal and not race.can_answer and race.choice < 0
	for i in ClassQuestion.CHOICES:
		var mark := ""
		var ground: Variant = null
		if reveal and race.answer == i:
			mark = "Đúng · "
			ground = ClassroomScreen.GREEN
		elif race.choice == i:
			mark = "Sai · " if reveal else "Đã gửi · "
			ground = ClassroomScreen.RED if reveal else GOLD
		var rect := Rect2(4 + (i % 2) * (w - 4) / 2, h - 98 + (i / 2) * 48, (w - 4) / 2 - 4, 46)
		var tile := ui._button(mark + "ABCD"[i] + ".  " + str(race.choices[i]), rect,
				ui._race_act.bind(A.RACE_ANSWER, i), &"OnlineButton", "cl_answer_%d" % (i + 1))
		tile.disabled = not race.can_answer
		ui._style_answer(tile, ground, watching_playoff)


static func _round(ui: ClassroomScreen, race: Dictionary, w: float, h: float) -> void:
	_lineup(ui, race, Rect2(4, 47, w - 4, 42), true)
	ui._project_question(race, Rect2(4, 92, w - 8, h - 228))
	var info := "Chạm một đáp án để gửi ngay." if TouchSettings.is_enabled(ui.settings) else "Chọn A–D hoặc 1–4 để gửi ngay."
	if race.phase == "reveal":
		var award := "%s +1" % race.scorer if race.scorer != "" else "Không ai ghi điểm"
		info = "%s  ·  %s" % [award, race.why]
	elif race.choice >= 0:
		info = "Đã gửi %s · Chờ các bạn còn lại…" % "ABCD"[int(race.choice)]
	elif not race.can_answer:
		info = "Bạn đang xem câu phụ. Chỉ các bạn đồng hạng nhất được trả lời."
	ui._text(info, Rect2(6, h - 135, w - 12, 36), &"OnlineTitle", GOLD).name = "RaceInfo"
	_answers(ui, race, w, h)


static func render(ui: ClassroomScreen, race: Dictionary, w: float, h: float) -> void:
	var playing: bool = race.phase in ["question", "reveal"]
	ui._text("ĐẤU KIẾN THỨC", Rect2(4, 0, 128, 46), &"UiSection", GOLD)
	var heading := "Lớp CLC · Tòa C"
	if playing:
		var extra := int(race.number) - ClassRace.QUESTIONS
		heading = "Câu phụ %d / %d" % [extra, ClassRules.PLAYOFF_LIMIT] if extra > 0 else "Câu %02d / 15" % race.number
	ui._text(heading, Rect2(132, 0, w - 308, 46), &"UiSection", PAPER).name = "RaceRound"
	if race.phase == "waiting":
		ui._button("Rời nhóm", Rect2(w - 106, 1, 102, 44), ui._race_act.bind(A.RACE_LEAVE))
	elif race.phase != "result":
		ui._button("Xin dừng", Rect2(w - 106, 1, 102, 44), ui._open.bind("withdraw"))
	var clock_rect := Rect2(w - 174, 0, 66, 46)
	if race.phase == "reveal" and race.scorer == "":
		ui._text("Đáp án " + "ABCD"[int(race.answer)], clock_rect, &"OnlineTitle", GOLD).name = "RaceAnswer"
	elif playing or race.phase == "intro":
		ui._clock = ui._text("", clock_rect, &"OnlineSubheading", PAPER)
	if playing:
		_round(ui, race, w, h)
	else:
		_stage(ui, race, w, h)
