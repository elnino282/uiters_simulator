class_name VersusScreen
extends Control
## 16 · HUD thi đấu PC v2 (G8R, PD-059; Figma 112:173, half scale): one side-view 1v1 versus match. It owns the
## MatchSim and steps it once per physics frame (60 Hz) with one Intent per seat: the player's keys (LocalInput: A/D,
## W jump, J throw, K steal, Shift dash, I super) and a computer player on the other seat (AIInput). Offline the
## pause stops the match. It reports through signals; VersusWiring listens.
## The picture (art v02, VersusArt): the whole court on one fixed screen, a point (x, z) of the match at
## (x, floor_y − z). Back to front: the court and the hoops' back halves (SideCourt BACK), the floor shadows, the
## athletes (AthleteView, sorted by x), the ball, the hoops' front halves with their nets (SideCourt FRONT), the
## effects (SideFx), then the HUD (VersusHud). The player's athlete wears the player's AvatarLook (`my_look`, given by
## VersusWiring); online, another person wears the look the server sent for the seat (VersusArt.look_of); the
## computer gets a look of its own from its seat and name.
## Feel (VersusFeel, versus_feel.tres), all view-only: the court shakes on a dunk and a block, the drawing stands still
## for a few frames (hitstop) on a block and a super shot's release, the net swishes after a basket, dust flies when
## someone lands or dashes, words pop up over the court. The simulation and the netcode never wait for any of it.
## Sound and big moments (G8S S1, PD-060; VersusAudio, versus_sounds.tres): the crowd and the music loop under the
## match (the crowd louder when it is tense), every hit of the ball, the dribble in time with the drawn bounce, a
## bell when the player's meter enters its green window, the countdown beeps, the whistle, the buzzer. A release in
## the green says HOÀN HẢO! and makes the meter glow; a dunk that goes down holds the drawing; a basket flashes the
## scorer's number; one after the clock ran out says SÁT GIỜ!. Offline, a shot that would tie or win in the last
## moment is shown slower (the screen steps the match less often; the match itself is the same).
## The end (PX-43): the shared sequence (GameFeel.finish, `ending`) over "Hết giờ!", then the result.
## Online (G9, start_online): the server runs the match and this screen only shows a MatchClient's view of it: the
## player's keys go to the client, which predicts the player's athlete and shows the others and the ball 100 ms
## behind; someone who watches has no seat and no keys. The pause does not stop an online match; the key hints give
## way to the room chat and the chip shows the delay.
## Học chơi (G8T-5, PD-065; start_tutorial): VersusTutorial runs its lessons on this screen. It stages each drill, sets
## the seats' input sources and listens to `stepped`; the clock says Học chơi and Esc is the lesson's own.

## The match ended: {winner, my_team, score, mode, difficulty, seconds, stats, rated}.
signal match_finished(summary: Dictionary)
signal leave_requested
## Cài đặt in the pause: the wiring passes it on and the shell opens the page over the match (MENU-02).
signal settings_requested
## Offline, after every step of the match (the lessons judge it).
signal stepped

const PARAMS: MatchParams = preload("res://data/minigames/basketball/match.tres")
const FEEL: VersusFeel = preload("res://data/minigames/basketball/versus_feel.tres")
const SOUNDS: VersusSounds = preload("res://data/minigames/basketball/versus_sounds.tres")
const PAUSE_SCENE := "res://scenes/minigames/basketball/versus_pause.tscn"
const HOW_TO_SCENE := "res://scenes/minigames/basketball/versus_how_to.tscn"
const CLOCK_FORMAT := VersusHud.CLOCK_FORMAT
const YOU := "Bạn"
## Fictional students on the other seat.
const NPC_NAMES: PackedStringArray = ["Gia Huy", "Minh Anh", "Lan Chi", "Quốc Bảo"]
## Ticks the finished match stays on screen before the result: the end's sequence (GameFeel.hold_frames()).
const END_TICKS := 84
## Pixels kept between two name tags that would touch.
const TAG_SPACING := 2.0
## The player went to another window, tab or app.
const LEFT_NOTICES: Array[int] = [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED,
		NOTIFICATION_WM_WINDOW_FOCUS_OUT]

var sim: MatchSim
var mode: StringName = &"npc_1v1"
var difficulty: StringName = &"normal"
## The seat the player controls (-1: watching).
var my_seat: int = 0
## The player's look (VersusWiring sets it before start), or null for a look from the seat.
var my_look: AvatarLook
var paused: bool = false
## A Học chơi screen (start_tutorial): no Esc pause of its own.
var tutorial: bool = false
## The Intents of the last step, one per seat.
var last_intents: Array[Intent] = []
var art := VersusArt.new()
## Each team's look as the court and the scoreboard show it ([red, green]), for the result's faces.
var team_looks: Array[AvatarLook] = [null, null]
var feel: VersusFeel = FEEL
## One input source per seat: LocalInput or AIInput.
var inputs: Array = []
## Both teams' statistics for the result, as far as this screen saw the match.
var stats := MatchStats.new()
## The online match's client, or null offline.
var online: MatchClient
## The online match is gone (show_gone): only its card is left.
var gone: bool = false
var views: Array[AthleteView] = []
var _tags := Node2D.new()
## View ticks the court's drawing still stands still (hitstop), and the shake still running.
var hitstop_left: int = 0
var shake_left: int = 0
var _shake_ticks: int = 1
var _shake_amplitude: float = 0.0
var _shake_rng := RandomNumberGenerator.new()
var _local := LocalInput.new()
## Ticks until the finished match is reported (-1: still playing, 0: reported).
var _end_ticks: int = -1
## The shared end of a match, under the HUD; _ended once it began.
var ending: GameFeel
var _ended: bool = false
## The seat whose super shot is winding up (its next shot is the release), or -1.
var _super_seat: int = -1
## Per seat: the feet's height and the action on the last drawn tick (dust on landing and dashing).
var _last_z: PackedFloat32Array = PackedFloat32Array()
var _last_action: PackedInt32Array = PackedInt32Array()
var _pause: Control
var _how_to: Control
var audio := VersusAudio.new()
var settings: LocalSettings
## The hints of a first match (MatchEntry.coach), null without; they lie where the key strip is.
var coach: MatchCoach
## Set false by VersusTutorial during the demo so the playing buttons hide while watching the bot (Pause stays).
var touch_allowed: bool = true
## Physics frames since the start (the slow motion steps the match on every slowmo_every-th one).
var _frame: int = 0
## For the sounds: the countdown digit last shown, whether the player's meter was in its green window, and per seat
## the drawn dribble's phase on the last frame.
var _last_countdown: String = ""
var _was_green: bool = false
var _last_dribble: PackedFloat32Array = PackedFloat32Array()
## The last overtime whose start was whistled.
var _whistled_overtime: int = 0

@onready var world: Node2D = %World
@onready var court_back: SideCourt = %CourtBack
@onready var court_front: SideCourt = %CourtFront
@onready var shadows: SideShadows = %Shadows
@onready var athletes: Node2D = %Athletes
@onready var ball_view: VersusBall = %Ball
@onready var fx: SideFx = %Fx
@onready var hud: VersusHud = %Hud
@onready var _touch_hud: VersusTouchHud = %TouchHud


func _ready() -> void:
	PixelSurface.attach(world)
	_tags.name = "AthleteTags"
	add_child(_tags)
	move_child(_tags, world.get_index() + 1)
	_tags.draw.connect(_draw_tags)
	for scene: Array in [[PAUSE_SCENE, &"_pause"], [HOW_TO_SCENE, &"_how_to"]]:
		if ResourceLoader.exists(scene[0]):
			var node := (load(scene[0]) as PackedScene).instantiate() as Control
			node.hide()
			add_child(node)
			set(scene[1], node)
	if _pause != null:
		_pause.connect(&"resume_requested", resume)
		_pause.connect(&"leave_requested", leave_requested.emit)
		_pause.connect(&"how_to_requested", _open_how_to)
		_pause.connect(&"settings_requested", settings_requested.emit)
	if _how_to != null:
		_how_to.connect(&"back_requested", _close_how_to)
	for node: Node in [court_back, court_front, shadows, ball_view, fx]:
		node.call(&"setup", art, feel)
	ending = GameFeel.new()
	ending.name = "Ending"
	add_child(ending)
	move_child(ending, hud.get_index())
	ending.hud_bottom = VersusHudBase.BANNER_TOP
	_touch_hud.interrupted.connect(_interrupt)
	add_child(audio)
	audio.setup(SOUNDS, 0)


## Starts a match against the computer: `match_mode` is "npc_1v1", `level` an AIParams level.
func start(match_mode: StringName, level: StringName, rng_seed: int) -> void:
	mode = match_mode
	difficulty = level
	var level_params: AIParams = load("res://data/minigames/basketball/ai_%s.tres" % level)
	sim = MatchSim.new(PARAMS, 1, rng_seed)
	sim.event.connect(_on_event)
	inputs.clear()
	for seat in 2:
		inputs.append(_local if seat == my_seat else AIInput.new(level_params, seat, rng_seed * 100 + seat))
	_shake_rng.seed = rng_seed
	_build()
	audio.start_loops()
	_refresh()


## Starts the match of the Học chơi lessons: the player on seat 0 with the keys, seat 1 standing until VersusTutorial
## gives it an input source; VersusTutorial stages each drill (MatchSim.stage_drill).
func start_tutorial(rng_seed: int) -> void:
	tutorial = true
	mode = &"tutorial"
	my_seat = 0
	sim = MatchSim.new(PARAMS, 1, rng_seed)
	sim.event.connect(_on_event)
	inputs = [_local]
	_shake_rng.seed = rng_seed
	_build()
	hud.practice_label = VersusHud.PRACTICE
	audio.start_loops()
	_refresh()


## The player's keys (LocalInput).
func player_input() -> LocalInput:
	return _local


## Shows the online match of `client`; `names` are the seats' display names and `looks` their avatar_json ("" for the
## computer). The player sits on the client's seat (-1: only watching).
func start_online(client: MatchClient, match_mode: StringName, names: PackedStringArray,
		looks: PackedStringArray = PackedStringArray()) -> void:
	online = client
	mode = match_mode
	difficulty = &""
	my_seat = client.my_seat
	sim = client.sim
	client.event.connect(_on_event)
	inputs.clear()
	_build(names, looks)
	(%Hints as Control).hide()
	audio.start_loops()
	_refresh()


func is_online() -> bool:
	return online != null


func is_over() -> bool:
	return sim != null and sim.rules.is_over()


func pause() -> void:
	if paused or sim == null or is_over():
		return
	paused = true
	_local.enabled = false
	_local.interrupt()
	if not is_online():
		audio.set_paused(true)
	if _pause != null and not tutorial:
		_pause.call(&"open", is_online())
	_refresh_touch_hud()


func resume() -> void:
	if not paused:
		return
	paused = false
	_local.enabled = true
	audio.set_paused(false)
	if _pause != null:
		_pause.call(&"close")
	if _how_to != null:
		_how_to.hide()
	_refresh_touch_hud()


## The online match ended while the player was disconnected: the card that says so, with Về sân (P0 05).
func show_gone() -> void:
	gone = true
	paused = true
	_local.enabled = false
	if _how_to != null:
		_how_to.hide()
	if _pause != null:
		_pause.call(&"open_ended")
	audio.set_paused(true)
	_refresh_touch_hud()


## The court's drawing stands still for `ticks` view ticks (the match goes on).
func hitstop(ticks: int) -> void:
	if hud.reduced_motion:
		return
	hitstop_left = maxi(hitstop_left, ticks)


## The court (not the HUD) shakes `amplitude` pixels, fading over `ticks`.
func shake(amplitude: float, ticks: int) -> void:
	if hud.reduced_motion:
		return
	_shake_amplitude = amplitude
	_shake_ticks = maxi(ticks, 1)
	shake_left = _shake_ticks


func _physics_process(_delta: float) -> void:
	if sim == null:
		return
	if gone:
		return
	if is_online():
		# The server decides everything, also when the match is over; the pause only takes the keys away.
		_local.enabled = not paused and not get_viewport().gui_get_focus_owner() is LineEdit
		online.advance(_local.intent(sim) if my_seat >= 0 and not is_over() else null)
		_watch_end()
		_refresh()
		return
	if paused:
		return
	if is_over():
		_watch_end()
		if _end_ticks > 0:
			_end_ticks -= 1
			if _end_ticks == 0 or not ending.holds_result():
				_end_ticks = 0
				match_finished.emit(_summary())
		_refresh()
		return
	_frame += 1
	if not slow_motion() or _frame % feel.slowmo_every == 0:
		var intents: Array[Intent] = []
		for source: Variant in inputs:
			intents.append(source.intent(sim))
		sim.step(intents)
		last_intents = intents
		stepped.emit()
	else:
		_local.latch()
	_refresh()


## Plays the shared end once the match is over: close when an overtime or one point decided it. One that somebody left
## stopped with time on the clock.
func _watch_end() -> void:
	if _ended or not is_over():
		return
	_ended = true
	var rules := sim.rules
	var close := rules.ticks_left <= 0 and (rules.overtime > 0 or absi(rules.score[0] - rules.score[1]) == 1)
	var outcome := GameFeel.Outcome.EVEN
	var options := {"skippable": not paused}
	if rules.winner < 0:
		options["word"] = GameFeel.DRAW_WORD
	else:
		if my_seat >= 0:
			outcome = GameFeel.Outcome.WIN if rules.winner == sim.team_of(my_seat) else GameFeel.Outcome.LOSS
		options["line"] = GameFeel.CLOSE_LINE if close else ""
	hitstop(ending.finish(outcome, options))


## Offline only: a shot that would tie or win is in the air in the match's last moment, so it is shown slower.
func slow_motion() -> bool:
	if is_online() or hud.reduced_motion or feel.slowmo_every <= 1 or sim.ball_mode != MatchSim.BallMode.SHOT or sim.shooter < 0:
		return false
	if sim.ball.phase != BallSim.Phase.FLYING or sim.rules.ticks_left > feel.slowmo_clock_ticks:
		return false
	var team := sim.team_of(sim.shooter)
	var behind := sim.rules.score[1 - team] - sim.rules.score[team]
	return behind >= 0 and behind <= sim.shot_points


## The player left the window or the tab: no key counts as let go. Offline the match waits (a lesson pauses itself).
func _notification(what: int) -> void:
	if what in LEFT_NOTICES and sim != null and is_visible_in_tree():
		_interrupt()
		if not is_online() and not tutorial:
			pause()


func _interrupt() -> void:
	_local.interrupt()
	_touch_hud.release_all()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		TouchSettings.note_touch_event(event)
		_refresh_touch_hud()
	if tutorial or not is_visible_in_tree() or sim == null or event.is_echo() or not event.is_action_pressed(&"pause"):
		return
	if _how_to != null and _how_to.visible:
		return  # the controls page takes Esc itself
	get_viewport().set_input_as_handled()
	if gone:
		leave_requested.emit()
	elif paused:
		resume()
	else:
		pause()


func _build(names: PackedStringArray = PackedStringArray(), seat_looks: PackedStringArray = PackedStringArray()) -> void:
	for child in athletes.get_children():
		athletes.remove_child(child)
		child.queue_free()
	views.clear()
	var looks: Array[AvatarLook] = [null, null]
	var npc := 0
	for athlete in sim.athletes:
		var view := AthleteView.new()
		view.is_local = athlete.seat == my_seat
		if view.is_local:
			view.display_name = YOU
		elif athlete.seat < names.size() and not names[athlete.seat].is_empty():
			view.display_name = names[athlete.seat]
		else:
			view.display_name = NPC_NAMES[npc % NPC_NAMES.size()]
			npc += 1
		var json: String = seat_looks[athlete.seat] if athlete.seat < seat_looks.size() else ""
		var look := my_look if view.is_local and my_look != null else VersusArt.look_of(json, "%d:%s" % [athlete.seat, view.display_name])
		athletes.add_child(view)
		view.setup(athlete, art, feel, look)
		view.stamina_max = sim.params.stamina_max
		view.dash_cost = sim.params.dash_cost
		views.append(view)
		looks[athlete.team] = look
	_last_z.resize(views.size())
	_last_action.resize(views.size())
	_last_dribble.resize(views.size())
	_last_dribble.fill(-1.0)
	for i in views.size():
		_last_z[i] = sim.athletes[i].z
		_last_action[i] = sim.athletes[i].action
	team_looks = looks
	# Cài đặt: no shake, no held drawing, no slow motion and still words (the same key as head football's).
	ending.follow(settings)
	hud.reduced_motion = ending.reduced_motion
	hud.setup(art, feel, PARAMS, looks)


func _draw_tags() -> void:
	for view in views:
		view.draw_tag(_tags)


## Moves everything on screen to the match's state: the court only when no hitstop holds it, the HUD always.
func _refresh() -> void:
	if hitstop_left > 0:
		hitstop_left -= 1
	else:
		_refresh_court()
	var offset := Vector2.ZERO
	if shake_left > 0:
		var strength := _shake_amplitude * float(shake_left) / _shake_ticks
		offset = Vector2(_shake_rng.randf_range(-1.0, 1.0), _shake_rng.randf_range(-1.0, 1.0)) * strength
		shake_left -= 1
	world.position = (offset + ending.offset).round()
	_tags.position = world.position
	_tags.queue_redraw()
	var meter_head: Variant = null
	if my_seat >= 0 and my_seat < views.size():
		var tag := views[my_seat].tag_rect()
		meter_head = Vector2(tag.get_center().x, tag.position.y) + world.position
	hud.show_match(sim, my_seat, meter_head, _chip())
	hud.advance()
	_hud_sounds()
	var lead := absi(sim.rules.score[0] - sim.rules.score[1])
	audio.tense = sim.rules.ticks_left <= SOUNDS.tense_seconds * 60 or (lead <= SOUNDS.tense_margin and sim.tick > PARAMS.inbound_ticks)
	audio.advance()
	_refresh_touch_hud()


## What the connection's chip says: the delay, or that nothing comes through.
func _chip() -> String:
	if not is_online():
		return ""
	if online.is_stalled() and not is_over():
		return VersusHud.STALLED
	if my_seat < 0:
		return VersusHud.WATCHING
	return VersusHud.DELAY_FORMAT % online.delay_ms() if online.delay_ms() >= 0 else VersusHud.ONLINE


func _refresh_touch_hud() -> void:
	var touch := TouchSettings.is_enabled(settings)
	if _pause is VersusPause:
		(_pause as VersusPause).set_touch_enabled(touch)
	if _touch_hud == null:
		return
	hud.touch_enabled = touch
	var active := touch and sim != null and my_seat >= 0 and not paused and not is_over() and (_how_to == null or not _how_to.visible)
	_touch_hud.set_active(active)
	_touch_hud.set_play_controls(touch_allowed)
	if active and my_seat < sim.athletes.size():
		_touch_hud.set_super_ready(sim.athletes[my_seat].energy >= sim.params.energy_max)
		_touch_hud.set_ball_possession(sim.holder == my_seat)
	(%Hints as Control).visible = not is_online() and not touch and (coach == null or not coach.visible)
	if coach != null:
		coach.set_physics_process(not paused)
	var pause_hint := hud.get_node_or_null("PauseHint") as Control
	if pause_hint != null:
		pause_hint.visible = not touch


## The countdown beeps, and the bell when the player's shot meter enters its green window (a cue for the release).
func _hud_sounds() -> void:
	var digit := hud.countdown()
	if not digit.is_empty() and digit != _last_countdown:
		audio.play(&"beep")
	_last_countdown = digit
	var green := false
	if my_seat >= 0 and hud.meter_shown():
		green = absf(sim.athletes[my_seat].action_tick - VersusHud.sweet_of(sim, my_seat)) <= VersusHud.green_of(sim, my_seat)
	if green and not _was_green:
		audio.play(&"ding")
	_was_green = green


func _refresh_court() -> void:
	court_back.advance()
	court_front.advance()
	fx.advance()
	var feet := PackedVector2Array()
	for view in views:
		var athlete := view.state
		view.pose = sim.pose_of(athlete.seat)
		view.view_ticks += 1
		view.refresh()
		feet.append(Vector2(athlete.pos.x, athlete.z))
		_dust(view)
		var phase := view.dribble_phase()
		if phase >= 0.5 and _last_dribble[athlete.seat] >= 0.0 and _last_dribble[athlete.seat] < 0.5:
			audio.play(&"dribble")
		_last_dribble[athlete.seat] = phase
	_separate_tags()
	var order := views.duplicate()
	order.sort_custom(func(a: AthleteView, b: AthleteView) -> bool: return a.state.pos.x < b.state.pos.x)
	for i in order.size():
		athletes.move_child(order[i], i)
	var radius := float(art.part("ball").get("radius", 7.5)) * feel.ball_scale
	var held := sim.holder >= 0 and sim.ball_mode == MatchSim.BallMode.HELD
	var ball := online.ball_point() if is_online() else sim.ball_world()
	var at := views[sim.holder].ball_point(radius) if held else art.to_screen(ball.x, ball.z)
	ball_view.view_ticks += 1
	ball_view.place(at, sim.ball_mode == MatchSim.BallMode.SHOT, sim.shot_super and not held)
	shadows.place(feet, Vector2(at.x, art.floor_y() - at.y), true)


## Two name tags that would touch slide apart sideways, half each.
func _separate_tags() -> void:
	for view in views:
		view.tag_shift = 0.0
	if views.size() != 2:
		return
	var pair := views.duplicate()
	pair.sort_custom(func(a: AthleteView, b: AthleteView) -> bool: return a.tag_rect().get_center().x < b.tag_rect().get_center().x)
	var left: Rect2 = pair[0].tag_rect()
	var right: Rect2 = pair[1].tag_rect()
	if not left.grow(TAG_SPACING).intersects(right):
		return
	var overlap := left.end.x + TAG_SPACING - right.position.x
	pair[0].tag_shift = -ceilf(overlap / 2.0)
	pair[1].tag_shift = overlap - ceilf(overlap / 2.0)


## Dust at the feet of an athlete who just landed or just began a dash.
func _dust(view: AthleteView) -> void:
	var athlete := view.state
	var seat := athlete.seat
	var landed := _last_z[seat] > 0.0 and athlete.z <= 0.0
	var dashed := athlete.action == AthleteState.Action.DASH and _last_action[seat] != AthleteState.Action.DASH
	if landed or dashed:
		fx.spawn(&"dust", art.to_screen(athlete.pos.x, 0.0), view.mirrored())
	if dashed:
		audio.play(&"dash")
	_last_z[seat] = athlete.z
	_last_action[seat] = athlete.action


func _on_event(tick: int, kind: StringName, a: int, b: int) -> void:
	audio.on_event(kind)
	stats.count(sim, kind, a, b)
	match kind:
		&"shot":
			if a == _super_seat:
				_super_seat = -1
				hitstop(feel.super_hitstop_ticks)
			elif b >= 100 and (a == my_seat or my_seat < 0):
				# Only the player's own (a good computer releases in the green nearly every time).
				audio.play(&"perfect")
				_call_over(a, VersusHud.WORDS[&"perfect"])
				hud.flash_meter()
		&"super":
			_super_seat = a
			_call_over(a, VersusHud.WORDS[&"super_dunk" if b == 1 else kind])
		&"score":
			var side := MatchRules.attack_side(a)
			var rim := art.to_screen(PARAMS.rim_x(side), PARAMS.ball.rim_z)
			court_front.swish(side)
			fx.spawn(&"burst", rim + Vector2(0.0, float(art.court.get("net_depth", 22)) / 2.0))
			hud.call_out(VersusHud.POINTS_FORMAT % b, rim - Vector2(0.0, feel.callout_lift))
			hud.flash_score(a)
			if not _dunking(a):
				audio.play(&"swish")
			# Online the view may stand a tick or two before the basket.
			var buzzer := sim.rules.ticks_left - maxi(tick - 1 - sim.tick, 0) <= 0
			audio.play(&"cheer", 3.0 if b == 3 or buzzer else 0.0)
			if buzzer:
				hud.call_out(VersusHud.BUZZER_BEATER, rim - Vector2(0.0, feel.callout_lift * 2.0))
		&"dunk":
			shake(feel.dunk_shake, feel.dunk_shake_ticks)
			hitstop(feel.slam_hitstop_ticks)
			if a == _super_seat:
				_super_seat = -1  # a super dunk has no shot of its own
			audio.play(&"dunk")
			_call_over(a, VersusHud.WORDS[kind])
		&"steal":
			_call_over(a, VersusHud.WORDS[kind])
		&"brick":
			audio.play(&"ooh")
			_call_over(a, VersusHud.WORDS[kind])
		&"block_score":
			_call_over(a, VersusHud.WORDS[kind])
		&"dunk_block", &"air_steal", &"charge":
			# G8T-4 counters: a dunk blocked at the rim, a ball stolen in the air, a charge into a stance.
			hitstop(feel.counter_hitstop_ticks)
			shake(feel.counter_shake, feel.counter_shake_ticks)
			audio.play(&"cheer" if kind == &"air_steal" else &"ooh")
			_call_over(a, VersusHud.WORDS[kind])
		&"bait":
			if b == my_seat:
				_call_over(b, VersusHud.WORDS[&"baited"], VersusHud.PANEL)
			else:
				_call_over(a, VersusHud.WORDS[kind])
		&"whiff":
			_call_over(a, VersusHud.WORDS[kind], VersusHud.PANEL)
		&"tired":
			if a >= 0 and a < views.size():
				views[a].tired_ticks = AthleteView.TIRED_TICKS
		&"block":
			shake(feel.block_shake, feel.block_shake_ticks)
			hitstop(feel.block_hitstop_ticks)
			_call_over(a, VersusHud.WORDS[kind])
			audio.play(&"ooh")
		&"live":
			if sim.rules.overtime == 0 and sim.tick <= PARAMS.inbound_ticks + 1:
				hud.show_banner(VersusHud.START)
				audio.play(&"whistle")
			elif sim.rules.overtime > 0 and _whistled_overtime < sim.rules.overtime:
				_whistled_overtime = sim.rules.overtime
				audio.play(&"whistle")
		&"overtime":
			hud.show_banner(VersusHud.OVERTIME_BANNER)
		&"over":
			hud.show_banner(VersusHud.TIME_UP)
			_end_ticks = END_TICKS


## Someone of `team` is in a dunk (the basket that just fell was a slam, which already made its own sound).
func _dunking(team: int) -> bool:
	for athlete in sim.athletes:
		if athlete.team == team and athlete.action == AthleteState.Action.DUNK:
			return true
	return false


## The other side's display name (the result's second column).
func opponent_name() -> String:
	for view in views:
		if not view.is_local:
			return view.display_name
	return ""


## A word pops up over the head of `seat`'s athlete.
func _call_over(seat: int, text: String, colour: Color = VersusHud.HIGHLIGHT) -> void:
	if seat < 0 or seat >= views.size():
		return
	hud.call_out(text, views[seat].head_top() + world.position - Vector2(0.0, feel.callout_lift), colour)


func _summary() -> Dictionary:
	var team := sim.team_of(my_seat)
	return {"winner": sim.rules.winner, "my_team": team, "score": [sim.rules.score[0], sim.rules.score[1]],
			"mode": String(mode), "difficulty": String(difficulty), "seconds": sim.tick / 60, "stats": stats.teams[team].duplicate(),
			"opponent_stats": stats.teams[1 - team].duplicate(), "opponent": opponent_name(), "rated": false}


func _open_how_to() -> void:
	if _how_to == null:
		return
	if _pause != null:
		_pause.call(&"close")
	if _how_to.has_method(&"set_touch_enabled"):
		_how_to.call(&"set_touch_enabled", TouchSettings.is_enabled(settings))
	_how_to.show()
	_refresh_touch_hud()


func _close_how_to() -> void:
	_how_to.hide()
	_refresh_touch_hud()
	if _pause != null:
		_pause.call(&"open", is_online())
