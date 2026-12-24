class_name FivesLobby
extends Control

signal back_requested
signal ready_requested(on: bool)

var state := {}


func _ready() -> void:
	%Back.pressed.connect(back_requested.emit)
	%Ready.pressed.connect(func() -> void: ready_requested.emit(not state.ready[int(state.seat)]))
	for side in 2:
		var squad := get_node("%%Squad%d" % side) as Label
		var names := FivesRules.NAMES.slice(side * 5, side * 5 + 5)
		squad.text = "TM   %s\nHV   %s · %s\nTĐ   %s · %s" % names


func show_seats(data: Dictionary) -> void:
	state = data
	%Status.text = "%d/4 người   ·   Tự bắt đầu khi cả bốn sẵn sàng   ·   90 giây" % data.names.size()
	for seat in FivesRules.SEATS:
		var row := get_node("%%Seat%d" % seat) as Label
		row.text = "Đang chờ…"
		if seat < data.names.size():
			row.text = "%s%s  ·  %s" % ["Bạn · " if seat == int(data.seat) else "", data.names[seat],
					"Sẵn sàng" if data.ready[seat] else "Chưa sẵn sàng"]
	%Ready.disabled = false
	%Ready.text = "Hủy sẵn sàng" if data.ready[int(data.seat)] else "Sẵn sàng"


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		back_requested.emit()
