class_name ShootoutScreen
extends Control
## 07 · Ném bóng (G6, Figma 17:38, half scale), first person like Basketball FRVR: the ball sits at the bottom centre
## and the ShotCamera looks past it at the hoop of the court behind Tòa C. Arcade is a 60-second round whose clock
## starts on the first throw, and the camera glides to the next spot after every shot; Luyện tập has no clock and the
## arrows (or ←/→) change the spot. Press anywhere and swipe towards the hoop: the swipe's length is the power (the
## ring round the ball), its angle off the hoop turns the throw, and dots show part of the flight (all of it in Luyện
## tập). A swipe near the hoop's direction throws straight, and a steady hold ignores the jitter of lifting the finger
## (ShotCamera, ShotSolver.settled_swipe). While aiming, a landing ring marks where the throw meets the rim's height (in
## Luyện tập, and for the first throws of an Arcade round). Release to throw; a right click, Esc, a short swipe or a
## finger let go within TOUCH_CANCEL_PIXELS of its press cancels, and so does a touch the system takes away, changing
## the spot, and leaving the window or the tab (which also
## pauses: a ball in the air waits and is counted once). Every shot ends with feedback (ShotFx, the rim and the net): a make slows the ball for a moment, its "+N"
## flies into the score and a phone buzzes (the net first, its words and the crowd's cheer a moment later); a miss says
## what to fix with a low "ồ" from the crowd, and the ring keeps a tick at that throw's power. When the clock runs out
## the horn sounds and the shared end plays with "HẾT GIỜ!" (GameFeel.finish; a win's when the round beats the best score
## so far) before the result, so the end of the round is seen and heard, not only a screen that changes.
## Cú ném hôm nay (PX-37): start_daily() plays the day's set of DailyShot params, one throw from each spot, no clock.
## Esc or the pause button opens the minigame's own pause. Rules and flight come from the headless core
## (ShootoutRules, BallSim, ShotSolver); the signals drive the sounds (VersusAudio with the versus match's set). Every
## Arcade throw is kept (clock, spot, power, angle: ShootoutRules.throws) and graded at the step that decides it, so the
## server's replay of the round (ShootoutRules.replay, SEC-H2) ends each throw the same way.

signal shot_released
signal shot_resolved(grade: ShootoutRules.Grade, result: Dictionary)
signal rim_hit
signal board_hit
## The Arcade round ended (never in Luyện tập).
signal round_finished(summary: Dictionary)
signal replay_requested
signal arcade_requested
signal leave_requested

## Brief hold after a buzzer-beater resolves so the player sees the ball splash and "Sát giờ!" before the round's end.
const BUZZER_HOLD_SECONDS := 0.55
const TIME_UP_WORD := "HẾT GIỜ!"
const DAILY_END_WORD := "XONG ĐỀ!"
## The crowd's "ồ" after a miss, quieter than the net of a make.
const MISS_DB := -6.0
## Final tail of the camera glide during which a press snaps to the spot and starts aiming at once (the server's replay
## of the throws allows for it).
const EARLY_AIM_TAIL := ShootoutRules.GLIDE_AIM_TAIL
## A make plays the ball at SLOW_SCALE speed for SLOW_SECONDS (real time) as it drops through; the clock runs on.
const SLOW_SECONDS := 0.15
const SLOW_SCALE := 0.35
## How long the ball of a shot shows after the next one came, and where the moving hoop's words show (between
## the hoop's own words and the ball).
const OLD_BALL_SECONDS := 0.7
const STAGE_WORD_AT := Vector2(320, 212)
const STAGE_DB := -8.0
## Phone vibration (milliseconds, touch only) on release and on a make (longer on Hoàn hảo).
const BUZZ_RELEASE := 15
const BUZZ_MAKE := 40
const BUZZ_PERFECT := 70
## Swipe samples kept while aiming (the last fraction of a second is enough for settled_swipe).
const MAX_SAMPLES := 32
## A finger let go this close to where it pressed cancels the aim (about a fingertip; a throw this weak never
## reaches the hoop).
const TOUCH_CANCEL_PIXELS := 24.0
## The player left the window or the tab. A browser only reports the window's own.
const LEFT_NOTICES: Array[int] = [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED,
		NOTIFICATION_WM_WINDOW_FOCUS_OUT]

@export var params: ShootoutParams = preload("res://data/minigames/basketball/shootout.tres")
## The court's sounds (the versus match's set, PD-060): the release, the rim, the board, the net, "ồ" for a miss and
## the horn when the round ends.
@export var sounds: VersusSounds = preload("res://data/minigames/basketball/versus_sounds.tres")

var rules: ShootoutRules
var audio: VersusAudio
## The shared end of a round, under the HUD, and what lets the phone vibrate.
var feel: GameFeel
var ball: BallSim
var camera: ShotCamera
var practice: bool = false
var aiming: bool = false
## Screen pixels from the press point to the pointer while aiming.
var swipe := Vector2.ZERO
var paused: bool = false
var settings: LocalSettings
var _press_at := Vector2.ZERO
## Pointer id currently aiming (-1: none, -2: mouse, >= 0: touch finger index).
var _aim_finger: int = -1
## A pointer pressed before the next ball came (-1: none), where it pressed and where it is now: held on, it aims as soon
## as the ball can be thrown, so an early press is not lost.
var _early_finger: int = -1
var _early_press := Vector2.ZERO
var _early_at := Vector2.ZERO
## Where the ball is held (court units); the camera stands behind it.
var _at := Vector3.ZERO
var _counted: bool = false
## Seconds until the next ball (negative: none pending).
var _next_in: float = -1.0
var _move_from := Vector3.ZERO
var _move_to := Vector3.ZERO
var _move_left: float = 0.0
var _was_in_sweet_spot: bool = false
var _buzzer_resolving: bool = false
var _buzzer_finish_in: float = -1.0
## The round's end is playing; its result comes when it is over.
var _ending: bool = false
var _best: int = -1
## (swipe.x, swipe.y, seconds) while aiming, oldest first (ShotSolver.settled_swipe).
var _samples := PackedVector3Array()
var _clock: float = 0.0
## Where the last throw was aimed on the rim's plane, and from where (the coaching word after a miss).
var _throw_from := Vector3.ZERO
var _throw_target := Vector3.ZERO
## Where the hoop was when the last throw came down to it.
var _throw_hoop_x: float = 0.0
## Seconds on the round clock, for the hoop's place: the ball's own while it flies, and running on past 0:00.
var _hoop_clock: float = 0.0
var _hoop_stage: int = 0
## Seconds the ball of the last shot still shows, falling and bouncing, after the next one came to the hands.
var _old_left: float = 0.0
var _slow_left: float = 0.0
## The swipe held now was once long enough to throw (a tap never was: it brings the hint back).
var _swiped: bool = false
## Seconds until the crowd cheers a hot streak or a buzzer-beater (negative: none waits).
var _cheer_in: float = -1.0

@onready var _stage: Control = %Stage
@onready var _court: CourtView = %CourtView
@onready var _hoop: CourtView = %HoopView
@onready var _ball_view: BallView = %BallView
@onready var _old_view: BallView = %OldBallView
@onready var _fx: ShotFx = %ShotFx
@onready var _hint: AimHint = %AimHint
@onready var _hud: ShootoutHud = %Hud
@onready var _pause: ShootoutPause = %Pause


func _ready() -> void:
	PixelSurface.attach(_stage)
	rules = ShootoutRules.new(params)
	audio = VersusAudio.new()
	add_child(audio)
	audio.setup(sounds, 7)
	feel = GameFeel.new()
	feel.name = "Feel"
	add_child(feel)
	move_child(feel, _hud.get_index())
	feel.hud_bottom = VersusHudBase.BANNER_TOP
	# Under the clock on the backboard.
	feel.word_height = 0.56
	shot_released.connect(audio.play.bind(&"dash"))
	rim_hit.connect(audio.play.bind(&"rim"))
	board_hit.connect(audio.play.bind(&"board"))
	shot_resolved.connect(_on_shot_sound)
	ball = BallSim.new(params)
	camera = ShotCamera.new(params)
	rules.finished.connect(_on_finished)
	for part: CourtView in [_court, _hoop]:
		part.params = params
		part.camera = camera
	for view: BallView in [_ball_view, _old_view]:
		view.params = params
		view.camera = camera
		view.ball = ball
		view.court = _hoop
	_old_view.hide()
	_hud.pause_pressed.connect(func() -> void:
		if paused:
			resume()
		else:
			pause())
	_hud.spot_step.connect(_step_spot)
	_hud.arcade_pressed.connect(arcade_requested.emit)
	_fx.points_landed.connect(_hud.flash_points)
	_pause.resume_requested.connect(resume)
	_pause.replay_requested.connect(replay_requested.emit)
	_pause.arcade_requested.connect(arcade_requested.emit)
	_pause.leave_requested.connect(leave_requested.emit)
	_hud.setup(false, -1)
	_hold(params.spot_point(0))
	_hud.show_state(rules)
	_refresh_touch_ui()
	TouchInput.watch_web_cancel()


func _notification(what: int) -> void:
	if what in LEFT_NOTICES:
		if aiming:
			_cancel_aim()
		if rules != null and rules.running:
			pause()


## The player's chip on the HUD (ShootoutHud.show_player).
func show_player(look: AvatarLook, display_name: String) -> void:
	_hud.show_player(look, display_name)


## Starts an Arcade round, or Luyện tập at `spot` when `practice_mode`; `best_points` is the best Arcade score so far
## (below 0: none).
func start(best_points: int, practice_mode: bool = false, spot: int = 0) -> void:
	_start(best_points, practice_mode, spot, "")


## Starts the day's set (`params` is the day's, set before the screen entered the tree); `best_makes` is the best try so
## far (below 0: none) and `twist` what is new today.
func start_daily(best_makes: int, twist: String) -> void:
	_start(best_makes, false, 0, twist)


func _start(best_points: int, practice_mode: bool, spot: int, twist: String) -> void:
	practice = practice_mode
	rules.start(practice, not twist.is_empty())
	rules.choose_spot(spot)
	feel.stop()
	feel.follow(settings)
	_fx.reduced = feel.reduced_motion
	_ball_view.reduced = _fx.reduced
	_hud.setup(practice, best_points, twist)
	_best = best_points
	_ending = false
	_ball_view.preview_fraction = params.practice_preview_fraction if practice else params.preview_fraction
	_cancel_aim()
	paused = false
	_pause.close()
	_fx.clear()
	_next_in = -1.0
	_move_left = 0.0
	_was_in_sweet_spot = false
	_buzzer_resolving = false
	_buzzer_finish_in = -1.0
	_slow_left = 0.0
	_cheer_in = -1.0
	_ball_view.last_power = -1.0
	_hoop.aim_locked = false
	_old_left = 0.0
	_old_view.hide()
	_hoop_stage = 0
	_hold(params.spot_point(rules.spot_index))
	_move_hoop(0.0)
	_hint.show_at(ball_screen(), camera.swipe_for_rim(ball.position))
	_hud.show_state(rules)
	_refresh_touch_ui()


func ball_screen() -> Vector2:
	return _ball_view.ball_screen()


## The hoop's screen point now.
func hoop_screen() -> Vector2:
	return camera.project(Vector3(hoop_x(), 0, params.rim_z)).round()


## How far the hoop has slid to the side now.
func hoop_x() -> float:
	return params.hoop_x(_hoop_clock)


## The swipe now gives a shot (not a cancel).
func can_throw() -> bool:
	return aiming and ShotSolver.power_of(swipe, params) >= params.min_power


## A held ball that has settled at its spot can be thrown.
func ready_to_aim() -> bool:
	return not rules.buzzer_pending and _buzzer_finish_in < 0.0 and ball.phase == BallSim.Phase.HELD \
			and _move_left <= 0.0 and _next_in < 0.0


## True when a live press may start aiming (including the final tail of a camera glide, which snaps to the spot).
func _can_press_aim() -> bool:
	return not rules.buzzer_pending and _buzzer_finish_in < 0.0 and ball.phase == BallSim.Phase.HELD \
			and _move_left <= EARLY_AIM_TAIL and _next_in < 0.0


func pause() -> void:
	if paused or not rules.running:
		return
	paused = true
	_cancel_aim()
	_refresh_touch_ui()
	_pause.open(practice)


func resume() -> void:
	paused = false
	_pause.close()
	_refresh_touch_ui()


func _refresh_touch_ui() -> void:
	var touch := TouchSettings.is_enabled(settings)
	if _hud != null:
		_hud.set_touch_enabled(touch)
		_hud.set_pause_highlighted(touch and paused)
	if _pause != null:
		_pause.set_touch_enabled(touch)


## Holds the ball at `at` with the camera behind it.
func _hold(at: Vector3) -> void:
	_at = at
	ball.hold(at)
	_counted = false
	camera.look_from(at)
	_court.queue_redraw()
	_hoop.queue_redraw()


## Glides the next ball (and the camera behind it) to the current spot; the ball just thrown drops on by itself.
func _glide_to_spot() -> void:
	if ball.is_resolved():
		_old_view.follow(ball)
		_old_view.show()
		_old_left = OLD_BALL_SECONDS
		ball = BallSim.new(params)
		_ball_view.follow(ball)
		_stage.move_child(_ball_view, _fx.get_index() - 1)
	_move_from = _at
	_move_to = params.spot_point(rules.spot_index)
	if _move_to != _move_from:
		_ball_view.last_power = -1.0
		_hint.dismiss()
	_move_left = params.camera_move_seconds
	if _move_left <= 0.0 or _move_from == _move_to:
		_move_left = 0.0
		_hold(_move_to)
	else:
		_hold(_move_from)


## Luyện tập: the next (+1) or previous (-1) spot.
func _step_spot(direction: int) -> void:
	if practice and rules.running and not paused and ready_to_aim():
		_cancel_aim()
		rules.choose_spot(rules.spot_index + direction)
		_glide_to_spot()


func _process(delta: float) -> void:
	if paused:
		return
	_clock += delta
	if _cheer_in >= 0.0:
		_cheer_in -= delta
		if _cheer_in < 0.0:
			audio.play(&"cheer", -4.0)
	var ball_delta := delta
	if _slow_left > 0.0:
		_slow_left = maxf(_slow_left - delta, 0.0)
		ball_delta = delta * SLOW_SCALE
	_drop_old_ball(delta)
	if _buzzer_finish_in >= 0.0:
		_buzzer_finish_in -= delta
		ball.advance(ball_delta)
		_move_hoop(delta)
		_stage.position = _fx.shake
		_ball_view.tick(ball_delta)
		if _buzzer_finish_in < 0.0:
			_end_round()
		return
	if _ending:
		_stage.position = _fx.shake + feel.offset
		if not feel.is_frozen():
			ball.advance(ball_delta)
			_move_hoop(delta)
			_ball_view.tick(ball_delta)
		if not feel.holds_result():
			_ending = false
			round_finished.emit(rules.summary())
		return
	if not rules.running:
		return
	rules.tick(delta, ball.phase == BallSim.Phase.FLYING)
	if not rules.running:
		return
	if _move_left > 0.0:
		_move_left = maxf(_move_left - delta, 0.0)
		_hold(_move_from.lerp(_move_to, smoothstep(0.0, 1.0, 1.0 - _move_left / params.camera_move_seconds)))
	var on_rim := ball.touched_rim
	var on_board := ball.touched_board
	ball.advance(ball_delta, not _counted)
	if ball.touched_board and not on_board:
		_hoop.board_hit()
		board_hit.emit()
	if ball.touched_rim and not on_rim:
		_hoop.rim_hit()
		rim_hit.emit()
	# The wait for the next ball starts on the frame after the shot ended: a long frame must not shorten it, or the
	# server would find the next throw too soon (ShootoutRules.replay).
	if _next_in >= 0.0:
		_next_in -= delta
		if _next_in < 0.0:
			_glide_to_spot()
	if ball.is_resolved() and not _counted:
		_resolve()
	_move_hoop(delta)
	_take_early_press()
	if aiming:
		_sync_aim()
	_stage.position = _fx.shake
	_layer(_ball_view)
	_ball_view.hot = rules.streak >= 3
	_ball_view.show_target = rules.shows_landing_marker()
	_ball_view.tick(ball_delta)
	_hud.show_state(rules)


## Moves the hoop to its place now and announces the stages of the moving hoop. A flying ball meets the hoop by its own
## clock (which the server replays), so the hoop is drawn by that one until the ball is decided.
func _move_hoop(delta: float) -> void:
	if ball.phase == BallSim.Phase.FLYING:
		_hoop_clock = ball.clock
	elif rules.time_left > 0.0:
		_hoop_clock = rules.clock()
	else:
		_hoop_clock += delta
	_hoop.hoop_x = hoop_x()
	_ball_view.clock = _hoop_clock
	var stage := params.hoop_stage(_hoop_clock) if rules.time_left > 0.0 else _hoop_stage
	if stage > _hoop_stage:
		_fx.hoop_moves(stage, params.moving_bonus, STAGE_WORD_AT)
		audio.play(&"whistle", STAGE_DB)
	_hoop_stage = stage


## The ball of the last shot falls through the net or bounces on for a moment, then goes.
func _drop_old_ball(delta: float) -> void:
	if _old_left <= 0.0:
		return
	_old_left -= delta
	_old_view.visible = _old_left > 0.0
	_old_view.ball.advance(delta)
	_old_view.tick(delta)
	_layer(_old_view)


## A ball behind the backboard is drawn before the hoop, any other after it.
func _layer(view: BallView) -> void:
	var behind := view.ball.position.y < params.board_y
	if behind != (view.get_index() < _hoop.get_index()):
		_stage.move_child(view, _hoop.get_index())


func _resolve() -> void:
	_counted = true
	var was_buzzer := rules.is_last_ball()
	var grade := ShootoutRules.grade(ball, params)
	_buzzer_resolving = was_buzzer
	var result := rules.record_result(grade)
	_buzzer_resolving = false
	var coach := ""
	if not ShootoutRules.is_make(grade):
		coach = ShootoutRules.coach_word(ShotSolver.aim_error(_throw_from, _throw_target, _throw_hoop_x), params)
		var fix := rules.repeat_fix(coach)
		if not fix.is_empty() and rules.running:
			coach = ""
			_hint.show_line(camera.project(_at), fix)
	var points_to := _fx.get_global_transform().affine_inverse() * _hud.score_anchor()
	var scored := not practice and not rules.daily
	if scored and int(result.get("gained", 0)) > 0:
		_hud.hold_points(int(result.gained))
	_fx.play(grade, result, hoop_screen(), scored, coach, points_to)
	if ShootoutRules.is_make(grade):
		_hoop.swish(grade == ShootoutRules.Grade.PERFECT or bool(result.get("buzzer", false)))
		# No slow motion under a moving hoop: the ball would lag behind it.
		_slow_left = 0.0 if _fx.reduced or _hoop_stage > 0 else SLOW_SECONDS
		feel.vibrate(BUZZ_PERFECT if grade == ShootoutRules.Grade.PERFECT else BUZZ_MAKE)
	if was_buzzer:
		audio.play(&"buzzer")
		_buzzer_finish_in = BUZZER_HOLD_SECONDS
	else:
		_next_in = params.next_ball_delay
	shot_resolved.emit(grade, result)


## The net for a make (rising pitch with streak; two bell notes for a perfect one), "ồ" for a miss, plus cheer on hot
## milestones, after the net.
func _on_shot_sound(grade: ShootoutRules.Grade, result: Dictionary) -> void:
	var streak := int(result.get("streak", 0))
	var pitch := clampf(1.0 + 0.055 * float(maxi(streak - 1, 0)), 1.0, 1.45)
	match grade:
		ShootoutRules.Grade.PERFECT:
			audio.play(&"perfect", 0.0, pitch)
		ShootoutRules.Grade.BANK, ShootoutRules.Grade.SWISH, ShootoutRules.Grade.RIM_IN:
			audio.play(&"swish", 0.0, pitch)
		ShootoutRules.Grade.RIM_OUT, ShootoutRules.Grade.MISS:
			audio.play(&"ooh", MISS_DB)
	if bool(result.get("buzzer", false)) or streak in ShotFx.HOT_STREAKS:
		_cheer_in = ShotFx.HOT_DELAY


func _gui_input(event: InputEvent) -> void:
	if paused or not rules.running or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.canceled:
			_cancel_touch(touch.index)
		elif touch.pressed:
			_press(touch.index, touch.position)
		elif touch.index == _early_finger:
			_early_finger = -1
		elif not touch.pressed and aiming and touch.index == _aim_finger:
			_aim_finger = -1
			if touch.position.distance_to(_press_at) <= TOUCH_CANCEL_PIXELS:
				_drop_aim()
			else:
				_end_aim(touch.position)
			accept_event()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if aiming and drag.index == _aim_finger:
			_update_aim(drag.position)
			accept_event()
		elif drag.index == _early_finger:
			_early_at = drag.position
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.canceled:
			_cancel_touch(-2)
		elif button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
			_press(-2, button.position)
		elif not button.pressed and button.button_index == MOUSE_BUTTON_LEFT and _early_finger == -2:
			_early_finger = -1
		elif not button.pressed and button.button_index == MOUSE_BUTTON_LEFT and aiming and _aim_finger == -2:
			_aim_finger = -1
			_end_aim(button.position)
			accept_event()
		elif button.pressed and button.button_index == MOUSE_BUTTON_RIGHT and (aiming or _early_finger == -2):
			_cancel_aim()
			accept_event()
	elif event is InputEventMouseMotion and aiming and _aim_finger == -2:
		_update_aim((event as InputEventMouseMotion).position)
		accept_event()
	elif event is InputEventMouseMotion and _early_finger == -2:
		_early_at = (event as InputEventMouseMotion).position
	_sync_aim()


## Pointer `index` (as _aim_finger) pressed at `pos`: it aims, or waits for the next ball while it is held.
func _press(index: int, pos: Vector2) -> void:
	if _aim_finger != -1 or _early_finger != -1:
		return
	if _begin_aim(pos):
		_aim_finger = index
	else:
		_early_finger = index
		_early_press = pos
		_early_at = pos
	accept_event()


## The ball came to a pointer that already pressed: it aims from where it pressed.
func _take_early_press() -> void:
	if _early_finger == -1 or not _begin_aim(_early_press):
		return
	_aim_finger = _early_finger
	_early_finger = -1
	_update_aim(_early_at)


## Drops the aim and frees the pointer that held it: its release throws nothing and the next press aims again.
func _cancel_aim() -> void:
	aiming = false
	_aim_finger = -1
	_early_finger = -1
	swipe = Vector2.ZERO
	_samples.clear()
	_sync_aim()


## The system took pointer `index` (as _aim_finger) away: only the aiming one cancels the aim. On the Web the
## browser's touchcancel arrives here too (TouchInput.watch_web_cancel), ahead of the plain release Godot reports.
func _cancel_touch(index: int) -> void:
	if (aiming and index == _aim_finger) or (index == _early_finger and index != -1):
		_cancel_aim()


func _begin_aim(pos: Vector2) -> bool:
	if not _can_press_aim():
		return false
	if _move_left > 0.0:
		_move_left = 0.0
		_hold(_move_to)
	aiming = true
	_press_at = pos
	swipe = Vector2.ZERO
	_samples.clear()
	_sample()
	_was_in_sweet_spot = false
	_swiped = false
	_hint.pressed()
	_fx.clear_praise()
	_hud.arcade_button().release_focus()
	return true


func _update_aim(pos: Vector2) -> void:
	swipe = pos - _press_at
	_swiped = _swiped or can_throw()
	_sample()


func _end_aim(pos: Vector2) -> void:
	swipe = pos - _press_at
	_sample()
	swipe = ShotSolver.settled_swipe(_samples, _clock, params.release_smooth_seconds, params.release_still_pixels)
	_throw()


## A finger let go back where it pressed: no throw (a phone has no right click or Esc to cancel with).
func _drop_aim() -> void:
	swipe = Vector2.ZERO
	_throw()


func _throw() -> void:
	var shoot := can_throw()
	aiming = false
	if not shoot:
		if not _swiped and _hint.line().is_empty():
			_hint.show_at(ball_screen(), camera.swipe_for_rim(ball.position), AimHint.REMIND_SECONDS)
		return
	_hint.dismiss()
	var clock := rules.clock()
	var aim := camera.swipe_to_aim(ball.position, swipe, params.hoop_x(clock))
	_throw_from = ball.position
	_throw_target = ShotSolver.landing_of(ball.position, aim.x, aim.y, params, clock)
	_throw_hoop_x = ShotSolver.landing_hoop_x(params, clock)
	_ball_view.last_power = aim.x
	ball.launch(ShotSolver.aim(ball.position, aim.x, aim.y, params, clock), clock)
	rules.record_attempt(aim.x, aim.y)
	shot_released.emit()
	feel.vibrate(BUZZ_RELEASE)


## Records the swipe now for settled_swipe().
func _sample() -> void:
	_samples.append(Vector3(swipe.x, swipe.y, _clock))
	if _samples.size() > MAX_SAMPLES:
		_samples.remove_at(0)


## Esc cancels the aim, else opens or closes the pause, before the game's pause menu sees it.
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		TouchSettings.note_touch_event(event)
		_refresh_touch_ui()
	if not is_visible_in_tree() or not rules.running or event.is_echo() or not event.is_action_pressed(&"pause"):
		return
	get_viewport().set_input_as_handled()
	if aiming or _early_finger != -1:
		_cancel_aim()
	elif paused:
		resume()
	else:
		pause()


## Luyện tập: ← and → change the spot; ↑ or Tab (D-pad up) goes to "Thử Arcade 60 giây" once it shows, never while aiming.
func _unhandled_input(event: InputEvent) -> void:
	if not practice or not is_visible_in_tree() or event.is_echo():
		return
	if event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_right"):
		get_viewport().set_input_as_handled()
		_step_spot(1 if event.is_action_pressed(&"ui_right") else -1)
	elif (event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_focus_next")) and not aiming and not paused \
			and _hud.arcade_button().is_visible_in_tree():
		get_viewport().set_input_as_handled()
		_hud.arcade_button().grab_focus()


func _on_finished() -> void:
	_cancel_aim()
	_hint.dismiss()
	_hud.show_state(rules)
	if _buzzer_resolving:
		return
	# Time is up with the ball in hand: the horn and the round's end.
	audio.play(&"buzzer")
	_end_round()


## The shared end: nobody lost, so its word is the clock's; the best score so far beaten gets a win's jingle and confetti.
func _end_round() -> void:
	_ending = true
	var best := rules.makes > 0 and (rules.makes if rules.daily else rules.points) > _best
	feel.finish(GameFeel.Outcome.WIN if best else GameFeel.Outcome.EVEN,
			{"word": DAILY_END_WORD if rules.daily else TIME_UP_WORD})


func _sync_aim() -> void:
	var in_sweet := false
	if can_throw() and rules.shows_landing_marker():
		var aim := camera.swipe_to_aim(ball.position, swipe, hoop_x())
		in_sweet = ShotSolver.is_in_sweet_spot(ball.position, aim.x, aim.y, params, _hoop_clock)
	if in_sweet and not _was_in_sweet_spot:
		audio.play(&"ding", -4.0)
	_was_in_sweet_spot = in_sweet
	_hoop.aim_locked = in_sweet
	_ball_view.aiming = aiming
	_ball_view.swipe = swipe
	_ball_view.queue_redraw()
