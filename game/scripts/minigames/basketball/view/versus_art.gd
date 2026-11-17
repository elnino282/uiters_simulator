class_name VersusArt
extends RefCounted
## The art of the versus match (G8), read from data so the look can change without touching the rules or the views:
## the athlete sheets with their frame table (data/minigames/basketball/athlete_frames.json) and the court set
## (versus_art.json), both written by the art scripts under game/art_source/. Anything that is missing is simply not
## there: the views then draw their greybox shapes.

const ATHLETE_FRAMES := "res://data/minigames/basketball/athlete_frames.json"
const COURT_ART := "res://data/minigames/basketball/versus_art.json"
const ATHLETE_SHEET := "res://assets/minigames/basketball/athlete/char_athlete_v01_%s_%s.png"
const COURT_DIR := "res://assets/minigames/basketball/versus/"
const TEAMS: PackedStringArray = ["red", "green"]
const VARIANTS: PackedStringArray = ["a", "b"]

## {"frame": [w, h], "columns": n, "anims": {anim: {dir: [row, first_column, count]}}}, or empty.
var frames: Dictionary = {}
## The court set's table, or empty.
var court: Dictionary = {}
var _textures: Dictionary[String, Texture2D] = {}


func _init() -> void:
	frames = _read(ATHLETE_FRAMES)
	court = _read(COURT_ART)


func has_athletes() -> bool:
	return not frames.is_empty() and athlete_sheet(0, 0) != null


## The sheet of `team` (0 red, 1 green); teammates get different variants.
func athlete_sheet(team: int, index: int) -> Texture2D:
	return texture(ATHLETE_SHEET % [TEAMS[team], VARIANTS[index % VARIANTS.size()]])


## The region of frame `frame` of `anim` facing `dir` ("down", "up" or "side"); an empty Rect2 if the table has none.
func athlete_region(anim: StringName, dir: StringName, frame: int) -> Rect2:
	var entry: Variant = (frames.get("anims", {}) as Dictionary).get(String(anim), {})
	var cell: Variant = (entry as Dictionary).get(String(dir), (entry as Dictionary).get("side")) if entry is Dictionary else null
	if not cell is Array or (cell as Array).size() < 3:
		return Rect2()
	var size := Vector2(float(frames.frame[0]), float(frames.frame[1]))
	return Rect2((int(cell[1]) + posmod(frame, int(cell[2]))) * size.x, int(cell[0]) * size.y, size.x, size.y)


func frame_count(anim: StringName, dir: StringName) -> int:
	var entry: Variant = (frames.get("anims", {}) as Dictionary).get(String(anim), {})
	var cell: Variant = (entry as Dictionary).get(String(dir), (entry as Dictionary).get("side")) if entry is Dictionary else null
	return int(cell[2]) if cell is Array and (cell as Array).size() >= 3 else 1


## A texture of the court set by file name, or null.
func court_texture(file: String) -> Texture2D:
	return texture(COURT_DIR + file)


func texture(path: String) -> Texture2D:
	if not _textures.has(path):
		_textures[path] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _textures[path]


static func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return {}
	return json.data
