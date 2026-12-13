class_name GameFeel
extends Control
## Shared "game feel" of the pool, table-tennis and classroom screens: one entry point, play(tier, at), with four
## tiers whose numbers live in GameFeelParams (game/data/minigames/shared/game_feel.tres).
## - SMALL: a short sound at a random pitch (±5%) and a few sparks; no hit-stop, no shake.
## - MEDIUM: a hit-stop of a few frames, trauma, a "+N" that rises and fades, a burst of sparks and a chime whose
##   pitch climbs a semitone for each success in a row (at most `streak_steps`; miss() starts it again).
## - BIG: a longer hit-stop (never more than MAX_HIT_STOP_FRAMES), more trauma, confetti, Celebration's banner
##   (skippable by a tap or a click) and a win jingle, with the Music bus ducked while it plays.
## - LOSS: no shake, no hit-stop: a soft sound and a short kind line.
## The screen shake is a trauma model: trauma 0…1 decays `trauma_decay` a second and moves `shake_target` by
## max_offset * trauma² * smooth noise (FastNoiseLite), leaning toward the hit's direction when one is given.
## The hit-stop freezes only visuals: this node's sparks, confetti and pop-ups, and whatever the screen draws while
## is_frozen() says so. It never touches Engine.time_scale, the match's step or the network: a screen keeps stepping
## its match and sending under it. With `reduced_motion` (Cài đặt, "Giảm chuyển động (mọi môn)") there is no shake
## and no hit-stop and the bursts are halved; sounds, pop-ups and the banner stay. With `calm` (a pool shot being
## aimed) nothing shakes. Particles are CPUParticles2D nodes made once and reused (Compatibility renderer); nothing
## flashes. A view only: the screen tells it what happened and it never decides whether something succeeded.

## The hit-stop began (true) or ended (false).
signal freeze_changed(frozen: bool)

enum Tier { SMALL, MEDIUM, BIG, LOSS }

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
const WIN_TITLE := "CHIẾN THẮNG!"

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
## The shake's offset and turn this frame (whole pixels).
var offset := Vector2.ZERO
var tilt: float = 0.0
## What the last play() did: {tier, hit_stop_frames, trauma, particles, pitch, popup, banner, sound}.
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
var _banner: Celebration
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
	_banner = Celebration.new()
	_banner.name = "Banner"
	add_child(_banner)
	_banner.skipped.connect(_stop_jingle)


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
## fewer particles), "title" and "line" (BIG's banner; LOSS's line). Returns what it did (also kept in `last`).
func play(tier: Tier, at: Vector2, points: int = 0, options: Dictionary = {}) -> Dictionary:
	var result := {"tier": tier, "hit_stop_frames": 0, "trauma": 0.0, "particles": 0, "pitch": 1.0, "popup": "",
			"banner": false, "sound": null}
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
	if tier == Tier.BIG:
		_banner.announce(str(options.get("title", WIN_TITLE)), str(options.get("line", "")), params.banner_seconds)
		result.banner = true
	if bool(options.get("sound", true)):
		result.sound = _sound(tier, result.pitch)
	last = result
	return result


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


## Whether the screen should wait before its result: the banner is up or the jingle still plays (a tap on the banner
## ends both waits).
func holds_result() -> bool:
	return _banner.visible or _jingle_left > 0.0


## Everything stops at once (a new match, the screen going idle): no shake, freeze, pop-up, particle, banner or duck.
func stop() -> void:
	trauma = 0.0
	streak = 0
	_lean = Vector2.ZERO
	_popups.clear()
	if is_frozen():
		_freeze_left = 0.0
		_set_frozen(false)
	for node: CPUParticles2D in _sparks + [_confetti]:
		node.emitting = false
	if _banner.visible:
		_banner.skip()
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


## The longest a screen's result waits after a BIG for its jingle (holds_result), in frames at 60 fps.
static func hold_frames() -> int:
	return ceili(PARAMS.jingle.get_length() * FPS) if PARAMS.jingle != null else ceili(PARAMS.banner_seconds * FPS)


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


## Time goes by: the hit-stop runs out, trauma decays and shakes the target, pop-ups rise, the jingle ends.
func advance(delta: float) -> void:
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
	queue_redraw()


func _draw() -> void:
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


func _set_frozen(frozen: bool) -> void:
	for node: CPUParticles2D in _sparks + [_confetti]:
		node.speed_scale = 0.0 if frozen else 1.0
	freeze_changed.emit(frozen)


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
