class_name BadmintonAthlete
extends Node2D
## One athlete on the badminton court (PD-074), drawn with the badminton moves of the side-view athlete
## (BadmintonArt: athlete_bd_frames.json) and the racket sprite laid on the frame's hand point. The court view slides
## the athlete between ticks (interpolate()).

## Ground covered per run frame (px).
const RUN_STRIDE := 20.0
const TAKEOFF_TICKS := 3
const LANDING_HEIGHT := 24.0
## A step longer than this is a cut (a new point): the view does not slide across it.
const SNAP_DISTANCE := 40.0
## Ticks the contact pose stays on show before the follow-through; the racket points at the shuttle meanwhile.
const CONTACT_TICKS := 4
## Ticks of a lunge's start and of its getting up.
const LUNGE_TICKS := 6

var art: BadmintonArt
var sheets: Array[Sprite2D] = []
var racket := Sprite2D.new()
var stance: StringName
var frame: int
## Which of the racket's frames is on show.
var racket_frame: int = 0
var from_position: Vector2
var to_position: Vector2
var _stride: float = 0.0
var _clock: int = 0
var _air_ticks: int = 0
var _placed: bool = false
## Ticks since the racket met the shuttle (-1: it has not), and how that swing began.
var _since_hit: int = -1
var _wind: StringName = &"over"
var _struck_in_air: bool = false


## `seat` 0 wears the UIT blues, seat 1 a cool white kit; skin and hair follow `look`.
func setup(assets: BadmintonArt, seat: int, look: AvatarLook) -> void:
	art = assets
	scale.x = 1 if seat == 0 else -1
	var textures := art.athlete_layers(seat, look.get_id(&"hair_style"), seat == 1)
	for i in textures.size():
		var layer := Sprite2D.new()
		layer.texture = textures[i]
		layer.region_enabled = true
		layer.centered = false
		layer.position = -art.origin()
		layer.material = VersusArt.swap_material(look)
		if i == 1:
			var from := PackedColorArray([Color("914b4b"), Color("c46c56"), Color("ec8a6e"), Color("eee5cf")])
			var to := PackedColorArray([Color("0f2c96"), Color("0954d3"), Color("7fa0e6"), Color("eee5cf")])
			if seat == 1:
				from = PackedColorArray([Color("eee5cf"), Color("365b3d"), Color("527a49"), Color("71936b")])
				to = PackedColorArray([Color("35566b"), Color("558999"), Color("eee5cf"), Color.WHITE])
			layer.material.set_shader_parameter(&"skin_from", from)
			layer.material.set_shader_parameter(&"skin_to", to)
		sheets.append(layer)
		add_child(layer)
	racket.texture = art.part_texture("racket")
	racket.region_enabled = true
	racket.centered = false
	add_child(racket)


## Shows `p` this tick. `serving`: it holds the shuttle for a serve. `aim`: where its racket met the shuttle (the
## racket points there for a moment after contact).
func present(p: BadmintonPlayer, params: BadmintonParams, reaction: StringName, serving: bool, aim: Vector2) -> void:
	_clock += 1
	var airborne := p.feet.y < BadmintonMatch.FLOOR
	_air_ticks = _air_ticks + 1 if airborne else 0
	if not airborne:
		_stride += absf(p.velocity.x) * BadmintonFlight.DT
	if p.swing_tick == 0 or not p.hit:
		_since_hit = -1
	elif _since_hit < 0:
		_since_hit = 0
		_struck_in_air = airborne
	else:
		_since_hit += 1
	if p.swing_tick > 0 and not p.hit and p.move in [&"over", &"under"]:
		_wind = p.move
	stance = reaction
	frame = 0
	if not stance.is_empty():
		var shown := art.anim(stance)
		frame = int(_clock * float(shown.get("fps", 8)) / 60.0) % int(shown.get("count", 1))
	elif p.swing_tick > 0 and not p.move.is_empty():
		var pose: Array = _swing_pose(p, params, airborne)
		stance = pose[0]
		frame = pose[1]
	elif serving:
		stance = &"serve"
	elif airborne:
		stance = &"jump"
		frame = _jump_frame(p)
	elif absf(p.velocity.x) > 5.0:
		stance = &"run"
		frame = int(_stride / RUN_STRIDE) % int(art.anim(stance).get("count", 1))
	else:
		stance = &"idle"
		var idle := art.anim(stance)
		frame = int(_clock * float(idle.get("fps", 5)) / 60.0) % int(idle.get("count", 1))
	var region := art.frame_region(stance, frame)
	for sprite in sheets:
		sprite.region_rect = region
	var hand := art.anchor(stance, "hand", frame)
	racket_frame = art.racket(stance, frame)
	if _since_hit >= 0 and _since_hit < CONTACT_TICKS and p.move != &"serve":
		# At contact the racket points at the shuttle, whatever the pose's own angle.
		var reach := Vector2((aim.x - p.feet.x) * scale.x, aim.y - p.feet.y) - hand
		if reach.length() > 4.0:
			racket_frame = BadmintonArt.direction(reach)
	racket.region_rect = art.part_region("racket", racket_frame)
	racket.position = hand - VersusArt.vector(art.part("racket").get("pivot", [0, 0]))
	from_position = to_position
	to_position = p.feet
	if not _placed or from_position.distance_to(to_position) > SNAP_DISTANCE:
		from_position = to_position
		_placed = true
	position = to_position.round()


## [animation, frame] of a swing: the wind-up, the racket coming round, the contact, the follow-through.
func _swing_pose(p: BadmintonPlayer, params: BadmintonParams, airborne: bool) -> Array:
	if p.move == &"serve":
		return [&"serve", 1 if _since_hit < CONTACT_TICKS else 2]
	if not p.hit:
		# Before contact, or a miss swinging through.
		var missed := p.swing_tick > params.windup_ticks + params.active_ticks
		if _wind == &"under":
			return [&"under", 2 if missed else (0 if p.swing_tick <= params.windup_ticks else 1)]
		if airborne:
			return [&"smash", 2 if missed else 0]
		return [&"over", 3 if missed else (0 if p.swing_tick <= params.windup_ticks else 1)]
	var struck := _since_hit < CONTACT_TICKS
	if p.move == &"save":
		if _since_hit < LUNGE_TICKS:
			return [&"lunge", 0]
		return [&"lunge", 2 if p.swing_tick > p.swing_total - LUNGE_TICKS else 1]
	if _wind == &"under":
		if p.move == &"drop":
			return [&"net", 0 if struck else 1]
		return [&"under", 1 if struck else 2]
	if _struck_in_air and airborne:
		return [&"smash", 1 if struck else 2]
	return [&"over", 2 if struck else 3]


func _jump_frame(p: BadmintonPlayer) -> int:
	if _air_ticks <= TAKEOFF_TICKS:
		return 0
	if p.velocity.y < 0.0:
		return 1
	if BadmintonMatch.FLOOR - p.feet.y < LANDING_HEIGHT:
		return 3
	return 2


## The next tick starts from where the athlete stands (a new match: no slide from the old spot).
func snap() -> void:
	_placed = false


## Draws the athlete `fraction` of the way from the last tick's spot to this tick's (whole pixels).
func interpolate(fraction: float) -> void:
	position = from_position.lerp(to_position, clampf(fraction, 0.0, 1.0)).round()
