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
## The poses a stroke may meet the shuttle in, the usual one first: over the head, below the chest, in the air, a touch
## from below. The one whose racket comes nearest to the shuttle is shown; another than the usual only when it is
## nearer by POSE_CHANGE px or more.
const CONTACT_POSES := {&"over": [[&"over", 2], [&"over", 1], [&"over", 0], [&"under", 2], [&"net", 0]],
		&"under": [[&"under", 1], [&"under", 0], [&"under", 2]],
		&"air": [[&"smash", 1], [&"smash", 0], [&"smash", 2]], &"net": [[&"net", 0], [&"under", 1], [&"under", 2]]}
const POSE_CHANGE := 6.0
## From the racket hand to the middle of the strings, and how far off it the shuttle may be without a step.
const RACKET_LENGTH := 27.0
const STRINGS := 8.0
## A shuttle further out still is reached with a lunge: the athlete is drawn up to this far forward at contact (more in
## a slide) and comes back by LUNGE_KEEP a tick after it.
const LUNGE_MAX := 14.0
const LUNGE_SLIDE := 24.0
const LUNGE_KEEP := 0.75
## Ticks of a slide's start and of its getting up.
const SLIDE_START_TICKS := 3
const SLIDE_RISE_TICKS := 8
## The stamina bar under the feet (inner size), its colours when too low to slide and while it flashes after the
## player ran out of breath; like the basketball athlete's.
const STAMINA_SIZE := Vector2(28, 2)
const STAMINA_DROP := 6.0
const INK := Color("222034")
const STAMINA_COLOURS: Array[Color] = [Color("7fa0e6"), Color("eee5cf")]
const STAMINA_LOW := Color("8b8b8b")
const STAMINA_TIRED := Color("c42d2d")
const TIRED_TICKS := 20

var art: BadmintonArt
var sheets: Array[Sprite2D] = []
var headgear: Array[Dictionary] = []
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
## The pose on show at contact, and how far the athlete is drawn from its feet for it.
var _contact: Array = [&"over", 2]
var _lunge: float = 0.0
var _seat: int = 0
## Breath shown (0 to 1), whether it is enough for a slide, and ticks left of the red flash.
var stamina_share: float = 1.0
var can_slide: bool = true
var tired_ticks: int = 0
## Off for a backdrop: no stamina bar.
var show_stamina: bool = true


## `seat` 0 wears the UIT blues, seat 1 a cool white kit; skin and hair follow `look`.
func setup(assets: BadmintonArt, seat: int, look: AvatarLook) -> void:
	art = assets
	_seat = seat
	scale.x = 1 if seat == 0 else -1
	for old in sheets:
		remove_child(old)
		old.queue_free()
	sheets.clear()
	for entry in headgear:
		var node := entry.sprite as Sprite2D
		remove_child(node)
		node.queue_free()
	headgear.clear()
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
	for entry: Array in VersusArt.headgear_entries(look):
		var hg := Sprite2D.new()
		hg.texture = entry[0] as Texture2D
		hg.centered = false
		add_child(hg)
		# The glasses' arm tucks under the hair (the last sheet); a hat goes over it.
		if not bool(entry[1]):
			move_child(hg, sheets[sheets.size() - 1].get_index())
		headgear.append({"sprite": hg, "entry": entry})
	racket.texture = art.part_texture("racket")
	racket.region_enabled = true
	racket.centered = false
	if racket.get_parent() == null:
		add_child(racket)
	# The racket stays over the body's sheets.
	move_child(racket, -1)


## Shows `p` this tick. `serving`: it holds the shuttle for a serve. `aim`: where its racket met the shuttle (the
## racket points there for a moment after contact). `offset`: drawn that far from where the match has it.
func present(p: BadmintonPlayer, params: BadmintonParams, reaction: StringName, serving: bool, aim: Vector2, offset := Vector2.ZERO) -> void:
	_clock += 1
	var airborne := p.feet.y < BadmintonMatch.FLOOR
	_air_ticks = _air_ticks + 1 if airborne else 0
	if not airborne:
		_stride += absf(p.velocity.x) * BadmintonFlight.DT
	var met := (p.swing_tick > 0 and p.hit) or p.saved
	if not met:
		_since_hit = -1
	elif _since_hit < 0:
		_since_hit = 0
		_reach_for(p, airborne, Vector2((aim.x - p.feet.x) * scale.x, aim.y - p.feet.y))
	else:
		_since_hit += 1
	if _since_hit < 0 or _since_hit >= CONTACT_TICKS:
		_lunge = _lunge * LUNGE_KEEP if absf(_lunge) > 1.0 else 0.0
	if p.swing_tick > 0 and not p.hit and p.move in [&"over", &"under"]:
		_wind = p.move
	stamina_share = clampf(p.stamina / maxf(params.stamina_max, 1.0), 0.0, 1.0)
	can_slide = p.stamina >= params.slide_cost
	tired_ticks = maxi(tired_ticks - 1, 0)
	stance = reaction
	frame = 0
	if not stance.is_empty():
		var shown := art.anim(stance)
		frame = int(_clock * float(shown.get("fps", 8)) / 60.0) % int(shown.get("count", 1))
	elif p.slide_tick > 0:
		stance = &"slide"
		frame = 0 if p.slide_tick <= SLIDE_START_TICKS else (2 if p.slide_tick > p.slide_total - SLIDE_RISE_TICKS else 1)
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
	var head_pt := art.anchor(stance, "head", frame)
	var tilt := art.tilt(stance, frame)
	for gear in headgear:
		(gear.sprite as Sprite2D).position = VersusArt.headgear_position(gear.entry, head_pt, tilt)
	var hand := art.anchor(stance, "hand", frame)
	racket_frame = art.racket(stance, frame)
	if _since_hit >= 0 and _since_hit < CONTACT_TICKS and p.move != &"serve":
		# At contact the racket points at the shuttle, whatever the pose's own angle.
		var reach := Vector2((aim.x - p.feet.x) * scale.x - _lunge, aim.y - p.feet.y) - hand
		if reach.length() > 4.0:
			racket_frame = BadmintonArt.direction(reach)
	racket.region_rect = art.part_region("racket", racket_frame)
	racket.position = hand - VersusArt.vector(art.part("racket").get("pivot", [0, 0]))
	from_position = to_position
	to_position = p.feet + offset + Vector2(_lunge * scale.x, 0.0)
	if not _placed or from_position.distance_to(to_position) > SNAP_DISTANCE:
		from_position = to_position
		_placed = true
	position = to_position.round()
	queue_redraw()


## The bar flashes red for a moment: the player is out of breath.
func flash_tired() -> void:
	tired_ticks = TIRED_TICKS


## The fill of the stamina bar now: the seat's colour, grey when too low to slide, red while flashing.
func stamina_colour() -> Color:
	if tired_ticks > 0 and ((TIRED_TICKS - tired_ticks) / 4) % 2 == 0:
		return STAMINA_TIRED
	return STAMINA_COLOURS[_seat] if can_slide else STAMINA_LOW


## The stamina bar, on the floor under the feet (drawn before the sheets, which never reach that low).
func _draw() -> void:
	if art == null or not show_stamina:
		return
	var box := Rect2(-STAMINA_SIZE.x / 2.0 - 1.0, STAMINA_DROP, STAMINA_SIZE.x + 2.0, STAMINA_SIZE.y + 2.0)
	draw_rect(box, INK)
	var width := roundf(STAMINA_SIZE.x * stamina_share)
	# The bar empties toward the player's back whichever way the athlete is mirrored.
	draw_rect(Rect2(box.position + Vector2.ONE, Vector2(width, STAMINA_SIZE.y)), stamina_colour())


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
	if _since_hit < CONTACT_TICKS:
		return _contact
	if _wind == &"under":
		return [&"net", 1] if p.move == &"drop" or p.move == &"net_shot" else [&"under", 2]
	return [&"smash", 2] if airborne else [&"over", 3]


## The racket meets the shuttle at `at` (from the feet, facing right): settles the pose whose racket comes nearest, and
## the lunge for what is still missing.
func _reach_for(p: BadmintonPlayer, airborne: bool, at: Vector2) -> void:
	var poses: Array = [[&"slide", 1]]
	if not p.saved:
		if _wind == &"under":
			poses = CONTACT_POSES[&"net" if p.move == &"drop" or p.move == &"net_shot" else &"under"]
		else:
			poses = CONTACT_POSES[&"air" if airborne else &"over"]
	var best := INF
	for pose: Array in poses:
		var off := absf(at.distance_to(art.anchor(pose[0], "hand", pose[1])) - RACKET_LENGTH)
		off += 0.0 if pose == poses[0] else POSE_CHANGE
		if off < best:
			best = off
			_contact = pose
	var hand := art.anchor(_contact[0], "hand", _contact[1])
	var length := RACKET_LENGTH + STRINGS
	var drop := at.y - hand.y
	# What the shuttle is beyond the racket's length, level with it.
	var gap := absf(at.x - hand.x) - sqrt(maxf(length * length - drop * drop, 0.0))
	_lunge = clampf(gap, 0.0, LUNGE_SLIDE if p.saved else LUNGE_MAX) * signf(at.x - hand.x)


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
