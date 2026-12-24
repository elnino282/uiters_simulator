class_name FootballHud
extends VersusHudBase
## The HUD of a head-football match (PD-066), the football copy of the basketball versus HUD: the same wood
## scoreboard (XANH, the player's head, the score | the clock over the level | the score, the computer's head, TRẮNG),
## the key strip and Esc in the bottom band; its nodes are in football_versus.tscn. It draws the rest itself:
## - the two Siêu sút panels beside the scoreboard (ink with a wood edge, bottom-aligned with it): one shot each, a
##   lit pip while it is still there, "Đã dùng" once spent; the player's own one says "SIÊU SÚT · I" and glows;
## - the words, the 3-2-1, the banners and the score flash of VersusHudBase.
## The clock blinks red in the last ten seconds. A view only: FootballVersusScreen feeds it the match every frame.

const SUPER := "Siêu sút"
const SUPER_READY := "SIÊU SÚT · I"
const SUPER_READY_TOUCH := "SIÊU SÚT"
const SUPER_USED := "Đã dùng"
const TRACK := Color("674c3b")
const HURRY := Color("ff6b6b")
const TEAM_COLOURS: Array[Color] = [Color("0954d3"), Color("558999")]
## The teams' names stand on these: paper text at 4.5:1 or better (PX-13).
const CHIP_COLOURS: Array[Color] = [Color("0954d3"), Color("35566b")]
## The Siêu sút panels: height (bottom-aligned with the scoreboard), padding, label baseline and the pip.
const PANEL_HEIGHT := 23.0
const PANEL_PADDING := 4.0
const LABEL_BASELINE := 13.0
const PIP := Vector2(6, 6)
const PIP_TOP := 15.0
const PANEL_MIN_WIDTH := 60.0
const GLOW_TICKS := 30

## Under the clock: the level ("Vừa"), or "Học chơi" in a lesson.
var level_name: String = ""
## Instead of the clock (Học chơi), when not empty.
var practice_label: String = ""
var touch_enabled: bool = false
var _super: Array[bool] = [false, false]
var _shows_super: bool = true
var _my_seat: int = 0


func setup(versus_art: VersusArt, versus_feel: VersusFeel, looks: Array[AvatarLook], level: String) -> void:
	art = versus_art
	feel = versus_feel
	level_name = level
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_bind_faces([get_node("%RedFace") as Control, get_node("%GreenFace") as Control], looks)
	_style_chip(%RedChipBox, CHIP_COLOURS[0])
	_style_chip(%GreenChipBox, CHIP_COLOURS[1])


## Shows the match now; `my_seat` is the player's seat. `supers`: whether this match has the one Siêu sút each. `chip`:
## what the connection's chip says ("": none).
func show_match(sim: FootballMatch, my_seat: int, supers: bool = true, waiting: bool = false, chip: String = "") -> void:
	(%OnlineChip as Label).visible = not chip.is_empty()
	(%OnlineChip as Label).text = chip
	(%OnlineChip as Label).self_modulate = HIGHLIGHT if chip == VersusHud.STALLED else Color.WHITE
	_my_seat = my_seat
	_shows_super = supers
	(%RedScore as Label).text = str(sim.score[0])
	(%GreenScore as Label).text = str(sim.score[1])
	var seconds := ceili(sim.ticks_left / 60.0)
	var clock := %WinLabel as Label
	clock.text = CLOCK_FORMAT % [seconds / 60, seconds % 60] if practice_label.is_empty() else practice_label
	var hurry := (practice_label.is_empty() and sim.ticks_left <= 600 and sim.phase != FootballMatch.Phase.FINISHED
			and (sim.ticks_left / 15) % 2 == 0)
	if hurry:
		clock.add_theme_color_override(&"font_color", HURRY)
	else:
		clock.remove_theme_color_override(&"font_color")
	(%Period as Label).text = level_name if practice_label.is_empty() else ""
	for seat in 2:
		_super[seat] = sim.players[seat].super_available
	_countdown = ""
	if not waiting and sim.phase == FootballMatch.Phase.KICKOFF:
		var count := clampi(ceili(sim.kickoff_ticks / 30.0), 1, COUNTDOWN.size())
		_countdown = COUNTDOWN[COUNTDOWN.size() - count]
	queue_redraw()


func clock_hurried() -> bool:
	return (%WinLabel as Label).has_theme_color_override(&"font_color")


## The Siêu sút panel of seat `seat`: left of the scoreboard for seat 0, right of it for seat 1.
func panel_rect(seat: int) -> Rect2:
	var board := (get_node("%Scoreboard") as Control).get_rect()
	var width := maxf(PANEL_MIN_WIDTH, ceilf(_label_width(super_label(seat)))) + PANEL_PADDING * 2.0
	var x := board.position.x - width if seat == 0 else board.end.x
	return Rect2(x, board.end.y - PANEL_HEIGHT, width, PANEL_HEIGHT)


## What seat `seat`'s Siêu sút panel says now.
func super_label(seat: int) -> String:
	if not _super[seat]:
		return SUPER_USED
	if seat == _my_seat:
		return SUPER_READY_TOUCH if touch_enabled else SUPER_READY
	return SUPER


func super_shown() -> bool:
	return _shows_super


func _label_width(text: String) -> float:
	return get_theme_default_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, get_theme_default_font_size()).x


func _draw() -> void:
	if feel == null:
		return
	var font := get_theme_default_font()
	var font_size := get_theme_default_font_size()
	if _shows_super:
		for seat in 2:
			_draw_super(seat, font, font_size)
	_draw_overlay(font_size)


func _draw_super(seat: int, font: Font, font_size: int) -> void:
	var panel := panel_rect(seat)
	var ready := _super[seat] and seat == _my_seat
	if ready and (_ticks / (GLOW_TICKS / 2)) % 2 == 0:
		draw_rect(panel.grow(1.0), HIGHLIGHT)
	draw_rect(panel, TRACK)
	draw_rect(panel.grow(-1.0), INK)
	var text := super_label(seat)
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var x := panel.position.x + PANEL_PADDING if seat == 0 else panel.end.x - PANEL_PADDING - width
	var colour := HIGHLIGHT if ready else (PANEL if _super[seat] else TRACK)
	var baseline := roundf(3.0 + font.get_ascent(font_size))
	draw_string(font, Vector2(roundf(x), panel.position.y + baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, colour)
	# One pip: the one Siêu sút of the match, lit in the team's colour while it is still there.
	var pip_x := panel.position.x + PANEL_PADDING if seat == 0 else panel.end.x - PANEL_PADDING - PIP.x
	var pip := Rect2(Vector2(pip_x, panel.position.y + PIP_TOP), PIP)
	draw_rect(pip.grow(1.0), TRACK)
	draw_rect(pip, (HIGHLIGHT if ready else TEAM_COLOURS[seat]) if _super[seat] else INK)
