class_name BadmintonCourtView
extends Node2D
## The badminton court (PD-074): the side-view campus backdrop shared with the other versus games, the court, the net
## in two layers (its far half under the athletes, its near half and post over them), the shuttle, the two athletes,
## and the feel of the match (words, sparks, shake, hitstop, the trail, the sounds). All sprites come from
## BadmintonArt's tables. A view only: it reads the BadmintonMatch and never changes it.

const INK := Color("222034")
const CHALK := Color("eee5cf")
const GOLD := Color("ffda82")
const GREY := Color("c7c7b3")
const SOUNDS: VersusSounds = preload("res://data/minigames/badminton/badminton_sounds.tres")
const Grade = BadmintonMatch.Grade
const Phase = BadmintonMatch.Phase
const SHOT_WORDS := {&"smash": "ĐẬP CẦU!", &"jump_smash": "ĐẬP CẦU!", &"save": "CỨU CẦU!", &"drop": "BỎ NHỎ!", &"net_shot": "BỎ NHỎ!"}
const POINT_WORDS := {&"in": "ĂN ĐIỂM!", &"out": "RA NGOÀI!", &"net": "MẮC LƯỚI!", &"short": "KHÔNG QUA LƯỚI!",
		&"under": "CHUI GẦM LƯỚI!", &"fault": "GIAO CẦU NGẮN!", &"body": "TRÚNG NGƯỜI!"}
## Strokes that sound soft.
const SOFT_SHOTS: Array[StringName] = [&"lift", &"save", &"drop", &"net_shot"]
const GRADE_WORDS := {Grade.EARLY: "Sớm", Grade.LATE: "Muộn"}
const WHIFF_WORDS := {&"early": "HỤT · Sớm", &"late": "HỤT · Muộn", &"reach": "HỤT · Ngoài tầm", &"miss": "HỤT"}
## A point won after saving the shuttle and striking it again in the same rally.
const COUNTER_WORD := "CỨU CẦU PHẢN CÔNG!"
## What a landing says in practice, where nobody scores.
const PRACTICE_IN := "QUA LƯỚI RỒI!"
const PRACTICE_MISSED := "THỬ LẠI NÀO!"
## Said (while no word is being shouted) over a player about to play a touch: it holds toward the net, on its feet, with the shuttle this many ticks or
## less from its racket.
const TOUCH_CUE := "Bỏ nhỏ"
const TOUCH_CUE_TICKS := 24
const TOUCH_CUE_LIFT := 46.0
## A save this close to the floor kicks up dust and rings.
const LOW_SAVE := 30.0
const CALLOUT_TICKS := 60
const TRAIL := 8
const TRAIL_SPEED := 420.0
## A step of the shuttle longer than this is a cut (the drill's next shuttle); so is everybody back in place for a
## serve. The view does not slide across it. The hardest smash flies some 55 px a tick, twice that while it catches up.
const SNAP_DISTANCE := 130.0
## What the shuttle did while the view held (hitstop) is shown after it, this many ticks of it at a time.
const CATCH_UP := 2
## The shuttle turns cork first into its flight like a weighted vane: how hard the air turns it (more at speed) and how
## much of its turning each tick keeps. A stroke sends it off feathers first: it flips, swings past and settles.
const VANE_SPEED := 700.0
const VANE_TURN := Vector2(0.05, 0.3)
const VANE_KEEP := 0.55
## A shuttle that comes down hops once this high at most, for this many ticks, and lies on its side.
const HOP_TICKS := 12
const HOP_HEIGHT := 6.0
## A smash knocks a feather or two off and rings: how many (Perfect: twice that), for how long.
const FEATHERS := 2
const FEATHER_TICKS := 40
const RING_TICKS := 7
## Ticks the spark of a stroke, the dust of a landing and the net's shake last, and a frame of the swaying trees.
const FLASH_TICKS := 8
const DUST_TICKS := 12
const NET_SHAKE_TICKS := 12
const TREE_SWAY_TICKS := 60
## Heights above the floor from which the shuttle's shadow is the mid and the small one.
const SHADOW_HEIGHTS: Array[float] = [70.0, 160.0]
## The sound of a stroke by how fast the shuttle leaves (px/s): quiet and dull to loud and bright.
const SOUND_SPEEDS := Vector2(500, 2800)
## Hitstop (the view holds on the contact while the match runs on) and shake, by how hard the stroke is.
const SMASH_HOLD := 2
const PERFECT_HOLD := 3
const SMASH_SHAKE := 5
const HIT_SHAKE := 2
## A rally this long is tense: the crowd grows louder.
const TENSE_RALLY := 8
## A shuttle above this row is off the top: an arrow marks where it is.
const TOP := 36.0

## A word shouted over the court: its text, the point under it and its colour.
signal shouted(text: String, at: Vector2, colour: Color)

## A backdrop only (the menus behind their cards): the campus, the court and the net; no athletes, shuttle or sound.
@export var standalone: bool = false

var art := BadmintonArt.new()
var athletes: Array[BadmintonAthlete] = []
var sim: BadmintonMatch
## Words, flashes, shake, hitstop, the trail and the loops; off for a plain view.
var effects: bool = true
var reduced_motion: bool = false
## A mark on the floor where the shuttle will come down.
var show_landing: bool = true
## The seat whose Early and Late contacts, missed swings and touches are told (-1: neither).
var coached_seat: int = 0
## A ring around the shuttle while a swing begun now would meet it (the drill).
var show_reach: bool = false
## A drill: nobody scores, so a landing is not called a point and only the player cheers.
var practice: bool = false
## Whether the ring and the touch's word are on show.
var in_reach: bool = false
var touch_cue: bool = false
## Optional floor target zone [from_x, to_x] on the far half for practice drills (hidden when x < 0).
var target_zone := Vector2(-1.0, -1.0)
var target_label: String = ""
## Draw-only shifts of the shuttle and of each seat's athlete from where the match has them (an online match fades a
## late snapshot's correction with them, NET-05); zero otherwise.
var shuttle_offset := Vector2.ZERO
var athlete_offsets: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var shown_shuttle: Vector2
var ticks: int = 0
var hold: int = 0
var shake: int = 0
var flash_ticks: int = 0
var flash_at: Vector2
var flash_colour := CHALK
var dust_ticks: int = 0
var dust_at: Vector2
var callout: String = ""
## A second, smaller line under it: how fast a smash is.
var callout_note: String = ""
var callout_at: Vector2
var callout_age: int = CALLOUT_TICKS
var callout_colour := Color.WHITE
var trail := PackedVector2Array()
var audio: VersusAudio
var shuttle_node := Node2D.new()
var net_front := Sprite2D.new()
var fx_node := Node2D.new()
## Ticks left of the net's shake, and the frame of its two layers on show.
var net_shake: int = 0
var net_frame: int = 0
## Which of the shuttle's frames is on show (the way its cork points; down in the hand).
var shuttle_frame: int = 4
## Feathers in the air: [place, speed, ticks left].
var feathers: Array = []
var _hot_trail: int = 0
## Hitstop that begins once the contact is on show, and the shuttle's places the view has still to show.
var _hold_next: int = 0
var _behind := PackedVector2Array()
## The way the cork points (radians) and how fast it turns (a tick).
var _vane: float = PI / 2.0
var _vane_turn: float = 0.0
## Ticks left of the hop, its height, and of the smash's ring.
var _hop: int = 0
var _hop_height: float = 0.0
var _ring: int = 0
var _landing_x: float = -1.0
## Per seat, in this rally: 1 once it saved the shuttle, 2 once it struck it again after that.
var _comeback := PackedInt32Array([0, 0])
var _last_count: int = 0
var _last_phase: int = -1
var _from: Vector2
var _to: Vector2
var _advanced_on: int = -1


func _ready() -> void:
	if standalone:
		_add_net_front()
		return
	for seat in 2:
		var athlete := BadmintonAthlete.new()
		var look := AvatarLook.new()
		if seat == 1:
			look.set_id(&"hair_style", &"ponytail")
			look.set_id(&"skin", &"skin_medium")
		athlete.setup(art, seat, look)
		athletes.append(athlete)
		add_child(athlete)
	add_child(shuttle_node)
	shuttle_node.draw.connect(_draw_shuttle)
	_add_net_front()
	add_child(fx_node)
	fx_node.draw.connect(_draw_fx)
	audio = VersusAudio.new()
	add_child(audio)
	audio.setup(SOUNDS, 1)


func _add_net_front() -> void:
	net_front.texture = art.part_texture("net_front")
	net_front.region_enabled = true
	net_front.centered = false
	net_front.position = VersusArt.vector(art.part("net_front").get("position", [0, 0]))
	net_front.region_rect = art.part_region("net_front", 0)
	add_child(net_front)


## Seat `seat`'s athlete wears `look` (the player's own, on the campus).
func set_look(seat: int, look: AvatarLook) -> void:
	athletes[seat].setup(art, seat, look)


func bind(model: BadmintonMatch, with_effects: bool, reduced: bool) -> void:
	if sim != null:
		sim.event.disconnect(_on_event)
	sim = model
	sim.event.connect(_on_event)
	effects = with_effects
	reduced_motion = reduced
	shuttle_offset = Vector2.ZERO
	athlete_offsets = [Vector2.ZERO, Vector2.ZERO]
	ticks = 0
	hold = 0
	shake = 0
	flash_ticks = 0
	dust_ticks = 0
	net_shake = 0
	shuttle_frame = 4
	_vane = PI / 2.0
	_vane_turn = 0.0
	_hold_next = 0
	_behind.clear()
	_hop = 0
	_ring = 0
	feathers.clear()
	callout = ""
	callout_note = ""
	callout_age = CALLOUT_TICKS
	trail.clear()
	_hot_trail = 0
	_comeback = PackedInt32Array([0, 0])
	_last_count = 0
	_last_phase = -1
	position = Vector2.ZERO
	if effects:
		audio.start_loops()
	else:
		audio.stop_loops()
	for athlete in athletes:
		athlete.snap()
	_from = sim.shuttle
	_to = sim.shuttle
	advance()


func advance() -> void:
	if hold > 0:
		hold -= 1
		_behind.append(sim.shuttle + shuttle_offset)
		return
	ticks += 1
	shake = maxi(shake - 1, 0)
	position.x = (1 if shake % 2 == 0 else -1) if shake > 0 else 0
	flash_ticks = maxi(flash_ticks - 1, 0)
	dust_ticks = maxi(dust_ticks - 1, 0)
	net_shake = maxi(net_shake - 1, 0)
	var shaken: Array = art.part("net_back").get("shake_frames", [])
	net_frame = 0
	if net_shake > 0 and not shaken.is_empty():
		net_frame = int(shaken[mini((NET_SHAKE_TICKS - net_shake) * shaken.size() / NET_SHAKE_TICKS, shaken.size() - 1)])
	net_front.region_rect = art.part_region("net_front", net_frame)
	_turn_shuttle()
	_ring = maxi(_ring - 1, 0)
	_drift_feathers()
	_hot_trail = maxi(_hot_trail - 1, 0)
	callout_age = mini(callout_age + 1, CALLOUT_TICKS)
	var shuttle := _next_place()
	var cut := _to.distance_to(shuttle) > SNAP_DISTANCE or (sim.phase == Phase.SERVE and _last_phase != Phase.SERVE)
	if cut:
		trail.clear()
	_from = shuttle if cut else _to
	_to = shuttle
	_advanced_on = Engine.get_physics_frames()
	shown_shuttle = shuttle.round()
	if effects and not reduced_motion and sim.phase == Phase.RALLY and sim.velocity.length() > TRAIL_SPEED:
		if trail.is_empty():
			trail.append(_from.round())
		trail.append(shown_shuttle)
		if trail.size() > TRAIL:
			trail.remove_at(0)
	elif not trail.is_empty():
		trail.remove_at(0)
	_landing_x = -1.0
	in_reach = false
	touch_cue = false
	if sim.phase == Phase.RALLY:
		_read_flight()
	_mark_flow()
	for i in athletes.size():
		var reaction: StringName = &""
		if effects and sim.phase in [Phase.POINT, Phase.FINISHED] and sim.point_winner >= 0:
			if practice:
				reaction = &"celebrate" if sim.point_winner == coached_seat and i == coached_seat else &""
			else:
				reaction = &"celebrate" if sim.point_winner == i else &"stun"
		athletes[i].present(sim.players[i], sim.params, reaction, sim.phase == Phase.SERVE and sim.server == i, sim.hit_at, athlete_offsets[i])
	shuttle_node.queue_redraw()
	if fx_node.get_parent() != self:
		fx_node.position = position
	fx_node.queue_redraw()
	queue_redraw()
	hold = _hold_next
	_hold_next = 0


## Where the shuttle is shown this tick: where the match has it, or, after a hitstop, further along what it did then.
func _next_place() -> Vector2:
	var place := sim.shuttle + shuttle_offset
	if _behind.is_empty() or sim.phase == Phase.SERVE:
		_behind.clear()
		return place
	_behind.append(place)
	var step := mini(CATCH_UP, _behind.size())
	place = _behind[step - 1]
	_behind = _behind.slice(step)
	return place


## Turns the cork toward the way the shuttle flies.
func _turn_shuttle() -> void:
	if sim.phase == Phase.SERVE or sim.phase == Phase.COUNTDOWN:
		_vane = PI / 2.0
		_vane_turn = 0.0
	elif sim.velocity.length() > 20.0:
		var off := wrapf(sim.velocity.angle() - _vane, -PI, PI)
		_vane_turn = _vane_turn * VANE_KEEP + off * lerpf(VANE_TURN.x, VANE_TURN.y, minf(sim.velocity.length() / VANE_SPEED, 1.0))
		_vane += _vane_turn
	elif sim.phase != Phase.RALLY or sim.grounded:
		# Down: it lies on its side, the cork where it was heading.
		_vane = 0.0 if cos(_vane) >= 0.0 else PI
		_vane_turn = 0.0
	_hop = maxi(_hop - 1, 0)
	shuttle_frame = BadmintonArt.direction(Vector2.from_angle(_vane))


func _drift_feathers() -> void:
	for feather: Array in feathers:
		feather[2] = int(feather[2]) - 1
		var speed: Vector2 = feather[1]
		# Light as they are, they stop in the air and rock down.
		speed = Vector2(speed.x * 0.86 + sin(float(feather[2]) * 0.35) * 0.12, minf(speed.y * 0.86 + 0.12, 0.8))
		feather[1] = speed
		feather[0] = (feather[0] as Vector2) + speed
	feathers = feathers.filter(func(feather: Array) -> bool: return int(feather[2]) > 0)


## What the flight tells: the mark where it comes down, the ring and the touch's word.
func _read_flight() -> void:
	var flight := sim.forecast()
	var points: PackedVector2Array = flight.points
	if show_landing:
		_landing_x = points[points.size() - 1].x
	if not effects or coached_seat < 0 or flight.dead or sim.last_hitter == coached_seat:
		return
	if show_reach:
		for i in range(sim.params.windup_ticks, mini(sim.params.windup_ticks + sim.params.active_ticks, points.size())):
			in_reach = in_reach or sim.in_reach(coached_seat, points[i])
	var p := sim.players[coached_seat]
	var toward := BadmintonPlayer.Action.RIGHT if p.side > 0 else BadmintonPlayer.Action.LEFT
	var held := p.previous & (BadmintonPlayer.Action.LEFT | BadmintonPlayer.Action.RIGHT)
	if not sim.params.touch_enabled or held != toward or p.airborne() or p.slide_tick > 0:
		return
	for i in mini(TOUCH_CUE_TICKS, points.size()):
		if sim.in_reach(coached_seat, points[i]):
			touch_cue = true
			break


## Between two ticks: the athletes and the shuttle part of the way from the last tick to this one. A frame the view
## did not advance on (paused, hitstop, slow motion) shows the tick as it is.
func _process(_delta: float) -> void:
	if sim == null:
		return
	var fraction := Engine.get_physics_interpolation_fraction() if _advanced_on == Engine.get_physics_frames() else 1.0
	for athlete in athletes:
		athlete.interpolate(fraction)
	var shuttle := _from.lerp(_to, fraction).round()
	if shuttle != shown_shuttle:
		shown_shuttle = shuttle
		shuttle_node.queue_redraw()
	queue_redraw()


## Sounds of the match's flow: a beep per count of the 3-2-1, the whistle at its end and at the last point, and the
## crowd louder in a long rally or at match point.
func _mark_flow() -> void:
	if sim.phase == Phase.COUNTDOWN:
		var count := ceili(sim.countdown_left / 30.0)
		if count != _last_count:
			_last_count = count
			audio.play(&"beep")
	elif _last_phase == Phase.COUNTDOWN:
		audio.play(&"whistle")
	if sim.phase == Phase.FINISHED and _last_phase != Phase.FINISHED and _last_phase >= 0:
		audio.play(&"whistle")
		audio.stop_loops()
	audio.tense = sim.phase != Phase.FINISHED and (sim.rally_hits >= TENSE_RALLY or sim.match_point(0) or sim.match_point(1))
	audio.advance()
	_last_phase = sim.phase


func set_paused(paused: bool) -> void:
	audio.set_paused(paused)


## Shouts `text` over the court at `at` (kept on screen).
func shout(text: String, at: Vector2, colour: Color = Color.WHITE) -> void:
	shouted.emit(text, at, colour)
	callout = text
	callout_note = ""
	callout_at = Vector2(clampf(at.x, 80, BadmintonMatch.WIDTH - 80), clampf(at.y - 26, 64, 230))
	callout_age = 0
	callout_colour = colour


func _on_event(kind: StringName, seat: int) -> void:
	match kind:
		&"swing":
			audio.play(&"swing")
		&"whiff":
			audio.play(&"whiff")
			if effects and seat == coached_seat and WHIFF_WORDS.has(sim.whiff_why):
				shout(WHIFF_WORDS[sim.whiff_why], sim.players[seat].chest(), GREY)
		&"slide":
			audio.play(&"slide")
			dust_ticks = DUST_TICKS
			dust_at = sim.players[seat].feet
		&"tired":
			audio.play(&"tired")
			athletes[seat].flash_tired()
			if effects and seat == coached_seat:
				shout("MỆT!", sim.players[seat].chest(), GREY)
		&"serve":
			_comeback = PackedInt32Array([0, 0])
			audio.play(&"hit", -4.0)
		&"hit":
			_on_hit(seat)
		&"net", &"tape":
			audio.play(&"net")
			if effects:
				shake = maxi(shake, HIT_SHAKE) if not reduced_motion else 0
				net_shake = NET_SHAKE_TICKS if not reduced_motion else 0
				shout("CHẠM LƯỚI!" if kind == &"net" else "CHẠM BĂNG LƯỚI!", Vector2(BadmintonMatch.NET_X, BadmintonMatch.NET_TOP), GREY)
		&"floor":
			audio.play(&"floor")
			dust_ticks = DUST_TICKS
			dust_at = sim.landed_at
			if effects and not reduced_motion:
				_hop = HOP_TICKS
				_hop_height = HOP_HEIGHT
		&"body":
			audio.play(&"floor", 3.0, 0.75)
			if effects:
				flash_ticks = FLASH_TICKS
				flash_at = sim.shuttle.round()
				flash_colour = GOLD
				shake = maxi(shake, HIT_SHAKE) if not reduced_motion else 0
		&"point":
			if not effects:
				return
			var landed_in := sim.point_reason == &"in" or sim.point_reason == &"body"
			var word: String = POINT_WORDS.get(sim.point_reason, "")
			if landed_in and practice:
				landed_in = seat == coached_seat
				word = PRACTICE_IN if landed_in else PRACTICE_MISSED
			elif sim.point_reason == &"in" and _comeback[seat] == 2:
				word = COUNTER_WORD
			audio.play(&"cheer" if landed_in else &"ooh")
			shout(word, Vector2(sim.landed_at.x, 200), GOLD if landed_in else GREY)


func _on_hit(seat: int) -> void:
	if sim.last_shot == &"save":
		_comeback[seat] = 1
		if BadmintonMatch.FLOOR - sim.hit_at.y <= LOW_SAVE:
			# Off the floor: dust, and a short ring over the soft stroke.
			audio.play(&"hit", -5.0, 1.3)
			dust_ticks = DUST_TICKS
			dust_at = sim.hit_at
	elif _comeback[seat] == 1:
		_comeback[seat] = 2
	var smash := sim.last_shot == &"smash" or sim.last_shot == &"jump_smash"
	var perfect := sim.last_grade == Grade.PERFECT
	var force := clampf(inverse_lerp(SOUND_SPEEDS.x, SOUND_SPEEDS.y, sim.hit_speed), 0.0, 1.0)
	audio.play(&"smash" if smash else (&"lift" if sim.last_shot in SOFT_SHOTS else &"hit"), lerpf(-5.0, 1.5, force), lerpf(0.92, 1.08, force))
	if not effects:
		return
	if perfect:
		audio.play(&"perfect")
	flash_ticks = FLASH_TICKS
	flash_at = sim.hit_at.round()
	flash_colour = GOLD if perfect else CHALK
	if smash and perfect:
		shout("ĐẬP CẦU HOÀN HẢO!", sim.hit_at, GOLD)
		_hot_trail = 40
	elif SHOT_WORDS.has(sim.last_shot):
		shout(SHOT_WORDS[sim.last_shot], sim.hit_at, GOLD if perfect else Color.WHITE)
	elif perfect:
		shout("HOÀN HẢO!", sim.hit_at, GOLD)
	elif seat == coached_seat and GRADE_WORDS.has(sim.last_grade):
		shout(GRADE_WORDS[sim.last_grade], sim.hit_at, GREY)
	if smash:
		callout_note = "%d km/h" % roundi(sim.hit_speed * BadmintonParams.KMH_PER_PX)
	if reduced_motion:
		return
	if smash:
		_hold_next = PERFECT_HOLD if perfect else SMASH_HOLD
		shake = SMASH_SHAKE
		_ring = RING_TICKS
		var back := -sim.velocity.normalized()
		for i in FEATHERS * (2 if perfect else 1):
			feathers.append([sim.hit_at, back.rotated((i - 0.5) * 0.7) * (1.6 + 0.5 * i), FEATHER_TICKS - 5 * i])
	else:
		shake = maxi(shake, HIT_SHAKE)


func _draw() -> void:
	# The backdrop, the court and the pavement, back to front.
	for layer: Dictionary in art.court.get("layers", []):
		var sheet := art.texture(str(layer.get("path", "")))
		if sheet == null:
			continue
		var size := VersusArt.vector(layer.get("frame", layer.get("size", [0, 0])))
		var count := int(layer.get("frames", 1))
		var sway := (ticks / TREE_SWAY_TICKS) % count if effects and not reduced_motion else 0
		draw_texture_rect_region(sheet, Rect2(VersusArt.vector(layer.get("position", [0, 0])), size), Rect2(sway * size.x, 0, size.x, size.y))
	var net := art.part("net_back")
	var net_region := art.part_region("net_back", net_frame)
	draw_texture_rect_region(art.part_texture("net_back"), Rect2(VersusArt.vector(net.get("position", [0, 0])), net_region.size), net_region)
	if sim == null:
		return
	if target_zone.x >= 0.0 and target_zone.y > target_zone.x:
		var z_x := roundf(target_zone.x)
		var z_w := roundf(target_zone.y - target_zone.x)
		draw_rect(Rect2(z_x, BadmintonMatch.FLOOR - 4.0, z_w, 8.0), Color(GOLD, 0.28))
		draw_rect(Rect2(z_x, BadmintonMatch.FLOOR - 4.0, z_w, 2.0), GOLD)
		draw_rect(Rect2(z_x, BadmintonMatch.FLOOR - 10.0, 2.0, 14.0), GOLD)
		draw_rect(Rect2(z_x + z_w - 2.0, BadmintonMatch.FLOOR - 10.0, 2.0, 14.0), GOLD)
		draw_line(Vector2(z_x + 1.0, 246.0), Vector2(z_x + 1.0, BadmintonMatch.FLOOR - 10.0), Color(GOLD, 0.45), 1.0)
		draw_line(Vector2(z_x + z_w - 1.0, 246.0), Vector2(z_x + z_w - 1.0, BadmintonMatch.FLOOR - 10.0), Color(GOLD, 0.45), 1.0)
	for athlete in athletes:
		art.draw_part(self, "athlete_shadow", 0, Vector2(athlete.position.x, BadmintonMatch.FLOOR))
	if sim.phase == Phase.RALLY:
		var height := BadmintonMatch.FLOOR - shown_shuttle.y
		var small := int(height > SHADOW_HEIGHTS[0]) + int(height > SHADOW_HEIGHTS[1])
		art.draw_part(self, "shuttle_shadow", small, Vector2(shown_shuttle.x, BadmintonMatch.FLOOR))
		if _landing_x >= 0.0:
			art.draw_part(self, "fx_mark", 0, Vector2(_landing_x, BadmintonMatch.FLOOR + 1), GOLD)


func _draw_shuttle() -> void:
	if sim == null:
		return
	# The trail runs up to the shuttle as it is drawn now, not to where this tick ends.
	for i in range(1, trail.size()):
		var strength := float(i) / (trail.size() - 1)
		var end := trail[i] if i < trail.size() - 1 else shown_shuttle
		shuttle_node.draw_line(trail[i - 1], end, Color(GOLD if _hot_trail > 0 else CHALK, 0.5 * strength), 1.0 + roundf(2.0 * strength))
	for feather: Array in feathers:
		var tint := Color(Color.WHITE, minf(int(feather[2]) / 10.0, 1.0))
		var lean := Vector2(2, 1) if int(feather[2]) / 6 % 2 == 0 else Vector2(1, 2)
		shuttle_node.draw_rect(Rect2((feather[0] as Vector2).round(), lean), tint)
	if _ring > 0:
		var grown := float(RING_TICKS - _ring) / RING_TICKS
		shuttle_node.draw_arc(flash_at, lerpf(8.0, 26.0, grown), 0.0, TAU, 32, Color(flash_colour, 0.8 * (1.0 - grown)), 2.0)
	if dust_ticks > 0:
		art.draw_part(shuttle_node, "fx_dust", (DUST_TICKS - dust_ticks) * 4 / DUST_TICKS, Vector2(dust_at.x, BadmintonMatch.FLOOR))
	var at := shown_shuttle
	if _hop > 0:
		at.y -= roundf(sin(PI * float(HOP_TICKS - _hop) / HOP_TICKS) * _hop_height)
	if at.y < TOP:
		# Off the top: an arrow under the HUD shows where it is.
		art.draw_part(shuttle_node, "fx_arrow", 0, Vector2(at.x, TOP + 2))
	else:
		# Feathers as pale as the building behind: a dark rim keeps them apart.
		for rim: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			art.draw_part(shuttle_node, "shuttle", shuttle_frame, at + rim, Color.BLACK)
		art.draw_part(shuttle_node, "shuttle", shuttle_frame, at)
		if in_reach:
			shuttle_node.draw_arc(at, 9.0, 0.0, TAU, 24, INK, 3.0)
			shuttle_node.draw_arc(at, 9.0, 0.0, TAU, 24, GOLD, 1.0)
	if flash_ticks > 0:
		art.draw_part(shuttle_node, "fx_hit", (FLASH_TICKS - flash_ticks) * 4 / FLASH_TICKS, flash_at, flash_colour)


func _draw_fx() -> void:
	var font := ThemeDB.fallback_font
	var theme := ThemeDB.get_project_theme()
	if theme != null and theme.default_font != null:
		font = theme.default_font
	if target_zone.x >= 0.0 and not target_label.is_empty():
		var z_w := font.get_string_size(target_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var z_cx := clampf((target_zone.x + target_zone.y) * 0.5, z_w * 0.5 + 8.0, BadmintonMatch.WIDTH - z_w * 0.5 - 8.0)
		var z_at := Vector2(z_cx - z_w * 0.5, 240.0).round()
		fx_node.draw_string_outline(font, z_at, target_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, 4, INK)
		fx_node.draw_string(font, z_at, target_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, GOLD)
	if touch_cue and callout_age >= CALLOUT_TICKS / 2:
		var cue_width := font.get_string_size(TOUCH_CUE, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var cue_at := (sim.players[coached_seat].chest() - Vector2(cue_width * 0.5, TOUCH_CUE_LIFT)).round()
		fx_node.draw_string_outline(font, cue_at, TOUCH_CUE, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, 4, INK)
		fx_node.draw_string(font, cue_at, TOUCH_CUE, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, CHALK)
	if callout.is_empty() or callout_age >= CALLOUT_TICKS:
		return
	var grow := 2.0 if reduced_motion or callout_age >= 2 else 1.0
	var fade := clampf((CALLOUT_TICKS - callout_age) / 15.0, 0.0, 1.0)
	var size := 10
	var width := font.get_string_size(callout, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	# Whole on the screen, however long.
	var half := width * grow * 0.5 + 6.0
	var middle := Vector2(clampf(callout_at.x, half, BadmintonMatch.WIDTH - half), callout_at.y).round()
	fx_node.draw_set_transform(middle, 0, Vector2(grow, grow))
	var origin := Vector2(-width * 0.5, 0).round()
	fx_node.draw_string_outline(font, origin, callout, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(INK, fade))
	fx_node.draw_string(font, origin, callout, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(callout_colour, fade))
	fx_node.draw_set_transform(Vector2.ZERO)
	if not callout_note.is_empty():
		var note_width := font.get_string_size(callout_note, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var under := (middle + Vector2(-note_width * 0.5, 14.0)).round()
		fx_node.draw_string_outline(font, under, callout_note, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(INK, fade))
		fx_node.draw_string(font, under, callout_note, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(CHALK, fade))
