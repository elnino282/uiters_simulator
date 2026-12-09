extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/piano_mailbox_test.gd
## The melody mailbox's lists (PD-096) under the keyboard: the focus stays on the same friend or letter when the list
## comes again, and goes to Quay lại when that row is gone, so Enter never chooses somebody else.

const MAILBOX := "res://scenes/minigames/piano/piano_mailbox.tscn"


func run_tests() -> void:
	var cell := Control.new()
	cell.size = Vector2(640, 360)
	root.add_child(cell)
	var box := (load(MAILBOX) as PackedScene).instantiate() as PianoMailbox
	cell.add_child(box)
	await ticks(2)
	var list := box.get_node("%List") as Control
	var back := box.get_node("%Back") as Button
	var chosen := record(box.chosen)
	var binh: Dictionary = {"id": 2, "name": "Bình", "online": true}
	var an: Dictionary = {"id": 1, "name": "An", "online": true}

	box.show_friends([binh] as Array[Dictionary])
	box.focus_default()
	check(_row(list, 0).has_focus() and _row(list, 0).text == "Bình", "The first friend has the focus")
	box.show_friends([an, binh] as Array[Dictionary])
	await ticks(1)
	check(_row(list, 1).has_focus() and _row(list, 1).text == "Bình", "A friend added above: the focus stays on Bình")
	await tap_action(&"ui_accept")
	check_eq(chosen, [[2]], "and Enter chooses Bình")
	box.show_friends([binh, an] as Array[Dictionary])
	await ticks(1)
	check(_row(list, 0).has_focus(), "Sorted the other way round, it follows Bình")
	box.show_friends([an] as Array[Dictionary])
	await ticks(1)
	check(back.has_focus() and not _row(list, 0).has_focus(), "Bình gone from the list: the focus goes to Quay lại, not to An")
	box.show_friends([an, binh] as Array[Dictionary])
	await ticks(1)
	check(back.has_focus(), "and stays there when the list comes again")
	back.release_focus()
	box.show_friends([binh, an] as Array[Dictionary])
	await ticks(1)
	check(root.gui_get_focus_owner() == null, "A list nobody had the focus in takes none")

	var letters: Array[Dictionary] = [
		{"id": 7, "name": "Bình", "age": 60, "reply": false, "heard": true},
		{"id": 9, "name": "An", "age": 30, "reply": false, "heard": false},
	]
	box.show_letters(letters)
	_row(list, 0).grab_focus()
	letters.push_front({"id": 12, "name": "Chi", "age": 1, "reply": false, "heard": false})
	box.show_letters(letters)
	await ticks(1)
	check(_row(list, 1).has_focus(), "The letters keep the focus the same way")
	chosen.clear()
	await tap_action(&"ui_accept")
	check_eq(chosen, [[7]], "and Enter opens that letter")
	cell.free()


func _row(list: Control, index: int) -> Button:
	return list.get_child(index) as Button
