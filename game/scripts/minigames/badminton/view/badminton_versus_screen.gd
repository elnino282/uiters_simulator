class_name BadmintonVersusScreen
extends BadmintonScreen
## Đấu máy 1v1 on the campus (PD-074 part b): the playtest screen's match (court, HUD, keys, the pause on leaving the window, records)
## without its own cards. BadmintonWiring picks the level in the shared versus menus and calls begin(); Esc opens the
## shared pause (VersusPause: Tiếp tục, Cách chơi, Rời trận); a finished match is reported through `match_finished`
## instead of the playtest's result card. The score strip has each side's head (AthleteHead.small, as the basketball and
## football scoreboards; character sync S5) on either side of the score.

## The match ended: {winner, my_team, score, mode, difficulty, level_name, opponent, seconds, points, stars, stats,
## opponent_stats, rated}. Plain values only: the wiring sends it to the server.
signal match_finished(summary: Dictionary)
signal leave_requested

const PAUSE_SCENE := "res://scenes/minigames/basketball/versus_pause.tscn"
const HOW_TO_SCENE := "res://scenes/minigames/badminton/badminton_how_to.tscn"
## Between a strip head and the score text, and the strip's height (the heads sit in its middle).
const FACE_GAP := 6.0
const STRIP_HEIGHT := 32.0

## The player's look (BadmintonWiring sets it before begin()), or null for the default athlete.
var my_look: AvatarLook
var settings: LocalSettings
## A touch screen (the wiring sets it): adapts Cách chơi, HUD pause button, serve hint, and TouchHud.
var touch_enabled: bool = false
## Each side's look as the court and the scoreboard show it ([player, computer]), for the HUD's and the result's faces.
var team_looks: Array[AvatarLook] = [null, null]
var _pause_menu: Control
## The strip heads [player, computer] (TextureRects in %HUD, 18 x 20).
var _faces: Array[TextureRect] = []
var _how_to: Control
@onready var _touch_hud: BadmintonTouchHud = %TouchHud


func _ready() -> void:
	super()
	for scene: Array in [[PAUSE_SCENE, &"_pause_menu"], [HOW_TO_SCENE, &"_how_to"]]:
		var node := (load(scene[0]) as PackedScene).instantiate() as Control
		node.hide()
		add_child(node)
		set(scene[1], node)
	_pause_menu.connect(&"resume_requested", _resume)
	_pause_menu.connect(&"leave_requested", leave_requested.emit)
	_pause_menu.connect(&"how_to_requested", _open_how_to)
	_how_to.call(&"setup", false)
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


## The player's look and "giảm chuyển động" of Cài đặt (one switch for football, badminton and Ném bóng), before a start.
func _prepare() -> void:
	reduced.button_pressed = settings != null and bool(settings.value(SettingsPage.SECTION, SettingsPage.FOOTBALL_REDUCED, false))
	if my_look != null:
		court.set_look(0, my_look)


## The strip heads beside the score text, which is centred on the strip and changes width with the score.
func _update_hud() -> void:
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
	if _touch_hud != null:
		var active := touch_enabled and page == Page.LIVE and (_how_to == null or not _how_to.visible)
		_touch_hud.set_active(active)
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
	if page != Page.LIVE:
		return
	page = Page.PAUSED
	court.set_paused(true)
	_refresh_touch_hud()
	_pause_menu.call(&"open", false)


func _resume() -> void:
	if _pause_menu != null:
		_pause_menu.hide()
		_how_to.hide()
	super()
	_refresh_touch_hud()


func _open_how_to() -> void:
	_pause_menu.hide()
	_how_to.call(&"set_touch_enabled", touch_enabled)
	_how_to.show()
	_refresh_touch_hud()


func _close_how_to() -> void:
	_how_to.hide()
	_pause_menu.call(&"open", false)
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
	return {"winner": sim.winner, "my_team": 0, "score": [sim.score[0], sim.score[1]], "mode": "npc_1v1",
			"difficulty": String(level.level_id), "level_name": level.display_name, "opponent": level.rival_name,
			"seconds": sim.ticks / 60, "points": sim.score[0] + sim.score[1], "stars": stars, "stats": _plain(sim.stats[0]),
			"opponent_stats": _plain(sim.stats[1]), "rated": false}


static func _plain(counts: Dictionary) -> Dictionary:
	var out := {}
	for key: StringName in counts:
		out[String(key)] = int(counts[key])
	return out
