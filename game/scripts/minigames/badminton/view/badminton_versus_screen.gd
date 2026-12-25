class_name BadmintonVersusScreen
extends BadmintonScreen
## Đấu máy 1v1 on the campus (PD-074 part b): the playtest screen's match (court, HUD, keys, the pause on leaving the window, records)
## without its own cards. BadmintonWiring picks the level in the shared versus menus and calls begin(); Esc opens the
## shared pause (VersusPause: Tiếp tục, Cách chơi, Rời trận); a finished match plays the shared end (GameFeel.finish) and
## is reported through `match_finished` instead of the playtest's result card. The score strip has each side's head
## (AthleteHead.small, as the basketball and football scoreboards; character sync S5) on either side of the score.
## Bạn bè 1v1 online (PD-101, start_online): the server runs the match and `client` (BadmintonMatchClient) gives this
## screen a match to draw, so the player's seat may be the right one. Nothing here can stop an online match: Esc opens
## the pause over a court that plays on (the keys rest meanwhile), and the wiring shows the result when the server sends
## it. When the other player leaves the match ends and the status line says why; while its connection is gone the court
## stands still and the status line counts down the server's wait (OPPONENT_AWAY, NET-04); once it is back a 3-2-1 says
## when play goes on. The court draws the shuttle
## and the players with the client's fading offsets (NET-05), and a chip under the strip says the delay ("Trễ 62
## ms") or "Mạng nghẽn", in VersusHud's words.

## The match ended: {winner, my_team, score, mode, difficulty, level_name, opponent, seconds, points, stars, stats,
## opponent_stats, rated}. Plain values only: the wiring sends it to the server.
signal match_finished(summary: Dictionary)
signal leave_requested
## Cài đặt in the pause: the wiring passes it on and the shell opens the page over the match (MENU-02).
signal settings_requested

const PAUSE_SCENE := "res://scenes/minigames/basketball/versus_pause.tscn"
const HOW_TO_SCENE := "res://scenes/minigames/badminton/badminton_how_to.tscn"
## Between a strip head and the score text, and the strip's height (the heads sit in its middle).
const FACE_GAP := 6.0
const STRIP_HEIGHT := 32.0
## The status line while the other player's connection is gone: the seconds the server still waits for it.
const OPPONENT_AWAY := "Đối thủ mất kết nối · chờ %d giây"
## The status line under the count to play going on after somebody is back.
const RESUMING := "Đã kết nối lại · chuẩn bị đánh tiếp"

## The player's look (BadmintonWiring sets it before begin()), or null for the default athlete.
var my_look: AvatarLook
var settings: LocalSettings
## A touch screen (the wiring sets it): adapts Cách chơi, HUD pause button, serve hint, and TouchHud.
var touch_enabled: bool = false
## Each side's look as the court and the scoreboard show it ([player, computer]), for the HUD's and the result's faces.
var team_looks: Array[AvatarLook] = [null, null]
## &"npc_1v1" or &"friend_1v1".
var mode: StringName = &"npc_1v1"
## The online match on show, or null against the computer; each seat's name; the pause is open over it; the match is
## gone (it ended while the connection was lost).
var client: BadmintonMatchClient
var names := PackedStringArray()
var menu_open: bool = false
var gone: bool = false
## The other player left the match.
var opponent_left: bool = false
## The shared end of a match, under the HUD; _ended once it began.
var feel: GameFeel
var _ended: bool = false
var _pause_menu: Control
## The strip heads [player, computer] (TextureRects in %HUD, 18 x 20).
var _faces: Array[TextureRect] = []
var _how_to: Control
## The hints of a first match (MatchEntry.coach), null without.
var coach: MatchCoach
@onready var _touch_hud: BadmintonTouchHud = %TouchHud


func _ready() -> void:
	feel = GameFeel.new()
	feel.name = "Feel"
	add_child(feel)
	move_child(feel, (%HUD as Control).get_index())
	feel.hud_bottom = STRIP_HEIGHT
	# Over the court's own word for the last point.
	feel.word_height = 0.28
	feel.bind(court)
	super()
	for scene: Array in [[PAUSE_SCENE, &"_pause_menu"], [HOW_TO_SCENE, &"_how_to"]]:
		var node := (load(scene[0]) as PackedScene).instantiate() as Control
		node.hide()
		add_child(node)
		set(scene[1], node)
	_pause_menu.connect(&"resume_requested", _resume)
	_pause_menu.connect(&"leave_requested", leave_requested.emit)
	_pause_menu.connect(&"how_to_requested", _open_how_to)
	_pause_menu.connect(&"settings_requested", settings_requested.emit)
	for team in 2:
		var face := TextureRect.new()
		face.name = "RedFace" if team == 0 else "GreenFace"
		face.size = Vector2(AthleteHead.CROP / 2)
		face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.hide()
		%HUD.add_child(face)
		_faces.append(face)
	_how_to.connect(&"back_requested", _close_how_to)
	_refresh_touch_hud()


func _notification(what: int) -> void:
	if what == NOTIFICATION_EXIT_TREE and _touch_hud != null:
		_touch_hud.release_all()


## No card of its own: the court waits behind the wiring's menus until begin().
func show_setup() -> void:
	page = Page.SETUP
	court.set_paused(true)
	%HUD.hide()
	%Shade.hide()
	_refresh_touch_hud()


## A match against the computer at `level_id` ("easy", "normal", "hard").
func begin(level_id: StringName, rng_seed: int) -> void:
	rival.select(maxi(AI_LEVELS.find(level_id), 1))
	next_seed = rng_seed
	_prepare()
	start()
	# The computer's look from its name, as the football and basketball computers get theirs.
	team_looks = [my_look if my_look != null else VersusArt.look_for("seat0"), VersusArt.look_for("badminton:%s" % level.rival_name)]
	court.set_look(1, team_looks[1])
	var art := VersusArt.new()
	for team in 2:
		_faces[team].texture = AthleteHead.small(art, team_looks[team], team)
		_faces[team].show()
	_place_faces()
	_refresh_touch_hud()


## An online match (PD-101): `match_client` shows it, `seat_names` and `seat_looks` (avatar_json) are the two seats'.
func start_online(match_client: BadmintonMatchClient, seat_names: PackedStringArray, seat_looks: PackedStringArray) -> void:
	client = match_client
	names = seat_names
	mode = &"friend_1v1"
	ai = null
	level = null
	sim = client.sim
	feel.follow(settings)
	var me := client.my_seat
	reduced.button_pressed = settings != null and bool(settings.value(SettingsPage.SECTION, SettingsPage.FOOTBALL_REDUCED, false))
	var art := VersusArt.new()
	for seat in 2:
		var json: String = seat_looks[seat] if seat < seat_looks.size() else ""
		team_looks[seat] = my_look if seat == me and my_look != null else VersusArt.look_of(json, "%d:%s" % [seat, _name_of(seat)])
		court.set_look(seat, team_looks[seat])
		_faces[seat].texture = AthleteHead.small(art, team_looks[seat], seat)
		_faces[seat].show()
	court.coached_seat = me
	court.show_landing = landing.button_pressed
	court.bind(sim, true, reduced.button_pressed)
	sim.event.connect(func(kind: StringName, seat: int) -> void:
		if kind == &"forfeit" and seat != me:
			opponent_left = true)
	%Level.text = "Bạn bè 1v1"
	stars = 0
	page = Page.LIVE
	court.set_paused(false)
	%Shade.hide()
	%HUD.show()
	get_viewport().gui_release_focus()
	pressed_between_ticks = 0
	_update_hud()
	_refresh_touch_hud()


func is_online() -> bool:
	return client != null


## The other seat's name in an online match.
func opponent_name() -> String:
	return _name_of(1 - client.my_seat) if client != null else (level.rival_name if level != null else "")


func _name_of(seat: int) -> String:
	return names[seat] if seat < names.size() else ""


## The online match is not there any more (it ended while the connection was lost): only Về sân is left. `note` says
## how it ended, once the server told; until then the card only says when.
func show_gone(note: String = VersusPause.ENDED_NOTE) -> void:
	gone = true
	menu_open = true
	court.set_paused(true)
	_how_to.hide()
	_pause_menu.call(&"open_ended", note)
	_refresh_touch_hud()


## Online the server keeps the pace: every frame sends the keys (none while the pause is open) and shows what came.
func _physics_process(delta: float) -> void:
	if client == null:
		_offline_tick(delta)
		return
	if page != Page.LIVE or gone:
		return
	client.advance(0 if menu_open else _buttons() | pressed_between_ticks)
	pressed_between_ticks = 0
	court.shuttle_offset = client.shuttle_offset
	court.athlete_offsets[1 - client.my_seat] = client.opponent_offset
	court.athlete_offsets[client.my_seat] = client.own_offset
	if not feel.is_frozen():
		court.advance()
	_update_hud()
	_watch_end()


## Against the computer: the playtest's tick, with the picture held for the end's hit-stop; a skipped end reports at once.
func _offline_tick(delta: float) -> void:
	if page == Page.LIVE and _ended:
		if not feel.holds_result():
			_show_break(true)
			return
		if feel.is_frozen():
			_finish_ticks += 1
			return
	super._physics_process(delta)
	if page == Page.LIVE:
		_watch_end()


## Plays the shared end once the match is over.
func _watch_end() -> void:
	if _ended or sim.phase != BadmintonMatch.Phase.FINISHED:
		return
	_ended = true
	var me := client.my_seat if client != null else 0
	var close := GameFeel.close_rally(sim.score[sim.winner], sim.score[1 - sim.winner], sim.params.points_to_win)
	feel.finish(GameFeel.Outcome.WIN if sim.winner == me else GameFeel.Outcome.LOSS,
			{"line": GameFeel.CLOSE_LINE if close else "", "skippable": not menu_open})


func _update_online_hud() -> void:
	var me := client.my_seat
	%Score.text = "%s   %d  –  %d   %s" % ["Bạn" if me == 0 else _name_of(0), sim.score[0], sim.score[1],
			"Bạn" if me == 1 else _name_of(1)]
	%Rally.visible = sim.rally_hits >= 4 and sim.phase == BadmintonMatch.Phase.RALLY
	%Rally.text = "Rally %d" % sim.rally_hits
	var banner := ""
	var status := ""
	match sim.phase:
		BadmintonMatch.Phase.COUNTDOWN:
			banner = str(ceili(sim.countdown_left / 30.0))
		BadmintonMatch.Phase.SERVE:
			if sim.match_point(0) or sim.match_point(1):
				banner = "ĐIỂM QUYẾT ĐỊNH"
			status = _online_serve_hint() if sim.server == me else "%s giao cầu" % _name_of(1 - me)
		BadmintonMatch.Phase.RALLY:
			if sim.players[me].tired(sim.params):
				status = "Hết hơi: đừng bấm đánh liên tục, chờ cầu tới rồi mới vung"
	if opponent_left:
		status = "%s đã rời trận · bạn thắng" % _name_of(1 - me)
	elif client.opponent_wait_seconds() >= 0:
		status = OPPONENT_AWAY % client.opponent_wait_seconds()
	elif client.resume_left() > 0:
		banner = str(ceili(client.resume_left() / 40.0))
		status = RESUMING
	elif client.is_stalled() and sim.phase != BadmintonMatch.Phase.FINISHED:
		status = "Đang chờ máy chủ…"
	%Banner.text = banner
	%Banner.visible = not banner.is_empty()
	%Status.text = status
	var chip := _chip()
	(%OnlineChip as Label).text = chip
	(%OnlineChip as Label).visible = not chip.is_empty()
	(%OnlineChip as Label).self_modulate = VersusHudBase.HIGHLIGHT if chip == VersusHud.STALLED else Color.WHITE


## What the connection's chip says: the delay, or that nothing comes through.
func _chip() -> String:
	if opponent_left or sim.phase == BadmintonMatch.Phase.FINISHED:
		return ""
	if client.is_stalled():
		return VersusHud.STALLED
	return VersusHud.DELAY_FORMAT % client.delay_ms() if client.delay_ms() >= 0 else VersusHud.ONLINE


## A short serve is held toward the net: Phải from the left half, Trái from the right one.
func _online_serve_hint() -> String:
	var left_half := client.my_seat == 0
	if touch_enabled:
		return "Bấm Đánh để giao cầu   ·   giữ %s để giao ngắn" % ("Phải" if left_half else "Trái")
	return "%s để giao cầu   ·   giữ %s để giao ngắn" % [_key_name(&"bd_swing"), _key_name(&"bd_right" if left_half else &"bd_left")]


## The player's look and "giảm chuyển động" of Cài đặt (one switch for football, badminton and Ném bóng), before a start.
func _prepare() -> void:
	feel.stop()
	feel.follow(settings)
	_ended = false
	reduced.button_pressed = settings != null and bool(settings.value(SettingsPage.SECTION, SettingsPage.FOOTBALL_REDUCED, false))
	if my_look != null:
		court.set_look(0, my_look)


## The strip heads beside the score text, which is centred on the strip and changes width with the score.
func _update_hud() -> void:
	if client != null:
		_update_online_hud()
	else:
		super()
	_place_faces()


func _serve_hint_text() -> String:
	if touch_enabled:
		return "Bấm Đánh để giao cầu   ·   giữ Phải để giao ngắn"
	return super()


func set_touch_enabled(on: bool) -> void:
	touch_enabled = on
	_refresh_touch_hud()
	if sim != null and page == Page.LIVE:
		_update_hud()


func _refresh_touch_hud() -> void:
	if _pause_menu is VersusPause:
		(_pause_menu as VersusPause).set_touch_enabled(touch_enabled)
	if _touch_hud != null:
		var active := touch_enabled and page == Page.LIVE and not menu_open and (_how_to == null or not _how_to.visible)
		_touch_hud.set_active(active)
	if coach != null:
		coach.set_physics_process(page != Page.PAUSED)
	var pause_btn := get_node_or_null("%Pause") as Control
	if pause_btn != null:
		pause_btn.visible = not touch_enabled
	for path: String in ["%Continue", "%Replay", "%SetupButton"]:
		TouchUi.apply_min_height(get_node_or_null(path) as Control, touch_enabled)


func _place_faces() -> void:
	if _faces.is_empty():
		return
	var score := %Score as Label
	var font := score.get_theme_font(&"font")
	var half := font.get_string_size(score.text, HORIZONTAL_ALIGNMENT_LEFT, -1, score.get_theme_font_size(&"font_size")).x / 2.0
	var middle := score.position.x + score.size.x / 2.0
	var top := roundf((STRIP_HEIGHT - _faces[0].size.y) / 2.0)
	_faces[0].position = Vector2(roundf(middle - half - FACE_GAP - _faces[0].size.x), top)
	_faces[1].position = Vector2(roundf(middle + half + FACE_GAP), top)


func _pause() -> void:
	if page != Page.LIVE or gone or feel.holds_result():
		return
	if client != null:
		# The match plays on under the pause.
		if menu_open:
			return
		menu_open = true
		_refresh_touch_hud()
		_pause_menu.call(&"open", true)
		return
	page = Page.PAUSED
	court.set_paused(true)
	_refresh_touch_hud()
	_pause_menu.call(&"open", false)


func _resume() -> void:
	if _pause_menu != null:
		_pause_menu.hide()
		_how_to.hide()
	if client != null:
		menu_open = false
		pressed_between_ticks = 0
		get_viewport().gui_release_focus()
	else:
		super()
	_refresh_touch_hud()


func _open_how_to() -> void:
	_pause_menu.hide()
	_how_to.call(&"set_touch_enabled", touch_enabled)
	_how_to.show()
	_refresh_touch_hud()


func _close_how_to() -> void:
	_how_to.hide()
	_pause_menu.call(&"open", client != null)
	_refresh_touch_hud()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		TouchSettings.note_touch_event(event)
		if settings != null:
			touch_enabled = TouchSettings.is_enabled(settings)
		else:
			touch_enabled = true
		_refresh_touch_hud()
	if _how_to != null and _how_to.visible:
		return  # the controls page takes Esc itself
	if gone and event.is_action_pressed(&"pause"):
		leave_requested.emit()
		get_viewport().set_input_as_handled()
		return
	if client != null and menu_open and not gone and event.is_action_pressed(&"pause"):
		# Online the page stays LIVE under the pause: Esc closes it here.
		_resume()
		get_viewport().set_input_as_handled()
		return
	super(event)


func _show_break(finished: bool) -> void:
	if not finished:
		return
	page = Page.RESULT
	_refresh_touch_hud()
	court.set_paused(true)
	stars = stars_for(sim)
	_save_records()
	match_finished.emit(summary())


## The finished match in plain values.
func summary() -> Dictionary:
	return {"winner": sim.winner, "my_team": 0, "score": [sim.score[0], sim.score[1]], "mode": String(mode),
			"difficulty": String(level.level_id), "level_name": level.display_name, "opponent": level.rival_name,
			"seconds": sim.ticks / 60, "points": sim.score[0] + sim.score[1], "stars": stars, "stats": _plain(sim.stats[0]),
			"opponent_stats": _plain(sim.stats[1]), "rated": false}


static func _plain(counts: Dictionary) -> Dictionary:
	var out := {}
	for key: StringName in counts:
		out[String(key)] = int(counts[key])
	return out
