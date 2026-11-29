class_name BadmintonVersusScreen
extends BadmintonScreen
## Đấu máy 1v1 on the campus (PD-074 part b): the playtest screen's match (court, HUD, keys, slow motion, records)
## without its own cards. BadmintonWiring picks the level in the shared versus menus and calls begin(); Esc opens the
## shared pause (VersusPause: Tiếp tục, Cách chơi, Rời trận); a finished match is reported through `match_finished`
## instead of the playtest's result card.

## The match ended: {winner, my_team, score, mode, difficulty, level_name, opponent, seconds, points, stars, stats,
## opponent_stats, rated}. Plain values only: the wiring sends it to the server.
signal match_finished(summary: Dictionary)
signal leave_requested

const PAUSE_SCENE := "res://scenes/minigames/basketball/versus_pause.tscn"
const HOW_TO_SCENE := "res://scenes/minigames/badminton/badminton_how_to.tscn"

## The player's look (BadmintonWiring sets it before begin()), or null for the default athlete.
var my_look: AvatarLook
var _pause_menu: Control
var _how_to: Control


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
	_how_to.connect(&"back_requested", _close_how_to)


## No card of its own: the court waits behind the wiring's menus until begin().
func show_setup() -> void:
	page = Page.SETUP
	court.set_paused(true)
	%HUD.hide()
	%Shade.hide()


## A match against the computer at `level_id` ("easy", "normal", "hard").
func begin(level_id: StringName, rng_seed: int) -> void:
	rival.select(maxi(AI_LEVELS.find(level_id), 1))
	next_seed = rng_seed
	if my_look != null:
		court.set_look(0, my_look)
	start()
	# The computer's look from its name, as the football and basketball computers get theirs.
	court.set_look(1, VersusArt.look_for("badminton:%s" % level.rival_name))


func _pause() -> void:
	if page != Page.LIVE:
		return
	page = Page.PAUSED
	court.set_paused(true)
	_pause_menu.call(&"open", false)


func _resume() -> void:
	if _pause_menu != null:
		_pause_menu.hide()
		_how_to.hide()
	super()


func _open_how_to() -> void:
	_pause_menu.hide()
	_how_to.show()


func _close_how_to() -> void:
	_how_to.hide()
	_pause_menu.call(&"open", false)


func _input(event: InputEvent) -> void:
	if _how_to != null and _how_to.visible:
		return  # the controls page takes Esc itself
	super(event)


func _show_break(finished: bool) -> void:
	if not finished:
		return
	page = Page.RESULT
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
