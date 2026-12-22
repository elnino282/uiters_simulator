class_name PoolLesson
extends Node
## 3 cú mẫu (PX-39): three prepared shots at the practice table, each about one thing: straight, at an angle, and with
## little power. One line says what to try. A shot that misses is set again, three tries in all, then the next one comes.
## Enter or Bỏ qua (the Xếp lại bàn button meanwhile) racks the balls and leaves the player at the free practice table,
## as the last shot does. It only places balls and listens; the screen's match runs as in any practice.

## The three were played or skipped.
signal finished

const LINE_GAP := 1.0
const TRIES := 3
const BALL := 1
## A ball far from the shots, so that the table is never empty (an empty practice table racks itself).
const FAR_BALL := 8
const FAR_AT := Vector2(60.0, 40.0)
## The most power that counts as a soft shot.
const SOFT := 0.3
## Pocket (PoolTable.pockets), how far before its mouth the ball lies, how far behind that the cue ball, how far off the
## straight line (degrees), the line, and the word when it is done.
const SHOTS: Array[Dictionary] = [
	{"pocket": 5, "ball": 40.0, "cue": 110.0, "off": 0.0, "word": "Thẳng vào lỗ!",
			"line": "Kéo trên bàn để ngắm giữa bi vàng, rồi kéo thanh lực xuống và thả"},
	{"pocket": 5, "ball": 32.0, "cue": 80.0, "off": 25.0, "word": "Chéo đẹp!",
			"line": "Ngắm chạm mép bi: vạch trắng trên bi chỉ hướng bi chạy"},
	{"pocket": 1, "ball": 45.0, "cue": 160.0, "off": 0.0, "word": "Vừa tay!", "soft": true,
			"line": "Chỉ kéo lực khoảng 15%: mạnh hơn là bi cái lăn theo xuống lỗ"},
]
const AGAIN := "Thử lại nhé"
const TOO_HARD := "Vào rồi, giờ thử nhẹ tay hơn"
const NEXT := "Không sao, sang cú tiếp theo"
const DONE := "Xong 3 cú!"
const SKIP := "Bỏ qua"
const RERACK := "Xếp lại bàn"

var screen: PoolScreen
## The shot on the table, -1 when no lesson runs.
var index: int = -1
var tries: int = 0
var _potted: bool = false
var _scratched: bool = false
var _coach := MatchCoach.new()


## `practice` is a practice table (PoolScreen.begin_practice).
func _init(practice: PoolScreen) -> void:
	name = "Lesson"
	screen = practice
	screen.add_child(self)
	screen.add_child(_coach)
	screen.move_child(_coach, screen.get_node(^"VersusPause").get_index())
	_coach.hide()
	screen.game.event.connect(_on_event)
	screen.lesson_requested.connect(start)


func is_running() -> bool:
	return index >= 0


## From the first shot, between two shots of the practice.
func start() -> void:
	if is_running() or not screen.my_turn():
		return
	index = 0
	tries = 0
	_show_buttons()
	_set_up()


func _set_up() -> void:
	var shot := SHOTS[index]
	var sim := screen.game.sim
	var into := screen.game.table.pocket_axes[shot.pocket]
	var ball: Vector2 = screen.game.table.pocket_mouths[shot.pocket] - into * float(shot.ball)
	for each in PoolSim.BALLS:
		sim.remove(each)
	sim.place(FAR_BALL, FAR_AT)
	sim.place(BALL, ball)
	# The cue ball meets the ball at the point behind it: `off` turns the way to that point.
	var ghost := ball - into * screen.game.table.ball_radius * 2.0
	sim.place(PoolSim.CUE, ghost - into.rotated(deg_to_rad(shot.off)) * float(shot.cue))
	screen.game.breaking = false
	screen.game.in_hand = false
	screen.aim = 0.0
	_potted = false
	_scratched = false
	_coach.begin([[shot.line, shot.line, func() -> bool: return false]], screen.touch_enabled)
	# In the strip under the table, off the cloth.
	_coach.position.y = screen.size.y - _coach.size.y - LINE_GAP


func _on_event(kind: StringName, a: int, _b: int) -> void:
	if not is_running():
		return
	match kind:
		&"pot":
			_potted = _potted or a == BALL
			_scratched = _scratched or a == PoolSim.CUE
		&"turn":
			_judge()
		&"rack":
			_end()


func _judge() -> void:
	var shot := SHOTS[index]
	var soft: bool = not shot.get("soft", false) or screen.last_power <= SOFT
	tries += 1
	if _potted and not _scratched and soft:
		screen.hud.shout(shot.word)
	elif tries < TRIES:
		screen.hud.shout(TOO_HARD if _potted and not _scratched else AGAIN)
		_set_up()
		return
	else:
		screen.hud.shout(NEXT)
	tries = 0
	index += 1
	if index < SHOTS.size():
		_set_up()
		return
	screen.hud.shout(DONE)
	screen.rerack()


func _end() -> void:
	index = -1
	_coach.hide()
	_show_buttons()
	finished.emit()


func _show_buttons() -> void:
	(screen.get_node(^"%Rerack") as Button).text = SKIP if is_running() else RERACK
	(screen.get_node(^"%Shots") as Button).visible = not is_running()


func _unhandled_input(event: InputEvent) -> void:
	if is_running() and screen.my_turn() and event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		screen.rerack()
