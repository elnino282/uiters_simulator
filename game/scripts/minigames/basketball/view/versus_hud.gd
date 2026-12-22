class_name VersusHud
extends VersusHudBase
## The HUD of the side-view versus match (G8R, PD-059; Figma 112:173 "16 HUD thi đấu PC v2", half scale), over the
## court and never shaken with it. Its nodes are in versus.tscn: the wood scoreboard at the top (ĐỎ, the player's
## head, the score | the clock "0:42" over "Hiệp 1" or "Hiệp phụ" | the score, the head, XANH LÁ), the key strip and
## Esc in the bottom band, the "Trễ 62 ms" chip. It draws the rest itself:
## - the two Siêu ném panels beside the scoreboard (ink with a wood edge, bottom-aligned with it): red fills from
##   the left, green from the right; a full bar glows, and the player's own one says "SIÊU NÉM sẵn sàng · I";
## - the shot meter over the player's own athlete while it holds J in a jump shot (G8T-2, PD-062): the green window
##   around the sweet tick (narrower under pressure and farther from the rim, ShotModel) and the cursor at the hold;
##   G8T-3: for a shot from a W jump (AIR_SHOT) the meter is the jump itself, green around its top;
## - the words that pop up and fall (CHẶN!, CƯỚP!, ÚP RỔ!, SIÊU NÉM!, +2, +3);
## - the 3, 2, 1 of the first inbound, then "Bắt đầu!", "Hiệp phụ!" when an overtime starts and "Hết giờ!";
## - G8S S1 (PD-060): HOÀN HẢO! and SÁT GIỜ!, the meter glowing a moment after a release in the green, the scorer's
##   number flashing after a basket.
## A view only: VersusScreen feeds it the match each frame and passes the match's events on.

const PERIOD := "Hiệp 1"
const OVERTIME := "Hiệp phụ"
## Under 0:00 while a shot already begun is still played.
const LAST_SHOT := "Cú cuối"
const DELAY_FORMAT := "Trễ %d ms"
const STALLED := "Mạng nghẽn"
const WATCHING := "Đang xem"
const ONLINE := "Trực tuyến"
const ENERGY := "Siêu ném"
const ENERGY_READY := "SIÊU NÉM sẵn sàng · I"
const ENERGY_READY_TOUCH := "SIÊU NÉM sẵn sàng"
const WORDS := {&"block": "CHẶN!", &"steal": "CƯỚP!", &"dunk": "ÚP RỔ!", &"super": "SIÊU NÉM!", &"perfect": "HOÀN HẢO!",
		&"brick": "HỤT!", &"block_score": "CHẶN GHI ĐIỂM!", &"dunk_block": "CHẶN ÚP RỔ!", &"air_steal": "CƯỚP TRÊN KHÔNG!",
		&"charge": "ĐÂM ĐỔ!", &"bait": "BẮT BÀI!", &"baited": "BỊ BẮT BÀI!", &"whiff": "CƯỚP HỤT!",
		&"super_dunk": "SIÊU ÚP!"}
const POINTS_FORMAT := "+%d"
## What the clock says in Học chơi (G8T-5).
const PRACTICE := "Học chơi"
const OVERTIME_BANNER := "Hiệp phụ!"
const TRACK := Color("674c3b")
const METER_TRACK := Color("dfbf8a")
const GREEN := Color("527a49")
const TEAM_COLOURS: Array[Color] = [Color("c46c56"), Color("527a49")]
## The teams' names stand on these: paper text at 4.5:1 or better (PX-13).
const CHIP_COLOURS: Array[Color] = [Color("914b4b"), Color("365b3d")]
## The Siêu ném panels: the fill's size, the panel's height (bottom-aligned with the scoreboard), its padding, the
## label's baseline and the bar's top inside it.
const BAR_SIZE := Vector2(96, 6)
const PANEL_HEIGHT := 23.0
const PANEL_PADDING := 4.0
const LABEL_BASELINE := 13.0
const BAR_TOP := 15.0
## The glow round a full bar pulses over this many ticks.
const GLOW_TICKS := 30
## The shot meter, and how far above the top of the player's name tag its middle sits.
const METER_SIZE := Vector2(28, 5)
const METER_LIFT := 5.0
const CURSOR_SIZE := Vector2(2, 7)
var params: MatchParams
## Instead of the clock and the period (Học chơi), when not empty.
var practice_label: String = ""
var touch_enabled: bool = false
var _energy: Array[float] = [0.0, 0.0]
## The team whose full bar says "sẵn sàng · I" (the player's), or -1.
var _my_team: int = -1
## The shot meter: shown, screen point of its middle, cursor share, green window [from, to] as shares.
var _meter_on: bool = false
var _meter_at := Vector2.ZERO
var _meter_cursor: float = 0.0
var _meter_green := Vector2.ZERO
## Ticks left of the meter's glow after a release in the green.
var _meter_flash: int = 0


func setup(versus_art: VersusArt, versus_feel: VersusFeel, match_params: MatchParams, looks: Array[AvatarLook]) -> void:
	art = versus_art
	feel = versus_feel
	params = match_params
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_bind_faces([get_node("%RedFace") as Control, get_node("%GreenFace") as Control], looks)
	_style_chip(%RedChipBox, CHIP_COLOURS[0])
	_style_chip(%GreenChipBox, CHIP_COLOURS[1])


## Shows the match now. `my_seat` is the player's seat (-1: watching); `meter_head` is the top middle of the player's
## name tag on the screen (the meter goes above it), or null; `chip` what the connection's chip says ("": none).
func show_match(sim: MatchSim, my_seat: int, meter_head: Variant, chip: String) -> void:
	(%RedScore as Label).text = str(sim.rules.score[0])
	(%GreenScore as Label).text = str(sim.rules.score[1])
	var seconds := ceili(sim.rules.ticks_left / 60.0)
	(%WinLabel as Label).text = CLOCK_FORMAT % [seconds / 60, seconds % 60] if practice_label.is_empty() else practice_label
	var period := OVERTIME if sim.rules.overtime > 0 else PERIOD
	(%Period as Label).text = (LAST_SHOT if sim.is_last_shot() else period) if practice_label.is_empty() else ""
	(%OnlineChip as Label).visible = not chip.is_empty()
	(%OnlineChip as Label).text = chip
	(%OnlineChip as Label).self_modulate = HIGHLIGHT if chip == STALLED else Color.WHITE
	_my_team = sim.team_of(my_seat) if my_seat >= 0 else -1
	for athlete in sim.athletes:
		_energy[athlete.team] = athlete.energy / params.energy_max
	_countdown = ""
	if sim.rules.phase == MatchRules.Phase.INBOUND and sim.rules.overtime == 0 and sim.tick < params.inbound_ticks:
		var share := clampf(1.0 - float(sim.inbound_left) / params.inbound_ticks, 0.0, 0.999)
		_countdown = COUNTDOWN[int(share * COUNTDOWN.size())]
	_meter_on = meter_head != null and my_seat >= 0 and sim.athletes[my_seat].action in [AthleteState.Action.JUMP_SHOT, AthleteState.Action.AIR_SHOT]
	if _meter_on:
		var me := sim.athletes[my_seat]
		var air := me.action == AthleteState.Action.AIR_SHOT
		var hold := float(ShotModel.air_ticks(params) if air else params.max_hold_ticks)
		var green := green_of(sim, my_seat)
		var sweet := float(sweet_of(sim, my_seat))
		_meter_at = (meter_head as Vector2) - Vector2(0.0, METER_LIFT)
		_meter_cursor = clampf(me.action_tick / hold, 0.0, 1.0)
		_meter_green = Vector2(clampf((sweet - green) / hold, 0.0, 1.0), clampf((sweet + green) / hold, 0.0, 1.0))


## The green half-window (ticks) of `seat`'s jump shot now: narrower with a defender close and far from the rim.
static func green_of(sim: MatchSim, seat: int) -> float:
	var athlete := sim.athletes[seat]
	var scale := sim.params.air_green_scale if athlete.action == AthleteState.Action.AIR_SHOT else 1.0
	return ShotModel.green_window(sim.pressure_distance(athlete), absf(sim.attack_hoop(athlete.team).x - athlete.pos.x), sim.params, scale)


## The sweet tick of `seat`'s shot now: the meter's for a jump shot, the top of the jump for a shot from the air.
static func sweet_of(sim: MatchSim, seat: int) -> int:
	return ShotModel.air_sweet(sim.params) if sim.athletes[seat].action == AthleteState.Action.AIR_SHOT else sim.params.sweet_tick


## One frame of the HUD's own animation (the words, the banner, the glow).
func advance() -> void:
	_meter_flash = maxi(_meter_flash - 1, 0)
	super()


## The meter (where it was last shown) glows for a moment: the release was in the green.
func flash_meter() -> void:
	_meter_flash = feel.meter_flash_ticks


func meter_flashing() -> bool:
	return _meter_flash > 0


func meter_shown() -> bool:
	return _meter_on


## The fill (0 to 1) of team `team`'s Siêu ném bar.
func energy(team: int) -> float:
	return _energy[team]


## The Siêu ném panel of `team`: red against the scoreboard's left edge, green against its right edge, as wide as
## its bar or its label needs.
func panel_rect(team: int) -> Rect2:
	var board := (get_node("%Scoreboard") as Control).get_rect()
	var width := maxf(BAR_SIZE.x, ceilf(_label_width(_label(team)))) + PANEL_PADDING * 2.0
	var x := board.position.x - width if team == 0 else board.end.x
	return Rect2(x, board.end.y - PANEL_HEIGHT, width, PANEL_HEIGHT)


func bar_rect(team: int) -> Rect2:
	var panel := panel_rect(team)
	var x := panel.position.x + PANEL_PADDING if team == 0 else panel.end.x - PANEL_PADDING - BAR_SIZE.x
	return Rect2(Vector2(x, panel.position.y + BAR_TOP), BAR_SIZE)


## What the panel of `team` says now.
func energy_label(team: int) -> String:
	return _label(team)


func _label(team: int) -> String:
	if _energy[team] >= 1.0 and team == _my_team:
		return ENERGY_READY_TOUCH if touch_enabled else ENERGY_READY
	return ENERGY


func _label_width(text: String) -> float:
	return get_theme_default_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, get_theme_default_font_size()).x


func _draw() -> void:
	if feel == null:
		return
	var font := get_theme_default_font()
	var font_size := get_theme_default_font_size()
	for team in 2:
		_draw_bar(team, font, font_size)
	if _meter_on or _meter_flash > 0:
		_draw_meter()
	_draw_overlay(font_size)


func _draw_bar(team: int, font: Font, font_size: int) -> void:
	var panel := panel_rect(team)
	var full := _energy[team] >= 1.0
	if full and (reduced_motion or (_ticks / (GLOW_TICKS / 2)) % 2 == 0):
		draw_rect(panel.grow(1.0), HIGHLIGHT)
	draw_rect(panel, TRACK)
	draw_rect(panel.grow(-1.0), INK)
	var rect := bar_rect(team)
	draw_rect(rect.grow(1.0), TRACK)
	draw_rect(rect, INK)
	var fill := roundf(rect.size.x * clampf(_energy[team], 0.0, 1.0))
	var colour := HIGHLIGHT if full else TEAM_COLOURS[team]
	if team == 0:
		draw_rect(Rect2(rect.position, Vector2(fill, rect.size.y)), colour)
	else:
		draw_rect(Rect2(Vector2(rect.end.x - fill, rect.position.y), Vector2(fill, rect.size.y)), colour)
	var text := _label(team)
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var x := panel.position.x + PANEL_PADDING if team == 0 else panel.end.x - PANEL_PADDING - width
	var baseline := roundf(3.0 + font.get_ascent(font_size))
	draw_string(font, Vector2(roundf(x), panel.position.y + baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, HIGHLIGHT if full else PANEL)


func _draw_meter() -> void:
	var box := Rect2((_meter_at - METER_SIZE / 2.0).round(), METER_SIZE)
	if _meter_flash > 0 and (reduced_motion or (_meter_flash / 3) % 2 == 0):
		draw_rect(box.grow(1.0), HIGHLIGHT)
	draw_rect(box, INK)
	var inner := box.grow(-1.0)
	draw_rect(inner, METER_TRACK)
	var from := roundf(inner.size.x * _meter_green.x)
	var to := roundf(inner.size.x * _meter_green.y)
	draw_rect(Rect2(inner.position + Vector2(from, 0.0), Vector2(maxf(to - from, 1.0), inner.size.y)), GREEN)
	var cursor := Rect2(Vector2(roundf(inner.position.x + inner.size.x * _meter_cursor - CURSOR_SIZE.x / 2.0), box.position.y - 1.0), CURSOR_SIZE)
	draw_rect(cursor.grow(1.0), INK)
	draw_rect(cursor, PANEL)
