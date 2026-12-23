class_name AthleteView
extends Node2D
## One athlete of the side-view versus match on screen (G8R, PD-059; art v02). It only reads an AthleteState and
## the pose MatchSim.pose_of() names; changing the art never touches the simulation. This node sits on the feet:
## (x, floor_y − z) through VersusArt.to_screen(), on whole pixels.
## The figure is three layer sheets (body → jersey → hair) of athlete_v02_frames.json, recoloured to the player's
## AvatarLook by the paperdoll's palette swap. Frames face right; facing left mirrors the sprite and wears the jersey's
## `left` sheet (its number pre-flipped). VersusFeel.pose_anims maps each pose to an animation and how its frames
## advance: looping at the sheet's fps on the view clock, by the action's tick (so a shot's dip and release, a
## lunge's reach and a dunk's slam happen on the simulation's ticks), or by the jump. Over the head: the name tag,
## and the stun stars while stunned. The ball's place in the hands comes from the frame's `hand` anchor.

const PANEL := Color("eee5cf")
const TEAM_COLOURS: Array[Color] = [Color("c46c56"), Color("527a49")]
## The skull's half height in the v02 frames: the top of the head is this far above the `head` anchor.
const HEAD_RADIUS := 21.0
const TAG_HEIGHT := 13.0
const TAG_PADDING := 3.0
const TAG_BASELINE := 11.0
## Gap between the top of the head and the name tag (the shot meter sits above the tag).
const TAG_GAP := 3.0
const STARS_GAP := 6.0
## G8T-3: the stamina bar under the name tag (inner size), its colours when too low to dash and when a dash was refused.
const STAMINA_SIZE := Vector2(28, 2)
const INK := Color("222034")
const STAMINA_LOW := Color("8b8b8b")
const STAMINA_TIRED := Color("c42d2d")
## How long the bar flashes red after a refused dash.
const TIRED_TICKS := 20

var state: AthleteState
var art: VersusArt
var feel: VersusFeel
## The pose MatchSim.pose_of() gives for this athlete now (set by the screen each tick).
var pose: StringName = &"idle"
var display_name: String = ""
## The player's own athlete (the shot meter is drawn for it).
var is_local: bool = false
## View ticks this athlete has been drawn (the clock of looping animations; it stops during a hitstop).
var view_ticks: int = 0
## Sideways nudge of the name tag so it does not cover the other athlete's (the screen sets it).
var tag_shift: float = 0.0
## Stamina of the match (MatchParams), for the bar; the screen sets them.
var stamina_max: float = 100.0
var dash_cost: float = 35.0
## View ticks the stamina bar still flashes red (a dash was refused for want of stamina).
var tired_ticks: int = 0
var _look: AvatarLook = AvatarLook.new()
## The look's glasses and hat overlays ([texture, over_hair]); held here so their textures outlive each `_draw`.
var _headgear: Array[Array] = []


func setup(athlete: AthleteState, versus_art: VersusArt, versus_feel: VersusFeel, look: AvatarLook) -> void:
	state = athlete
	art = versus_art
	feel = versus_feel
	_look = look
	_headgear = VersusArt.headgear_entries(look)
	material = VersusArt.swap_material(look)
	refresh()


func look() -> AvatarLook:
	return _look


## Moves the node to the athlete's feet and redraws it; called once per view tick.
func refresh() -> void:
	tired_ticks = maxi(tired_ticks - 1, 0)
	position = art.to_screen(state.pos.x, state.z).round()
	queue_redraw()


func mirrored() -> bool:
	return state.facing.x < 0.0


## [animation, frame index] shown for the pose now.
func current_frame() -> Array:
	var entry: Dictionary = feel.pose_anims.get(pose, feel.pose_anims.get(&"idle", {}))
	var anim_name := StringName(entry.get("anim", &"idle"))
	var frames: Array = entry.get("frames", [0])
	var at := 0
	match StringName(entry.get("clock", &"loop")):
		&"ticks":
			var ticks: Array = entry.get("ticks", [0])
			for i in mini(ticks.size(), frames.size()):
				if state.action_tick >= int(ticks[i]):
					at = i
		&"air":
			if state.action_tick < feel.takeoff_ticks:
				at = 0
			elif state.vz > 0.0:
				at = 1
			elif state.z < feel.landing_height:
				at = 3
			else:
				at = 2
		_:
			at = int(view_ticks * float(art.anim(anim_name).get("fps", 8)) / 60.0) % frames.size()
	return [anim_name, int(frames[mini(at, frames.size() - 1)])]


## A frame point ("hand", "head") of the shown frame on the screen, mirrored with the sprite.
func anchor_point(kind: String) -> Vector2:
	var shown := current_frame()
	var point := art.anchor(shown[0], kind, shown[1])
	if mirrored():
		point.x = -point.x
	return position + point


## Where the held ball's centre is drawn now: at the hand, or bouncing between the hand and the floor in time with
## the dribble.
func ball_point(ball_radius: float) -> Vector2:
	var hand := anchor_point("hand")
	var phase := dribble_phase()
	if phase < 0.0:
		return hand
	var lowest := art.floor_y() - ball_radius
	return Vector2(hand.x, lerpf(lowest, hand.y, absf(cos(phase * PI))))


## Where the dribbled ball is in its bounce: 0 at the hand, 0.5 on the floor, towards 1 back up; -1 when not dribbling.
func dribble_phase() -> float:
	if pose != &"dribble":
		return -1.0
	var entry := art.anim(current_frame()[0])
	var count := maxf(float(entry.get("count", 6)), 1.0)
	var cycle := fmod(view_ticks * float(entry.get("fps", 12)) / 60.0, count) / count
	return fmod(cycle * feel.dribble_bounces, 1.0)


## The top of the head on the screen (the shot meter and the tag go above it).
func head_top() -> Vector2:
	return anchor_point("head") - Vector2(0.0, HEAD_RADIUS)


func _draw() -> void:
	if state == null or art == null:
		return
	var shown := current_frame()
	var region := art.frame_region(shown[0], shown[1])
	var origin := art.origin()
	var mirror := mirrored()
	if mirror:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1.0, 1.0))
	# Body and jersey, the glasses, the hair, the hat (the glasses' arm tucks under the hair).
	var head := art.anchor(shown[0], "head", shown[1])
	var tilt := art.tilt(shown[0], shown[1])
	var sheets := art.athlete_layers(state.team, _look.get_id(&"hair_style"), mirror)
	for i in sheets.size():
		if i == sheets.size() - 1:
			VersusArt.draw_headgear(self, _headgear, head, tilt, false)
		draw_texture_rect_region(sheets[i], Rect2(-origin, region.size), region)
	VersusArt.draw_headgear(self, _headgear, head, tilt, true)
	draw_set_transform(Vector2.ZERO)
	if pose == &"stun":
		_draw_stars(head_top() - position - Vector2(0.0, STARS_GAP))
	if not display_name.is_empty():
		_draw_stamina(stamina_rect())


func _draw_stars(centre: Vector2) -> void:
	var sheet := art.part_texture("fx_stun_stars")
	if sheet == null:
		return
	var entry := art.part("fx_stun_stars")
	var region := art.part_region("fx_stun_stars", int(view_ticks * feel.stars_fps / 60.0))
	draw_texture_rect_region(sheet, Rect2((centre - VersusArt.vector(entry.get("centre", [12, 4]))).round(), region.size), region)


## The name tag on the screen: centred over the head (moved `tag_shift` px sideways), its bottom TAG_GAP above it.
func tag_rect() -> Rect2:
	var width := _font().get_string_size(display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size()).x + TAG_PADDING * 2.0
	var base := head_top() + Vector2(tag_shift, -TAG_GAP)
	return Rect2(roundf(base.x - width / 2.0), roundf(base.y - TAG_HEIGHT), width, TAG_HEIGHT)


## The stamina bar (with its ink border) just under the name tag.
func stamina_rect() -> Rect2:
	var tag := tag_rect()
	return Rect2(Vector2(roundf(tag.get_center().x - STAMINA_SIZE.x / 2.0) - 1.0, tag.end.y), STAMINA_SIZE + Vector2(2, 2))


## Its fill now: the team colour, grey when too low to dash, red while flashing after a refused dash.
func stamina_colour() -> Color:
	if tired_ticks > 0 and ((TIRED_TICKS - tired_ticks) / 4) % 2 == 0:
		return STAMINA_TIRED
	return TEAM_COLOURS[state.team] if state.stamina >= dash_cost else STAMINA_LOW


func _draw_stamina(box: Rect2) -> void:
	box.position -= position
	draw_rect(box, INK)
	var share := clampf(state.stamina / maxf(stamina_max, 1.0), 0.0, 1.0)
	draw_rect(Rect2(box.position + Vector2.ONE, Vector2(roundf(STAMINA_SIZE.x * share), STAMINA_SIZE.y)), stamina_colour())


## The match draws names on its native canvas, above the logical court.
func draw_tag(canvas: Node2D) -> void:
	if display_name.is_empty():
		return
	var box := tag_rect()
	box.size.x = ceilf(box.size.x)
	canvas.draw_rect(box, TEAM_COLOURS[state.team])
	var font := _font()
	var font_size := _font_size()
	var baseline := roundf((box.size.y + font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5)
	canvas.draw_string(font, box.position + Vector2(TAG_PADDING, baseline), display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, PANEL)


static func _font() -> Font:
	return ThemeDB.get_project_theme().default_font if ThemeDB.get_project_theme() != null else ThemeDB.fallback_font


static func _font_size() -> int:
	return ThemeDB.get_project_theme().default_font_size if ThemeDB.get_project_theme() != null else 16
