class_name GameFeel
extends Control
## Shared "game feel" of the minigames: one entry point, play(tier, at), with four tiers whose numbers live in
## GameFeelParams (game/data/minigames/shared/game_feel.tres), and the end of a match, finish(outcome).
## - SMALL: a short sound at a random pitch (±5%) and a few sparks; no hit-stop, no shake.
## - MEDIUM: a hit-stop of a few frames, trauma, a "+N" that rises and fades, a burst of sparks and a chime whose
##   pitch climbs a semitone for each success in a row (at most `streak_steps`; miss() starts it again).
## - BIG: a longer hit-stop (never more than MAX_HIT_STOP_FRAMES), more trauma, confetti and a win jingle, with the Music
##   bus ducked while it plays.
## - LOSS: no shake, no hit-stop: a soft sound and a short kind line.
## The end of a match (PX-43) is the same on every screen and lasts `end_seconds`, then ResultSlide.SECONDS for the
## result: a win holds the picture for BIG's hit-stop, its word lands (WIN_WORD), and with it come the shake, the confetti,
## the jingle and a short vibration; a loss is the LOSS tier; an EVEN end (a draw, a round without a rival, a watcher)
## lands its own word softly. An extra line may stand under it (CLOSE_LINE for a close match). A new key, click or tap
## skips it at once, whatever it had left. The screen shows its result once holds_result() is false; the result page that
## then takes the screen's place under the same parent slides up (ResultSlide), so neither the wirings nor the result
## scenes know of it.
## The screen shake is a trauma model: trauma 0…1 decays `trauma_decay` a second and moves `shake_target` by
## max_offset * trauma² * smooth noise (FastNoiseLite), leaning toward the hit's direction when one is given.
## The hit-stop freezes only visuals: this node's sparks, confetti and pop-ups, and whatever the screen draws while
## is_frozen() says so. It never touches Engine.time_scale, the match's step or the network: a screen keeps stepping
## its match and sending under it. With `reduced_motion` (Cài đặt, "Giảm chuyển động (mọi môn)") there is no shake
## and no hit-stop, the bursts are halved, the end's word stands still at once, nothing vibrates for it and the result
## does not slide; sounds and pop-ups stay. With `calm` (a pool shot being aimed) nothing shakes. Particles are
## CPUParticles2D nodes made once and reused (Compatibility renderer); nothing flashes. A view only: the screen tells it
## what happened and it never decides whether something succeeded.

enum Tier { SMALL, MEDIUM, BIG, LOSS }
## How a match ended for the player. EVEN: neither won nor lost (a draw, a round without a rival, somebody else's match).
enum Outcome { WIN, LOSS, EVEN }

const PARAMS: GameFeelParams = preload("res://data/minigames/shared/game_feel.tres")
## The longest hit-stop, in frames at 60 fps, whatever the parameters say.
const MAX_HIT_STOP_FRAMES := 9
const FPS := 60.0
const SFX_BUS := &"SFX"
const MUSIC_BUS := &"Music"
const VOICES := 3
## Spark emitters taken in turn, so a new burst does not cut the last one short.
const EMITTERS := 3
## Warm colours of upl_core_v1 (UI_STYLE §1), Celebration's confetti.
const COLOURS: Array[Color] = [Color("c46c56"), Color("e5ac69"), Color("a4bb72"), Color("914b4b"), Color("dfbf8a"), Color("eee5cf")]
const POINTS_COLOUR := Color("a4bb72")
const LINE_COLOUR := Color("eee5cf")
const POPUP_FONT := &"MinigamePopup"
const WORD_COLOUR := Color("e5ac69")
const WIN_WORD := "THẮNG"
const DRAW_WORD := "HÒA"
## A match somebody else played (the player watched it).
const OVER_WORD := "HẾT TRẬN"
## The extra line of a match decided by one point or in overtime.
const CLOSE_LINE := "Sát nút!"
## The end's word is the pixel font at this whole-number scale; it lands from LAND_SCALE steps bigger. The line stands
## LINE_GAP pixels under its box (less than 0: the box of capital letters is empty at the bottom).
const WORD_SCALE := 4
const LAND_SCALE := 3
const LINE_SCALE := 2
const LINE_GAP := -12.0
const WORD_MARGIN := 8.0

var params: GameFeelParams = PARAMS
## Less motion: no shake and no hit-stop, half the particles.
var reduced_motion: bool = false
## No shake now (a pool shot being aimed): what trauma there was goes at once.
var calm: bool = false:
	set(value):
		calm = value
		if value:
			trauma = 0.0
## 0…1.
var trauma: float = 0.0
## MEDIUM tiers in a row since the last miss (at most params.streak_steps).
var streak: int = 0
## Pop-ups and confetti stay below this line (the bottom of the screen's HUD strip).
var hud_bottom: float = 0.0
## The middle of the end's word, as a share of the screen's height: where the screen has nothing to read.
var word_height: float = 0.4
## The shake's offset and turn this frame (whole pixels).
var offset := Vector2.ZERO
var tilt: float = 0.0
## What the last play() did: {tier, hit_stop_frames, trauma, particles, pitch, popup, sound}.
var last: Dictionary = {}
var shake_target: CanvasItem
var _home := Vector2.ZERO
var _home_rotation: float = 0.0
var _lean := Vector2.ZERO
var _noise := FastNoiseLite.new()
var _clock: float = 0.0
var _freeze_left: float = 0.0
## Pop-ups on show: {text, at, age, life, colour}.
var _popups: Array[Dictionary] = []
var _sparks: Array[CPUParticles2D] = []
var _next_spark: int = 0
var _confetti: CPUParticles2D
var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0
var _jingle_player: AudioStreamPlayer
var _jingle_left: float = 0.0
## The Music bus's volume before the duck and while ducked; NAN when not ducked.
var _duck_from: float = NAN
var _duck_to: float = NAN
## The end on show: {outcome, word, line}, or empty. It stays after the sequence is over, until the result replaces the
## screen.
var _end: Dictionary = {}
## Seconds since finish(), or -1 when no sequence runs; when its word lands, and whether it has.
var _end_age: float = -1.0
var _land_at: float = 0.0
var _landed: bool = false
var _skippable: bool = true
## The result that comes next slides up (not after a skip, nor with less motion).
var _slides: bool = false
## Where the next result appears (the screen's own parent), while finish() waits for it.
var _host: Node
## This device's settings (follow), read again before each vibration.
var _settings: LocalSettings
## Milliseconds of the last vibration that was asked for (0: none).
var vibrated: int = 0
var _rng := RandomNumberGenerator.new()
## The target is moved off its place now (so it is put back once, and left alone while nothing shakes).
var _moved: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.2
	_noise.seed = 7
	var ramp := Gradient.new()
	ramp.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	ramp.offsets = PackedFloat32Array(range(COLOURS.size()).map(func(i: int) -> float: return float(i) / COLOURS.size()))
	ramp.colors = PackedColorArray(COLOURS)
	for index in EMITTERS:
		var sparks := _emitter(ramp)
		sparks.name = "Sparks%d" % index
		sparks.direction = Vector2.UP
		sparks.spread = 55.0
		sparks.initial_velocity_min = 40.0
		sparks.initial_velocity_max = 90.0
		sparks.gravity = Vector2(0.0, 220.0)
		sparks.lifetime = 0.5
		_sparks.append(sparks)
	_confetti = _emitter(ramp)
	_confetti.name = "Confetti"
	_confetti.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_confetti.emission_rect_extents = Vector2(300.0, 2.0)
	_confetti.direction = Vector2.DOWN
	_confetti.spread = 25.0
	_confetti.initial_velocity_min = 20.0
	_confetti.initial_velocity_max = 60.0
	_confetti.gravity = Vector2(0.0, 60.0)
	_confetti.lifetime = 2.2
	_confetti.explosiveness = 0.6
	_confetti.scale_amount_max = 3.0
	for index in VOICES + 1:
		var player := AudioStreamPlayer.new()
		if AudioServer.get_bus_index(SFX_BUS) >= 0:
			player.bus = SFX_BUS
		add_child(player)
		if index < VOICES:
			_players.append(player)
		else:
			_jingle_player = player
	if OS.has_feature("web"):
		# The browser plays every sound itself (PD-051): hand them over now, or the first one comes late.
		for stream: AudioStream in [params.tap, params.chime, params.jingle, params.soft]:
			if stream != null and not AudioServer.is_stream_registered_as_sample(stream):
				AudioServer.register_stream_as_sample(stream)


func _emitter(ramp: Gradient) -> CPUParticles2D:
	var node := CPUParticles2D.new()
	node.emitting = false
	node.one_shot = true
	node.explosiveness = 1.0
	node.amount = 1
	node.scale_amount_min = 2.0
	node.scale_amount_max = 2.0
	node.color_initial_ramp = ramp
	node.local_coords = false
	add_child(node)
	return node


func _exit_tree() -> void:
	_unduck()


## Takes what Cài đặt says before a match: less motion, and (read when it is time) whether the phone may vibrate.
func follow(settings: LocalSettings) -> void:
	_settings = settings
	reduced_motion = settings != null and bool(settings.value(SettingsPage.SECTION, SettingsPage.FOOTBALL_REDUCED, false))


## A short vibration on a phone (touch play only; a computer never buzzes), unless Cài đặt turns it off.
func vibrate(milliseconds: int) -> void:
	vibrated = 0
	if TouchSettings.is_enabled(_settings) and SettingsPage.vibrates(_settings):
		vibrated = milliseconds
		Input.vibrate_handheld(milliseconds)


## The shake moves `target` (a Node2D or a Control) from where it stands now.
func bind(target: CanvasItem) -> void:
	_restore_target()
	shake_target = target
	if target != null:
		_home = target.get(&"position")
		_home_rotation = target.get(&"rotation")


## The feedback of `tier` at `at` (this node's coordinates: the screen's), `points` for MEDIUM's "+N" (0: none).
## `options`: "direction" (Vector2, the hit's way: the shake leans to it), "sound" (false: the screen plays its own),
## "shake" and "hit_stop" (false: none for this event), "burst" (false: no particles), "rally" (strokes of the rally:
## fewer particles), "line" (LOSS's line). Returns what it did (also kept in `last`).
func play(tier: Tier, at: Vector2, points: int = 0, options: Dictionary = {}) -> Dictionary:
	var result := {"tier": tier, "hit_stop_frames": 0, "trauma": 0.0, "particles": 0, "pitch": 1.0, "popup": "",
			"sound": null}
	match tier:
		Tier.SMALL:
			result.pitch = 1.0 + _rng.randf_range(-params.pitch_jitter, params.pitch_jitter)
		Tier.MEDIUM:
			result.pitch = streak_pitch(streak, params.streak_steps)
			streak = mini(streak + 1, params.streak_steps)
		Tier.LOSS:
			streak = 0
	if bool(options.get("hit_stop", true)):
		result.hit_stop_frames = hit_stop(params.hit_stop_frames[tier])
	if bool(options.get("shake", true)):
		result.trauma = add_trauma(params.trauma[tier], options.get("direction", Vector2.ZERO))
	var spawn := spawn_point(at)
	if bool(options.get("burst", true)):
		result.particles = particle_count(tier, int(options.get("rally", 0)))
		_burst(tier, spawn, result.particles)
	if tier == Tier.MEDIUM and points > 0:
		result.popup = "+%d" % points
		_popup(result.popup, spawn, params.popup_seconds, POINTS_COLOUR)
	elif tier == Tier.LOSS:
		var lines := params.loss_lines
		result.popup = str(options.get("line", lines[_rng.randi() % lines.size()] if not lines.is_empty() else ""))
		if not result.popup.is_empty():
			_popup(result.popup, spawn, params.line_seconds, LINE_COLOUR)
	if bool(options.get("sound", true)):
		result.sound = _sound(tier, result.pitch)
	last = result
	return result


## The end of a match, once: the sequence the class comment tells. `options`: "word" (instead of WIN_WORD or, for an EVEN
## end, OVER_WORD; a loss has none, its kind line speaks), "line" (the extra line, CLOSE_LINE for a close match) and
## "skippable" (false: a card is open over the screen, whose clicks are its own). Returns the frames it holds the picture.
func finish(outcome: Outcome, options: Dictionary = {}) -> int:
	stop()
	var word: String = options.get("word", WIN_WORD if outcome == Outcome.WIN else OVER_WORD)
	_end = {"outcome": outcome, "word": "" if outcome == Outcome.LOSS else word, "line": str(options.get("line", ""))}
	_end_age = 0.0
	_landed = false
	_skippable = bool(options.get("skippable", true))
	_slides = not reduced_motion
	var frames := 0 if outcome == Outcome.LOSS else hit_stop(params.hit_stop_frames[Tier.BIG])
	_land_at = 0.0 if reduced_motion or outcome == Outcome.LOSS else frames / FPS + params.land_seconds
	_watch_host()
	_advance_end(0.0)
	queue_redraw()
	return frames


## The word is down: what comes with it.
func _land() -> void:
	_landed = true
	var middle := Vector2(size.x / 2.0, size.y * word_height)
	match _end.outcome:
		Outcome.WIN:
			play(Tier.BIG, middle, 0, {"hit_stop": false})
		Outcome.LOSS:
			play(Tier.LOSS, middle)
		Outcome.EVEN:
			play(Tier.LOSS, middle, 0, {"line": ""})
	if not reduced_motion:
		vibrate(params.vibration_ms)


func _advance_end(delta: float) -> void:
	if _end_age < 0.0:
		return
	_end_age += delta
	if not _landed and _end_age >= _land_at:
		_land()
	if _end_age >= params.end_seconds:
		_end_age = -1.0
		_stop_jingle()


## Ends the sequence now: no word, sound, shake or confetti any more, and the result comes without its slide.
func skip() -> void:
	if _end_age < 0.0:
		return
	_quiet()
	_slides = false


func _input(event: InputEvent) -> void:
	if _end_age < 0.0 or not _skippable or not is_visible_in_tree() or not ResultSlide.is_press(event):
		return
	if event is InputEventKey and get_viewport().gui_get_focus_owner() is LineEdit:
		return  # typing in the room's chat
	get_viewport().set_input_as_handled()
	skip()


## The result takes the screen's place under the screen's parent: wait for it there.
func _watch_host() -> void:
	var page := get_parent()
	_host = page.get_parent() if page != null else null
	if _host != null:
		_host.child_entered_tree.connect(_on_next_page)


func _unwatch_host() -> void:
	if is_instance_valid(_host) and _host.child_entered_tree.is_connected(_on_next_page):
		_host.child_entered_tree.disconnect(_on_next_page)
	_host = null


func _on_next_page(page: Node) -> void:
	if not (page.has_method(&"show_result") or page.has_method(&"show_summary")):
		return
	_unwatch_host()
	ResultSlide.attach(page, ResultSlide.cards_of(page), _slides)


## A miss: the next success's chime starts at its own pitch again.
func miss() -> void:
	streak = 0


## Freezes the visuals for `frames` (capped at MAX_HIT_STOP_FRAMES; a hit-stop already running is not lengthened
## past the longer of the two). Nothing with less motion. Returns the frames it froze for.
func hit_stop(frames: int) -> int:
	var capped := capped_frames(frames)
	if reduced_motion or capped <= 0:
		return 0
	var was := is_frozen()
	_freeze_left = maxf(_freeze_left, capped / FPS)
	if not was:
		_set_frozen(true)
	return capped


func is_frozen() -> bool:
	return _freeze_left > 0.0


## Adds `amount` of trauma, leaning toward `direction`; nothing with less motion or while calm. Returns what it added.
func add_trauma(amount: float, direction: Vector2 = Vector2.ZERO) -> float:
	if reduced_motion or calm or amount <= 0.0:
		return 0.0
	var before := trauma
	trauma = minf(trauma + amount, 1.0)
	if direction != Vector2.ZERO:
		_lean = direction.normalized()
	return trauma - before


## Whether the screen should wait before its result: the end's sequence runs or a jingle still plays.
func holds_result() -> bool:
	return _end_age >= 0.0 or _jingle_left > 0.0


## Whether the result that comes now slides up: the sequence was played, not skipped, and motion is not reduced.
func slides() -> bool:
	return _slides


## The word and the line on show ("" for none): what tests read.
func end_word() -> String:
	return str(_end.get("word", ""))


func end_line() -> String:
	return str(_end.get("line", ""))


## Everything stops at once (a new match, the screen going idle): no shake, freeze, pop-up, particle, word or duck, and
## no result is waited for.
func stop() -> void:
	_quiet()
	_unwatch_host()


func _quiet() -> void:
	_end = {}
	_end_age = -1.0
	trauma = 0.0
	streak = 0
	_lean = Vector2.ZERO
	_popups.clear()
	if is_frozen():
		_freeze_left = 0.0
		_set_frozen(false)
	for node: CPUParticles2D in _sparks + [_confetti]:
		node.emitting = false
	for player in _players:
		player.stop()
	_stop_jingle()
	offset = Vector2.ZERO
	tilt = 0.0
	_apply_shake()
	queue_redraw()


## Where pop-ups and particles of a hit at `at` start: `spawn_lift` above it, and never over the HUD strip.
func spawn_point(at: Vector2) -> Vector2:
	return Vector2(at.x, maxf(at.y - params.spawn_lift, hud_bottom + params.spawn_lift)).round()


## Particles of `tier`'s burst after `rally` strokes: a quarter fewer every `rally_step` strokes (a quarter stays),
## halved with less motion.
func particle_count(tier: Tier, rally: int = 0) -> int:
	var count := int(params.particles[tier] * rally_scale(rally, params.rally_step))
	if reduced_motion:
		count /= 2
	return count


## How long a screen's result waits for the end's sequence (holds_result), in frames at 60 fps.
static func hold_frames() -> int:
	return roundi(PARAMS.end_seconds * FPS)


## Whether a rally match (badminton, table tennis) that ended `won` to `lost` was close: one point apart, or past the
## score where both could have won with the next point. One that ended before `points_to_win` (somebody left) was not.
static func close_rally(won: int, lost: int, points_to_win: int) -> bool:
	return won >= points_to_win and (won - lost == 1 or lost >= points_to_win - 1)


static func capped_frames(frames: int) -> int:
	return clampi(frames, 0, MAX_HIT_STOP_FRAMES)


## The shake's share of max_offset at `amount` of trauma: the square, so small trauma barely moves.
static func shake_amount(amount: float) -> float:
	var t := clampf(amount, 0.0, 1.0)
	return t * t


## Trauma after `seconds` at `decay` a second.
static func decayed(amount: float, decay: float, seconds: float) -> float:
	return maxf(amount - decay * seconds, 0.0)


## The chime's pitch after `step` successes in a row: a semitone each, at most `steps`.
static func streak_pitch(step: int, steps: int) -> float:
	return pow(2.0, clampi(step, 0, maxi(steps, 0)) / 12.0)


static func rally_scale(rally: int, step: int) -> float:
	if step <= 0:
		return 1.0
	@warning_ignore("integer_division")
	return maxf(1.0 - (maxi(rally, 0) / step) * 0.25, 0.25)


func _process(delta: float) -> void:
	advance(delta)


## Time goes by: the hit-stop runs out, trauma decays and shakes the target, pop-ups rise, the jingle ends and the end's
## sequence goes on.
func advance(delta: float) -> void:
	# With something on show before this step, draw again even if it goes now; what comes later queues its own redraw.
	var had := not _popups.is_empty() or not _end.is_empty()
	if is_frozen():
		_freeze_left -= delta
		if _freeze_left <= 0.0:
			_freeze_left = 0.0
			_set_frozen(false)
	if reduced_motion or calm:
		trauma = 0.0
	trauma = decayed(trauma, params.trauma_decay, delta)
	_clock += delta
	var amount := shake_amount(trauma)
	if amount > 0.0:
		var t := _clock * params.noise_speed
		var wobble := Vector2(_noise.get_noise_2d(t, 0.0), _noise.get_noise_2d(t, 100.0))
		var lean := _lean * params.direction_bias
		offset = ((wobble * (1.0 - params.direction_bias) + lean) * params.max_offset * amount).round()
		tilt = deg_to_rad(minf(params.max_rotation_deg, 1.0)) * amount * _noise.get_noise_2d(t, 200.0)
	else:
		offset = Vector2.ZERO
		tilt = 0.0
		_lean = Vector2.ZERO
	_apply_shake()
	if not is_frozen():
		for index in range(_popups.size() - 1, -1, -1):
			_popups[index].age += delta
			if _popups[index].age >= _popups[index].life:
				_popups.remove_at(index)
	if _jingle_left > 0.0:
		_jingle_left -= delta
		if _jingle_left <= 0.0:
			_unduck()
	_advance_end(delta)
	if had:
		queue_redraw()


func _draw() -> void:
	_draw_end()
	if _popups.is_empty():
		return
	var font := get_theme_font(&"font", POPUP_FONT)
	var font_size := get_theme_font_size(&"font_size", POPUP_FONT)
	for popup in _popups:
		var life: float = popup.life
		var age: float = popup.age
		var rise := params.popup_rise * minf(age / minf(life, params.popup_seconds), 1.0)
		var fade := clampf((life - age) / maxf(params.popup_fade, 0.001), 0.0, 1.0)
		var width := font.get_string_size(popup.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var base := ((popup.at as Vector2) + Vector2(-width / 2.0, -rise)).round()
		var colour: Color = popup.colour
		OutlineLabel.draw_outlined(self, font, base, popup.text, font_size, Color(colour, fade))


## The end's word at a whole-number scale, a step smaller every moment until it is down (LAND_SCALE), and the extra line
## under it once it is.
func _draw_end() -> void:
	if _end.is_empty():
		return
	var font := get_theme_font(&"font", POPUP_FONT)
	var font_size := get_theme_font_size(&"font_size", POPUP_FONT)
	var middle := Vector2(size.x / 2.0, size.y * word_height)
	var word: String = _end.word
	var under := middle.y
	if not word.is_empty() and (_landed or not is_frozen()):
		var left := 0.0 if _landed or params.land_seconds <= 0.0 else clampf((_land_at - _end_age) / params.land_seconds, 0.0, 1.0)
		var fits := maxi(floori((size.x - 2.0 * WORD_MARGIN) / OutlineLabel.chunky_size(font, word, font_size, 1).x), 1)
		var scale_now := mini(WORD_SCALE + ceili(left * LAND_SCALE), fits)
		var box := OutlineLabel.chunky_size(font, word, font_size, scale_now)
		OutlineLabel.draw_chunky(self, font, middle - box / 2.0, word, font_size, scale_now,
				WORD_COLOUR if _end.outcome == Outcome.WIN else LINE_COLOUR)
		under += box.y / 2.0
	if _landed and not str(_end.line).is_empty():
		var box := OutlineLabel.chunky_size(font, _end.line, font_size, LINE_SCALE)
		OutlineLabel.draw_chunky(self, font, Vector2(middle.x - box.x / 2.0, under + LINE_GAP), _end.line, font_size, LINE_SCALE,
				LINE_COLOUR)


func _set_frozen(frozen: bool) -> void:
	for node: CPUParticles2D in _sparks + [_confetti]:
		node.speed_scale = 0.0 if frozen else 1.0


func _apply_shake() -> void:
	if shake_target == null or not is_instance_valid(shake_target):
		return
	var moving := offset != Vector2.ZERO or tilt != 0.0
	if not moving and not _moved:
		return
	_moved = moving
	shake_target.set(&"position", _home + offset)
	if shake_target is Control and tilt != 0.0:
		(shake_target as Control).pivot_offset = (shake_target as Control).size / 2.0
	shake_target.set(&"rotation", _home_rotation + tilt)


func _restore_target() -> void:
	if _moved and shake_target != null and is_instance_valid(shake_target):
		shake_target.set(&"position", _home)
		shake_target.set(&"rotation", _home_rotation)
	_moved = false


func _burst(tier: Tier, at: Vector2, count: int) -> void:
	if count <= 0:
		return
	var node: CPUParticles2D
	if tier == Tier.BIG:
		node = _confetti
		node.position = Vector2(size.x / 2.0 if size.x > 0.0 else 320.0, hud_bottom + 2.0)
	else:
		node = _sparks[_next_spark]
		_next_spark = (_next_spark + 1) % _sparks.size()
		node.position = at
	node.amount = count
	node.speed_scale = 0.0 if is_frozen() else 1.0
	node.restart()


func _popup(text: String, at: Vector2, life: float, colour: Color) -> void:
	_popups.append({"text": text, "at": at, "age": 0.0, "life": life, "colour": colour})
	queue_redraw()


func _sound(tier: Tier, pitch: float) -> AudioStream:
	var stream: AudioStream = [params.tap, params.chime, params.jingle, params.soft][tier]
	if stream == null:
		return null
	var player := _jingle_player if tier == Tier.BIG else _players[_next_player]
	if tier != Tier.BIG:
		_next_player = (_next_player + 1) % _players.size()
	player.stream = stream
	player.pitch_scale = pitch
	player.volume_db = params.level_db[tier]
	player.play()
	if tier == Tier.BIG:
		_jingle_left = stream.get_length()
		_duck()
	return stream


func _stop_jingle() -> void:
	_jingle_left = 0.0
	_jingle_player.stop()
	_unduck()


func _duck() -> void:
	var bus := AudioServer.get_bus_index(MUSIC_BUS)
	if bus < 0 or not is_nan(_duck_from):
		return
	_duck_from = AudioServer.get_bus_volume_db(bus)
	_duck_to = _duck_from - params.duck_db
	AudioServer.set_bus_volume_db(bus, _duck_to)


## The Music bus goes back up, unless the player moved its slider meanwhile (then the slider's value stays).
func _unduck() -> void:
	if is_nan(_duck_from):
		return
	var bus := AudioServer.get_bus_index(MUSIC_BUS)
	if bus >= 0 and is_equal_approx(AudioServer.get_bus_volume_db(bus), _duck_to):
		AudioServer.set_bus_volume_db(bus, _duck_from)
	_duck_from = NAN
	_duck_to = NAN
