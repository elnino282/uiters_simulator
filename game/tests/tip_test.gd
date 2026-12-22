extends SceneTreeTest
## godot --headless --path game --script res://tests/tip_test.gd
## Tips shown once each (PX-10, TipWiring): the card after three seconds beside someone, Đi nhanh on a long walk, the chat
## when someone comes in; never what the player did already, one a minute, only while free, none when turned off; kept on
## this device.

const SETTINGS := "user://test_tip_settings.cfg"

var tips: TipWiring
var toast: Toast
var player: Player
var members: Array = []
var free_now := [true]
var travel_ready := [true]


func run_tests() -> void:
	_forget()
	player = Player.new()
	toast = (load("res://scenes/ui/toast.tscn") as PackedScene).instantiate() as Toast
	root.add_child(toast)
	_test_near()
	_test_walk()
	_test_join()
	_test_limits()
	toast.queue_free()
	player.free()
	await ticks(1)
	_forget()


func _forget() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))
	members = []
	free_now[0] = true
	travel_ready[0] = true


func _open() -> void:
	tips = TipWiring.new(SETTINGS, toast, {"members": func() -> Array: return members, "player": func() -> Player: return player,
			"free": func() -> bool: return free_now[0], "can_travel": func() -> bool: return travel_ready[0],
			"name_of": func(peer: int) -> String: return "Bình" if peer == 7 else "Lan"})


## What the toast said since the last call.
func _said() -> String:
	var text := toast.current()
	toast._left = 0.0
	toast._process(0.1)
	return text


func _pass(seconds: float) -> void:
	for step in roundi(seconds / 0.25):
		tips.advance(0.25)


func _test_near() -> void:
	_forget()
	_open()
	members = [[7, Vector2(30, 0)], [8, Vector2(90, 0)]]
	_pass(2.5)
	check_eq(_said(), "", "Someone who only passes by brings no tip")
	_pass(1.0)
	check_eq(_said(), "Bấm vào Bình để xem thẻ", "Three seconds beside someone does")
	_pass(200.0)
	check_eq(_said(), "", "and only once")
	_open()
	_pass(200.0)
	check_eq(_said(), "", "also after the game was started again")
	_forget()
	_open()
	tips.learned(TipWiring.CARD)
	members = [[7, Vector2.ZERO]]
	_pass(10.0)
	check_eq(_said(), "", "A player who opened a card never needs it")


func _test_walk() -> void:
	_forget()
	_open()
	player.velocity = Vector2(80, 0)
	_pass(10.0)
	player.velocity = Vector2.ZERO
	_pass(2.0)
	player.velocity = Vector2(80, 0)
	_pass(10.0)
	check_eq(_said(), "", "Two short walks are not a long one")
	travel_ready[0] = false
	_pass(20.0)
	check_eq(_said(), "", "Nothing before Đi nhanh is there")
	travel_ready[0] = true
	_pass(0.5)
	check_eq(_said(), "Đi xa? Nhấn M rồi Đi nhanh", "A long walk tells of Đi nhanh")
	player.velocity = Vector2.ZERO


func _test_join() -> void:
	_forget()
	_open()
	tips.count_changed(3)
	check_eq(_said(), "", "The count on joining is nobody coming in")
	tips.count_changed(2)
	check_eq(_said(), "", "Nor is someone leaving")
	tips.count_changed(3)
	check_eq(_said(), "Có người vào phòng: nhấn T để chào", "Someone coming in is")
	tips.left_room()
	tips.count_changed(5)
	check_eq(_said(), "", "Another room starts anew")


func _test_limits() -> void:
	_forget()
	_open()
	tips.count_changed(1)
	tips.count_changed(2)
	check(not _said().is_empty(), "One tip")
	members = [[7, Vector2.ZERO]]
	_pass(30.0)
	check_eq(_said(), "", "and no second one within the minute")
	free_now[0] = false
	_pass(60.0)
	check_eq(_said(), "", "nor in a dialogue or a game")
	free_now[0] = true
	_pass(3.5)
	check_eq(_said(), "Bấm vào Bình để xem thẻ", "but after both")
	_forget()
	LocalSettings.new(SETTINGS).set_value(SettingsPage.SECTION, SettingsPage.TIPS, false)
	_open()
	members = [[7, Vector2.ZERO]]
	_pass(10.0)
	check(_said().is_empty() and not tips.is_known(TipWiring.CARD), "Cài đặt › Gợi ý off: none, and none is used up")
