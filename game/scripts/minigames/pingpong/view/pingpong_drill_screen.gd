class_name PingpongDrillScreen
extends PingpongScreen
## Tập 5 quả (PX-39): five slow serves to answer, each about one thing of the paddle: meeting the ball, across, hard,
## pulled back for backspin, then as the player likes. One line says what to try; a ball that does not come back, or
## comes back another way, is served once more, then the next one comes, so the whole takes less than 40 seconds. Enter
## or Bỏ qua ends it at any moment. Then a card offers a match at Dễ, the five again, or the way back.
## Nothing is counted: no round is opened on the server, no star, no ĐRL.

signal match_requested
## The five were played or skipped: this device need not be told of them again.
signal drilled

const FEEDER := 1
const TRIES := 2
## Ticks the feeder waits before a serve, and how long a word stays after a ball.
const READY_TICKS := 45
const WORD_TICKS := 50
const LINE_GAP := 3.0
const FEEDER_DEPTH := 1.6
## The feeder's swing: a slow serve that comes up on the player's half.
const FEED_SWING := 3.4
## What counts as across (sideways over forward speed of the ball), hard (m/s to the net), and backspin (rad/s).
const ACROSS := 0.25
const HARD := 4.2
const BACK := 12.0
## The five balls: where the feeder stands, the line, and the word when it is done.
const BALLS: Array[Dictionary] = [
	{"id": &"meet", "x": 0.0, "line": "Đợi bóng nảy bên bạn rồi đưa vợt ra đón", "word": "Đỡ được rồi!"},
	{"id": &"across", "x": 0.0, "line": "Vung vợt chéo sang trái hoặc phải lúc chạm bóng", "word": "Chéo đẹp!"},
	{"id": &"hard", "x": 0.15, "line": "Vung nhanh về phía lưới lúc chạm bóng", "word": "Mạnh lắm!"},
	{"id": &"back", "x": -0.15, "line": "Kéo nhẹ vợt về phía bạn lúc chạm bóng: bóng xoáy ngược", "word": "Xoáy rồi!"},
	{"id": &"free", "x": 0.3, "line": "Quả cuối: đánh theo ý bạn", "word": "Đẹp!"},
]
const COUNT_FORMAT := "Quả %d / %d"
const MISSED := "Thử lại quả này"
const WENT_OUT := "Chưa vào bàn, thử lại"
const OTHER_WAY := "Qua lưới rồi! Thử đúng cách này"
const NEXT := "Không sao, quả tiếp theo"
const SKIP := "Bỏ qua"
const DONE := "Xong 5 quả!"
const DONE_LINE := "Giao bóng: quẹt vợt qua quả bóng đang chờ."

var ball_index: int = 0
## Which try of this ball it is, from 0.
var tries: int = 0
var _wait: int = 0
var _word_left: int = 0
## The ball was judged; the next is set once its word was read.
var _judged: bool = false
var _met: bool = false
var _goal: bool = false
var _coach := MatchCoach.new()
var _card: VersusPause
var _skip := Button.new()


func _ready() -> void:
	super()
	add_child(_coach)
	move_child(_coach, _pause_menu.get_index())
	_card = (load(PAUSE_SCENE) as PackedScene).instantiate() as VersusPause
	_card.name = "Done"
	add_child(_card)
	_card.resume_requested.connect(match_requested.emit)
	_card.how_to_requested.connect(start)
	_card.leave_requested.connect(leave_requested.emit)
	_skip.name = "Skip"
	_skip.text = SKIP
	_skip.focus_mode = Control.FOCUS_NONE
	_skip.pressed.connect(finish)
	add_child(_skip)
	move_child(_skip, _pause.get_index())
	_place_skip()


func begin_drill() -> void:
	begin(&"easy", 1)
	ai = null
	hud.show_faces(null, null)
	start()


## From the first ball (the card's Tập lại too).
func start() -> void:
	ball_index = 0
	tries = 0
	page = Page.LIVE
	audio.set_paused(false)
	_card.close()
	_pause.show()
	_skip.show()
	pad.take_fresh()
	_fresh_next = true
	_set_up()


## The feeder about to serve this ball.
func _set_up() -> void:
	var paddle := game.paddles[my_seat].snapshot()
	game = PingpongMatch.new(PARAMS, FEEDER)
	game.paddles[my_seat].restore(paddle)
	game.paddles[FEEDER].apply(_feeder_input(true))
	_ball_before = game.sim.position
	_wait = READY_TICKS
	_judged = false
	_met = false
	_goal = false
	hud.clear_point()
	var line: String = BALLS[ball_index].line
	_coach.begin([[line, line, func() -> bool: return false]], touch_enabled)
	# At the very bottom: the paddle plays above it.
	_coach.position.y = size.y - _coach.size.y - LINE_GAP
	_refresh()


func _feeder_input(fresh: bool = false) -> int:
	return PingpongInput.pack(BALLS[ball_index].x, FEEDER_DEPTH, fresh)


func _physics_process(_delta: float) -> void:
	if page != Page.LIVE:
		return
	audio.advance(0.0)
	_ball_before = game.sim.position
	_turn(game.sim.spin)
	for seat in 2:
		_swing_before[seat] = game.paddles[seat].velocity
	if game.phase == PingpongMatch.Phase.SERVE:
		_wait -= 1
		if _wait <= 0:
			game.feed(Vector3(0.0, 0.0, FEED_SWING))
	game.step(_my_input(), _feeder_input())
	stage.court.push_trail(game.sim.position)
	_read_play()
	if _judged:
		_word_left -= 1
		if _word_left <= 0:
			_go_on()
	else:
		_judge()


## The player's stroke is read when it meets the ball; the ball counts once it comes down on the feeder's half.
func _judge() -> void:
	if not _met and game.rules.striker == my_seat:
		_met = true
		_goal = does(BALLS[ball_index].id, game.sim.velocity, game.sim.spin)
	if _met and (game.rules.striker == FEEDER or game.rules.bounces > 0):
		_say(BALLS[ball_index].word if _goal else (OTHER_WAY if tries + 1 < TRIES else NEXT), _goal)
	elif game.phase == PingpongMatch.Phase.POINT:
		_goal = false
		_say((WENT_OUT if _met else MISSED) if tries + 1 < TRIES else NEXT, false)


## Whether a ball leaving the player's paddle so did what ball `id` asks.
static func does(id: StringName, velocity: Vector3, spin: Vector3) -> bool:
	match id:
		&"across":
			return absf(velocity.x) >= ACROSS * absf(velocity.z)
		&"hard":
			return -velocity.z >= HARD
		&"back":
			return spin.x >= BACK
	return true


func _say(word: String, good: bool) -> void:
	_judged = true
	_word_left = WORD_TICKS
	hud.show_words(word)
	if good:
		feel.play(GameFeel.Tier.MEDIUM, camera.project(_local(game.sim.position)), 1, {"direction": Vector2.UP})


func _go_on() -> void:
	tries += 1
	if _goal or tries >= TRIES:
		tries = 0
		ball_index += 1
		if ball_index >= BALLS.size():
			finish()
			return
	_set_up()


## The card, after the last ball or at Bỏ qua.
func finish() -> void:
	if page != Page.LIVE:
		return
	page = Page.RESULT
	_coach.hide()
	_pause.hide()
	_skip.hide()
	_show_arrow(true)
	hud.clear_point()
	drilled.emit()
	_card.set_touch_enabled(touch_enabled)
	_card.open_done(DONE if ball_index >= BALLS.size() else "Tập 5 quả", DONE_LINE)


func pause() -> void:
	super()
	_skip.visible = page == Page.LIVE


func resume() -> void:
	super()
	_skip.visible = page == Page.LIVE


func _refresh() -> void:
	hud.show_count(COUNT_FORMAT % [mini(ball_index, BALLS.size() - 1) + 1, BALLS.size()])


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and page == Page.LIVE and event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		finish()
	elif is_visible_in_tree() and page == Page.RESULT and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		leave_requested.emit()
	else:
		super(event)


func apply_safe_area(insets: Dictionary) -> void:
	super(insets)
	_place_skip()


## Bỏ qua stands under Dừng.
func _place_skip() -> void:
	if not _skip.is_inside_tree():
		return
	TouchUi.apply_min_height(_skip, touch_enabled, 50.0)
	_skip.size = Vector2(64.0, 0.0)
	_skip.size = _skip.get_combined_minimum_size().max(Vector2(64.0, 26.0))
	_skip.position = Vector2(_pause.position.x + _pause.size.x - _skip.size.x, _pause.position.y + _pause.size.y + 6.0)
