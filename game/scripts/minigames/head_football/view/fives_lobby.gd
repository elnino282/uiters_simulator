class_name FivesLobby
extends Control

signal back_requested
signal ready_requested(on: bool)

var state := {}
var _waiting := 10.0
var _seconds := 0.0


func _ready() -> void:
	%Back.pressed.connect(back_requested.emit)
	%Ready.pressed.connect(func() -> void: ready_requested.emit(not state.ready[int(state.seat)]))
	for side in 2:
		var squad := get_node("%%Squad%d" % side) as Label
		var names := FivesRules.NAMES.slice(side * 5, side * 5 + 5)
		squad.text = "TM   %s\nHV   %s · %s\nTĐ   %s · %s" % names


func show_seats(data: Dictionary) -> void:
	_waiting = 0.0
	state = data
	_seconds = float(data.get("seconds", 0))
	_status()
	var coop := data.has("difficulty")
	if coop:
		%Heading.text = "Sân 5  ·  Hai người đấu máy %s" % MatchEntry.LEVEL_NAMES[data.difficulty]
	for seat in FivesRules.SEATS:
		var row := get_node("%%Seat%d" % seat) as Label
		row.text = "Đang chờ…"
		if coop and seat >= 2:
			row.text = "Máy %s  ·  Sẵn sàng" % MatchEntry.LEVEL_NAMES[data.difficulty]
		elif seat < data.names.size():
			row.text = "%s%s  ·  %s" % ["Bạn · " if seat == int(data.seat) else "", data.names[seat],
					"Sẵn sàng" if data.ready[seat] else "Chưa sẵn sàng"]
	%Ready.disabled = false
	%Ready.text = "Hủy sẵn sàng" if data.ready[int(data.seat)] else "Sẵn sàng"


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		back_requested.emit()


func set_touch_enabled(on: bool) -> void:
	%Help.text = "Cần gạt để chạy · Chuyền để phối hợp hoặc cướp bóng · Sút · Đổi người" if on else \
			"WASD chạy · Shift tăng tốc · J chuyền hoặc cướp · K sút · L đổi người"


func refused(reason: int) -> void:
	var line := "Sân đang bận, hãy thử lại sau"
	if reason == ServerMatches.Refusal.FULL:
		line = "Trận này đã đủ người"
	elif reason == ServerMatches.Refusal.NOT_AT_COURT:
		line = "Hãy tới gần biển sân bóng đá"
	closed(line)


func _process(delta: float) -> void:
	if not state.is_empty() and _seconds > 0:
		var previous := ceili(_seconds)
		_seconds = maxf(0, _seconds - delta)
		if previous != ceili(_seconds):
			_status()
	if _waiting > 0:
		_waiting -= delta
		if _waiting <= 0:
			closed("Máy chủ chưa trả lời, hãy vào lại sân")


func closed(line: String) -> void:
	_waiting = 0.0
	state = {}
	%Ready.disabled = true
	%Status.text = line
	%Back.grab_focus()


func _status() -> void:
	var left := ceili(_seconds)
	var slots := 2 if state.has("difficulty") else FivesRules.SEATS
	%Status.text = "%d/%d người  ·  Chờ %d:%02d  ·  Đủ %d sẵn sàng là đá  ·  90 giây/trận" % [
			state.names.size(), slots, int(left / 60.0), left % 60, slots]
