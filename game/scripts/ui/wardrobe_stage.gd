class_name WardrobeStage
extends Control
## The wardrobe's preview stage: a room backdrop with a wooden platform, the player's paperdoll at ×5 with its name tag,
## facing front until the player turns it, and a short celebration when something is worn (the doll faces front, hops
## 4 px and pixel sparkles burst around it). Only a view: the WardrobeScreen tells it the look and asks it to turn or celebrate. Drawn on whole pixels in the UI palette, no alpha.
## In Thể thao (set_sport; character sync S2) the platform holds the look's side-view athlete at ×2 instead, as it plays
## the minigames (AthleteFigure), and it does not turn.

const SCALE := 5
const SIZE := Vector2(176, 270)
const FLOOR_Y := 196
## Where the platform's top sits, and the doll's root (its sheet origin, 8 rows above the frame's bottom).
const PLATFORM_Y := 236
const DOLL_ROOT := Vector2(88, PLATFORM_Y + 4 - 8 * SCALE)
## The athlete's scale, around its feet.
const ATHLETE_SCALE := 2
## The athlete is taller than the doll: the name tag sits this much higher over it.
const SPORT_TAG_LIFT := 12.0
const TAG_Y := DOLL_ROOT.y - Paperdoll.HEAD_TOP * SCALE - 2
const CELEBRATE_SECONDS := 0.4
const HOP_PX := 4.0
const SPARKLES := 8
const TURN_ORDER := CharacterScreen.TURN_ORDER
const PAPERDOLL := preload("res://scenes/characters/paperdoll.tscn")
const OVERHEAD := preload("res://scenes/ui/overhead_labels.tscn")
const WALL := Color("dfbf8a")
const WALL_LINE := Color("c49a6c")
const HALO := Color("eee5cf")
const FLOOR := Color("987051")
const FLOOR_LINE := Color("674c3b")
const PLATFORM_TOP := Color("c49a6c")
const PLATFORM_EDGE := Color("674c3b")
const SPARK_A := Color("fbfcff")
const SPARK_B := Color("e5ac69")

var _turn := 0
var _celebrate_left := 0.0
var _figure: Node2D
var _doll: Paperdoll
var _tag: OverheadLabels
var _fx: Control
var _hop: Tween
var _athlete: AthleteFigure
var _look := AvatarLook.new()
## The platform shows the minigame athlete instead of the paperdoll.
var sport := false


func _init() -> void:
	custom_minimum_size = SIZE
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_PASS
	_figure = Node2D.new()
	_figure.name = "Figure"
	add_child(_figure)
	_doll = PAPERDOLL.instantiate() as Paperdoll
	_doll.scale = Vector2.ONE * SCALE
	_doll.position = DOLL_ROOT
	_figure.add_child(_doll)
	_tag = OVERHEAD.instantiate() as OverheadLabels
	_tag.position = Vector2(DOLL_ROOT.x, TAG_Y)
	_figure.add_child(_tag)
	_athlete = AthleteFigure.new()
	_athlete.name = "Athlete"
	_athlete.visible = false
	_athlete.outfit = true
	_athlete.feet_margin = SIZE.y - (PLATFORM_Y + 4)
	_athlete.size = SIZE
	_athlete.scale = Vector2.ONE * ATHLETE_SCALE
	_athlete.pivot_offset = Vector2(DOLL_ROOT.x, PLATFORM_Y + 4)
	_figure.add_child(_athlete)
	_fx = Control.new()
	_fx.name = "Sparkles"
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fx.draw.connect(_draw_sparkles)
	add_child(_fx)


func doll() -> Paperdoll:
	return _doll


func tag() -> OverheadLabels:
	return _tag


## Shows a look with the name tag (name, year badge, title over the name; "" for none).
func show_look(look: AvatarLook, display_name: String, year: int, title_text: String) -> void:
	_look = look.duplicate_look()
	if sport:
		_athlete.show_look(_look, 0)
	_doll.apply(look)
	_doll.set_facing(facing())
	_tag.set_display_name(display_name)
	_tag.set_year(year)
	_tag.set_title(title_text)


func athlete() -> AthleteFigure:
	return _athlete


## Thể thao (true): the athlete on the platform instead of the paperdoll; the name tag stays.
func set_sport(on: bool) -> void:
	sport = on
	_doll.visible = not on
	_athlete.visible = on
	_tag.position.y = TAG_Y - (SPORT_TAG_LIFT if on else 0.0)
	if on:
		_athlete.show_look(_look, 0)


func facing() -> StringName:
	return TURN_ORDER[_turn]


## The player turns the doll one quarter (`step` ±1).
func turn(step: int) -> void:
	_set_turn(_turn + step)


## Faces front (when the screen opens).
func reset() -> void:
	_set_turn(0)


## Something was just worn: face front, hop and sparkle.
func celebrate() -> void:
	_set_turn(0)
	_celebrate_left = CELEBRATE_SECONDS
	if _hop != null:
		_hop.kill()
	if is_inside_tree():
		_hop = create_tween()
		_hop.tween_method(_hop_to, 0.0, HOP_PX, CELEBRATE_SECONDS * 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_hop.tween_method(_hop_to, HOP_PX, 0.0, CELEBRATE_SECONDS * 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_fx.queue_redraw()


func is_celebrating() -> bool:
	return _celebrate_left > 0.0


func _process(delta: float) -> void:
	if _celebrate_left > 0.0:
		_celebrate_left = maxf(_celebrate_left - delta, 0.0)
		_fx.queue_redraw()


func _set_turn(value: int) -> void:
	_turn = posmod(value, TURN_ORDER.size())
	_doll.set_facing(facing())


func _hop_to(height: float) -> void:
	_figure.position.y = -roundf(height)


func _draw() -> void:
	var width := int(SIZE.x)
	draw_rect(Rect2(0, 0, width, FLOOR_Y), WALL)
	for x in range(8, width, 16):
		draw_rect(Rect2(x, 0, 1, FLOOR_Y), WALL_LINE)
	# A stepped halo behind the doll (no alpha): rows of a circle around the chest.
	_ellipse(Vector2(DOLL_ROOT.x, 136), 64, 64, HALO, FLOOR_Y)
	draw_rect(Rect2(0, FLOOR_Y, width, SIZE.y - FLOOR_Y), FLOOR)
	draw_rect(Rect2(0, FLOOR_Y, width, 2), FLOOR_LINE)
	for y in [FLOOR_Y + 16, FLOOR_Y + 40]:
		draw_rect(Rect2(0, y, width, 1), FLOOR_LINE)
	_ellipse(Vector2(DOLL_ROOT.x, PLATFORM_Y + 4), 52, 10, PLATFORM_EDGE)
	_ellipse(Vector2(DOLL_ROOT.x, PLATFORM_Y), 52, 10, PLATFORM_TOP)
	_ellipse(Vector2(DOLL_ROOT.x, PLATFORM_Y + 1), 26, 5, PLATFORM_EDGE)
	UiMarks.draw_frame(self, Rect2(Vector2.ZERO, SIZE), FLOOR_LINE)


## A filled ellipse made of whole-pixel rows (optionally cut at `max_y`).
func _ellipse(centre: Vector2, rx: int, ry: int, colour: Color, max_y: int = 100000) -> void:
	for dy in range(-ry, ry + 1):
		var y := int(centre.y) + dy
		if y >= max_y:
			break
		var half := int(roundf(rx * sqrt(maxf(1.0 - float(dy * dy) / float(ry * ry), 0.0))))
		draw_rect(Rect2(int(centre.x) - half, y, half * 2, 1), colour)


func _draw_sparkles() -> void:
	if _celebrate_left <= 0.0:
		return
	var t := 1.0 - _celebrate_left / CELEBRATE_SECONDS
	var radius := roundf(lerpf(28.0, 64.0, t))
	var centre := Vector2(DOLL_ROOT.x, DOLL_ROOT.y - 56 + _figure.position.y)
	for i in SPARKLES:
		var angle := TAU * float(i) / SPARKLES + 0.4
		var at := (centre + Vector2(cos(angle), sin(angle) * 0.8) * radius).round()
		var colour := SPARK_A if i % 2 == 0 else SPARK_B
		var arm := 3 if t < 0.4 else (2 if t < 0.75 else 1)
		_fx.draw_rect(Rect2(at.x - arm, at.y, arm * 2 + 1, 1), colour)
		_fx.draw_rect(Rect2(at.x, at.y - arm, 1, arm * 2 + 1), colour)
