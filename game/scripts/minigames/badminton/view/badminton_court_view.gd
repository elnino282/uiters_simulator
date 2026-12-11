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
const SHOT_WORDS := {&"smash": "ĐẬP CẦU!", &"jump_smash": "ĐẬP CẦU!", &"save": "CỨU CẦU!", &"drop": "BỎ NHỎ!"}
const POINT_WORDS := {&"in": "ĂN ĐIỂM!", &"out": "RA NGOÀI!", &"net": "MẮC LƯỚI!", &"short": "KHÔNG QUA LƯỚI!",
		&"under": "CHUI GẦM LƯỚI!", &"fault": "GIAO CẦU NGẮN!"}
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
## A step of the shuttle longer than this is a cut (a new point): the view does not slide across it.
const SNAP_DISTANCE := 60.0
## Ticks the spark of a stroke, the dust of a landing and the net's shake last, and a frame of the swaying trees.
const FLASH_TICKS := 8
const DUST_TICKS := 12
const NET_SHAKE_TICKS := 12
const TREE_SWAY_TICKS := 60
## Heights above the floor from which the shuttle's shadow is the mid and the small one.
const SHADOW_HEIGHTS: Array[float] = [70.0, 160.0]
## Hitstop (the view holds while the match runs on) and shake, by how hard the stroke is.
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
## Which of the shuttle's frames is on show (the way it flies; cork down in the hand).
var shuttle_frame: int = 4
var _hot_trail: int = 0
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
	callout = ""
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
	if sim.phase == Phase.SERVE:
		shuttle_frame = 4
	elif sim.phase == Phase.RALLY and sim.velocity.length() > 20.0:
		shuttle_frame = BadmintonArt.direction(sim.velocity)
	_hot_trail = maxi(_hot_trail - 1, 0)
	callout_age = mini(callout_age + 1, CALLOUT_TICKS)
	var shuttle := sim.shuttle + shuttle_offset
	_from = _to if _to.distance_to(shuttle) <= SNAP_DISTANCE else shuttle
	_to = shuttle
	_advanced_on = Engine.get_physics_frames()
	shown_shuttle = shuttle.round()
	if effects and not reduced_motion and sim.phase == Phase.RALLY and sim.velocity.length() > TRAIL_SPEED:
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
	fx_node.queue_redraw()
	queue_redraw()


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
		&"point":
			if not effects:
				return
			var landed_in := sim.point_reason == &"in"
			var word: String = POINT_WORDS.get(sim.point_reason, "")
			if landed_in and practice:
				landed_in = seat == coached_seat
				word = PRACTICE_IN if landed_in else PRACTICE_MISSED
			elif landed_in and _comeback[seat] == 2:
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
	audio.play(&"smash" if smash else (&"lift" if sim.last_shot in [&"lift", &"save", &"drop"] else &"hit"))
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
	if reduced_motion:
		return
	if smash:
		hold = PERFECT_HOLD if perfect else SMASH_HOLD
		shake = SMASH_SHAKE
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
	for i in trail.size():
		var strength := float(i + 1) / trail.size()
		var side := 1.0 + roundf(2.0 * strength)
		shuttle_node.draw_rect(Rect2((trail[i] - Vector2(side, side) * 0.5).round(), Vector2(side, side)), Color(GOLD if _hot_trail > 0 else CHALK, 0.45 * strength))
	if dust_ticks > 0:
		art.draw_part(shuttle_node, "fx_dust", (DUST_TICKS - dust_ticks) * 4 / DUST_TICKS, Vector2(dust_at.x, BadmintonMatch.FLOOR))
	var at := shown_shuttle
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
	if touch_cue and callout_age >= CALLOUT_TICKS / 2:
		var cue_width := font.get_string_size(TOUCH_CUE, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var cue_at := (sim.players[coached_seat].chest() - Vector2(cue_width * 0.5, TOUCH_CUE_LIFT)).round()
		fx_node.draw_string_outline(font, cue_at, TOUCH_CUE, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, 4, INK)
		fx_node.draw_string(font, cue_at, TOUCH_CUE, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, CHALK)
	if callout.is_empty() or callout_age >= CALLOUT_TICKS:
		return
	var grow := 2.0 if reduced_motion else lerpf(1.2, 2.0, minf(callout_age / 6.0, 1.0))
	var fade := clampf((CALLOUT_TICKS - callout_age) / 15.0, 0.0, 1.0)
	var size := 10
	var width := font.get_string_size(callout, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	fx_node.draw_set_transform(callout_at.round(), 0, Vector2(grow, grow))
	var origin := Vector2(-width * 0.5, 0).round()
	fx_node.draw_string_outline(font, origin, callout, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(INK, fade))
	fx_node.draw_string(font, origin, callout, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(callout_colour, fade))
	fx_node.draw_set_transform(Vector2.ZERO)
