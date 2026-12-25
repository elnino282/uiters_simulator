class_name FootballAthlete
extends Node2D
## One athlete on the pitch. Standing, running and jumping use the shared basketball athlete sheets (VersusArt); the
## football moves (FootballPlayer.move) and running with the ball use the football sheets of the same rig
## (FootballArt). Kicks follow the swing: wind-up until the boot can strike, contact while it can, then follow-through
## and recovery. An overhead kick also turns the whole athlete back about the hips. Headers and traps play through.
## Running is paced by the ground covered (one frame per RUN_STRIDE), its own clock per athlete; a jump shows the
## crouch, the rise, the fall and the landing from the jump itself. The pitch view slides the athlete between ticks
## (interpolate()) so the motion stays smooth on screens faster than the 60 Hz match.

## Ticks per frame of a header or trap.
const TOUCH_FRAME_TICKS := 4
## How far back an overhead kick turns the athlete, per frame of the move (degrees).
const BICYCLE_TURN := [30.0, 75.0, 60.0, 20.0]
const HIP := Vector2(0, -26)
## Ground covered per run frame (px): the stride, so the feet keep pace with the ground at any speed.
const RUN_STRIDE := 20.0
## Ticks the run with the ball keeps showing after the ball leaves the feet (no flicker between the two runs).
const RUN_BALL_HOLD := 8
## Airborne ticks drawn as the take-off crouch, and the height under which a falling jump shows the landing.
const TAKEOFF_TICKS := 3
const LANDING_HEIGHT := 24.0
## A step longer than this is a jump cut (kick-off, a reset): the view does not slide across it.
const SNAP_DISTANCE := 40.0

var art: VersusArt
var moves_art: FootballArt
var sheets: Array[Sprite2D] = []
var move_sheets: Array[Sprite2D] = []
var headgear: Array[Dictionary] = []
var stance: StringName
var frame: int
var card: bool
var head_offset: Vector2
var right_jersey: Array[Texture2D] = []
var left_jersey: Array[Texture2D] = []
## Where the athlete stood on the previous tick and stands now; the view draws in between (interpolate()).
var from_position: Vector2
var to_position: Vector2
var _stride: float = 0.0
var _clock: int = 0
var _air_ticks: int = 0
var _run_ball_left: int = 0
var _placed: bool = false
var _runner_facing := 1
var _catch_ticks := 0


func setup(assets: VersusArt, seat: int, look: AvatarLook) -> void:
	art = assets
	moves_art = FootballArt.new()
	scale.x = 1 if seat == 0 else -1
	for set_art: VersusArt in [art, moves_art]:
		var textures := set_art.athlete_layers(seat, look.get_id(&"hair_style"), false)
		right_jersey.append(textures[1])
		left_jersey.append(set_art.athlete_layers(seat, look.get_id(&"hair_style"), true)[1])
		var layers: Array[Sprite2D] = sheets if set_art == art else move_sheets
		for i in textures.size():
			var layer := Sprite2D.new()
			layer.texture = textures[i]
			layer.region_enabled = true
			layer.centered = false
			layer.show_behind_parent = true
			layer.position = -set_art.origin()
			layer.material = VersusArt.swap_material(look)
			if i == 1:
				var from := PackedColorArray([Color("914b4b"), Color("c46c56"), Color("ec8a6e"), Color("eee5cf")])
				var to := PackedColorArray([Color("0f2c96"), Color("0954d3"), Color("7fa0e6"), Color("eee5cf")])
				if seat == 1:
					from = PackedColorArray([Color("eee5cf"), Color("365b3d"), Color("527a49"), Color("71936b")])
					to = PackedColorArray([Color("35566b"), Color("558999"), Color("eee5cf"), Color.WHITE])
				layer.material.set_shader_parameter(&"skin_from", from)
				layer.material.set_shader_parameter(&"skin_to", to)
			layers.append(layer)
			add_child(layer)
	for entry: Array in VersusArt.headgear_entries(look):
		var hg := Sprite2D.new()
		hg.texture = entry[0] as Texture2D
		hg.centered = false
		hg.show_behind_parent = true
		add_child(hg)
		headgear.append({"sprite": hg, "entry": entry})


## `offset`: a draw-only shift from where the match has the player (FootballMatchClient.own_offset).
func present(p: FootballPlayer, _ticks: int, reaction: StringName, ball: Vector2, offset: Vector2 = Vector2.ZERO) -> void:
	scale.x = p.facing
	stance = reaction
	frame = 0
	_clock += 1
	var airborne := p.feet.y < FootballMatch.FLOOR
	_air_ticks = _air_ticks + 1 if airborne else 0
	if not airborne:
		_stride += absf(p.velocity.x) * FootballMatch.DT
	if stance.is_empty():
		stance = _move_stance(p, ball)
	if stance.is_empty():
		if airborne:
			stance = &"jump"
			frame = _jump_frame(p)
		elif absf(p.velocity.x) > 5:
			stance = &"run"
			frame = int(_stride / RUN_STRIDE) % int(art.anim(stance).get("count", 1))
		else:
			stance = &"idle"
			var idle := art.anim(stance)
			frame = int(_clock * float(idle.get("fps", 5)) / 60.0) % int(idle.get("count", 1))
	elif not reaction.is_empty():
		var shown_anim := (moves_art if moves_art.has_anim(stance) else art).anim(stance)
		frame = int(_clock * float(shown_anim.get("fps", 8)) / 60.0) % int(shown_anim.get("count", 1))
	_show_pose(p.facing)
	# An overhead kick turns the athlete back about the hips (counter-clockwise when facing right).
	var turn := 0.0
	if stance == &"bicycle":
		turn = -deg_to_rad(BICYCLE_TURN[clampi(frame, 0, BICYCLE_TURN.size() - 1)]) * p.facing
	rotation = turn
	from_position = to_position
	to_position = p.feet + offset + HIP - HIP.rotated(turn)
	if not _placed or from_position.distance_to(to_position) > SNAP_DISTANCE:
		from_position = to_position
		_placed = true
	position = to_position.round()
	card = reaction == &"celebrate"
	queue_redraw()


## The football stance and frame for what the player is doing, or empty for the shared poses.
func _move_stance(p: FootballPlayer, ball: Vector2) -> StringName:
	if p.move in FootballPlayer.KICKS and p.swing > 0:
		# Wind-up until the boot can strike, contact while it can, then follow-through and recovery.
		if p.move_age == 0 or p.swing > 8:
			frame = 0
		elif p.can_strike():
			frame = 1
		elif p.swing >= 3:
			frame = 2
		else:
			frame = 3
		return p.move
	if p.move in [&"header", &"trap_chest", &"trap_thigh"]:
		frame = mini(p.move_age / TOUCH_FRAME_TICKS, int(moves_art.anim(p.move).get("count", 1)) - 1)
		return p.move
	var ahead := (ball.x - p.feet.x) * signf(p.velocity.x)
	var running := p.feet.y >= FootballMatch.FLOOR and absf(p.velocity.x) > 5
	if (running and ball.y >= FootballMatch.FLOOR - FootballMatch.BALL - 2 and ahead > 0
			and ahead < FootballMatch.BODY + FootballMatch.BALL + 30):
		_run_ball_left = RUN_BALL_HOLD
	else:
		_run_ball_left = maxi(_run_ball_left - 1, 0)
	if running and _run_ball_left > 0:
		# The same stride as the plain run, so switching between the two keeps the legs in step.
		frame = int(_stride / RUN_STRIDE) % int(moves_art.anim(&"run_ball").get("count", 1))
		return &"run_ball"
	return &""


## The jump frame from the jump itself: the crouch at take-off, rising, falling, and the landing just above the grass.
func _jump_frame(p: FootballPlayer) -> int:
	if _air_ticks <= TAKEOFF_TICKS:
		return 0
	if p.velocity.y < 0.0:
		return 1
	if FootballMatch.FLOOR - p.feet.y < LANDING_HEIGHT:
		return 3
	return 2


## Keeps `sprite` (the glasses) right under `hair` in the draw order: the shown layer set changes between the
## basketball and the football sheets.
func _tuck_under(sprite: Sprite2D, hair: Sprite2D) -> void:
	var at := sprite.get_index()
	var hair_at := hair.get_index()
	if at != hair_at - 1:
		move_child(sprite, hair_at if at > hair_at else hair_at - 1)


## The next tick starts from where the athlete stands (a new match or drill: no slide from the old spot).
func snap() -> void:
	_placed = false


## Draws the athlete `fraction` of the way from the last tick's spot to this tick's (whole pixels).
func interpolate(fraction: float) -> void:
	position = from_position.lerp(to_position, clampf(fraction, 0.0, 1.0)).round()


func _draw() -> void:
	if card:
		draw_rect(Rect2(head_offset + Vector2(14, -19), Vector2(12, 9)), Color("222034"))
		draw_rect(Rect2(head_offset + Vector2(15, -18), Vector2(10, 7)), Color("eee5cf"))
		draw_rect(Rect2(head_offset + Vector2(16, -17), Vector2(3, 4)), Color("0954d3"))


func _show_pose(facing: int) -> void:
	var football := moves_art.has_anim(stance)
	var shown: VersusArt = moves_art if football else art
	var region := shown.frame_region(stance, frame)
	for k in sheets.size():
		sheets[k].visible = not football
		move_sheets[k].visible = football
	var layers := move_sheets if football else sheets
	for sprite in layers:
		sprite.region_rect = region
	layers[1].texture = (right_jersey if facing > 0 else left_jersey)[1 if football else 0]
	head_offset = shown.anchor(stance, &"head", frame)
	var tilt := shown.tilt(stance, frame)
	for gear in headgear:
		var sprite := gear.sprite as Sprite2D
		sprite.position = VersusArt.headgear_position(gear.entry, head_offset, tilt)
		if not bool(gear.entry[1]):
			_tuck_under(sprite, layers[layers.size() - 1])


## On the team pitch the match supplies ground positions in two dimensions.
func show_runner(point: Vector2, attack: int, carrying: bool, kick: int, cheering: bool,
		keeper: bool = false) -> void:
	var delta := point - to_position if _placed else Vector2.ZERO
	if not _placed or delta.length() > SNAP_DISTANCE:
		delta = Vector2.ZERO
		_runner_facing = attack
	# Backpedalling towards a post must never turn a keeper towards the net.
	if keeper:
		_runner_facing = attack
	elif absf(delta.x) > 0.2:
		_runner_facing = int(signf(delta.x))
	_catch_ticks = _catch_ticks + 1 if keeper and carrying else 0
	scale = Vector2(_runner_facing, 1) * 0.5
	_placed = true
	to_position = point
	position = point.round()
	_clock += 1
	_stride += delta.length()
	stance = &"idle"
	frame = int(_clock / 12.0) % 4
	if cheering:
		stance = &"celebrate"
		frame = int(_clock / 8.0) % 4
	elif _catch_ticks > 0:
		# Reach out, then tuck the ball in against the chest.
		stance = &"steal" if _catch_ticks <= 7 else &"fake"
		frame = 1 if _catch_ticks <= 7 else 0
	elif keeper and kick > 0:
		stance = &"steal"
		frame = 1 if kick >= 3 else 2
	elif kick > 0:
		stance = &"kick_drive"
		frame = clampi(4 - ceili(kick / 2.0), 0, 3)
	elif delta.length_squared() > 0.01:
		stance = &"run_ball" if carrying else &"run"
		frame = int(_stride / 8.0) % 6
	_show_pose(_runner_facing)
