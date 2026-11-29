class_name VersusArt
extends RefCounted
## The art of the side-view versus match (G8R, PD-059; v02, BASKETBALL.md §R.8b), read from data so the look can
## change without touching the rules or the views: the court set (data/minigames/basketball/side_court_v02.json:
## background layers, hoops, ball, shadows, FX) and the athlete sheets with their frame table and anchors
## (athlete_v02_frames.json), both written by the art scripts under game/art_source/bb_side_v02/. It also holds the
## projection of the match onto the screen: a point (x, z) of the match is drawn at (x, floor_y − z).
## Skin and hair are recoloured like the campus paperdoll: the same palette-swap shader and the same key ramps
## (avatar_catalog.tres), so an athlete wears its player's AvatarLook.

const COURT_ART := "res://data/minigames/basketball/side_court_v02.json"
const ATHLETE_FRAMES := "res://data/minigames/basketball/athlete_v02_frames.json"
const CATALOG: AvatarCatalog = preload("res://data/avatar/avatar_catalog.tres")
const SWAP_SHADER: Shader = preload("res://assets/characters/paperdoll_swap.gdshader")
const HEADGEAR_DIR := "res://assets/minigames/shared/headgear_v01/mg_headgear_%s_v01.png"
const GLASSES_OFFSET := Vector2(-21.0, -19.0)
const HAT_OFFSET := Vector2(-21.0, -24.0)
const TEAMS: PackedStringArray = ["red", "green"]

## The court set's table.
var court: Dictionary = {}
## The athletes' frame table: frame size, origin, layers, anims {name: {row, start, count, fps, loop, hand, …}}.
var frames: Dictionary = {}
var _textures: Dictionary[String, Texture2D] = {}


func _init() -> void:
	court = _read(COURT_ART)
	frames = _read(ATHLETE_FRAMES)


## The screen row of the floor (the athletes' feet at z = 0).
func floor_y() -> float:
	return float(court.get("floor_y", 316))


## Where a point of the match (x along the floor, z above it) is on the screen.
func to_screen(x: float, z: float) -> Vector2:
	return Vector2(x, floor_y() - z)


## One entry of the court set ("hoop_back", "ball", "fx_flame" …), or empty.
func part(id: String) -> Dictionary:
	return court.get(id, {})


## The texture of a court part, or null.
func part_texture(id: String) -> Texture2D:
	return texture(str(part(id).get("path", "")))


## Region of frame `index` of a court part cut into equal frames (the whole texture when it has no "frame").
func part_region(id: String, index: int) -> Rect2:
	var entry := part(id)
	var size := vector(entry.get("frame", entry.get("size", [0, 0])))
	var count := int(entry.get("frames", 1))
	return Rect2(posmod(index, maxi(count, 1)) * size.x, 0.0, size.x, size.y)


func frame_size() -> Vector2:
	return vector(frames.get("frame", [64, 96]))


## The ground point between the feet inside a frame.
func origin() -> Vector2:
	return vector(frames.get("origin", [32, 92]))


func anim(anim_name: StringName) -> Dictionary:
	return (frames.get("anims", {}) as Dictionary).get(String(anim_name), {})


func has_anim(anim_name: StringName) -> bool:
	return not anim(anim_name).is_empty()


## The sheet region of frame `index` of `anim_name` (every layer sheet shares the layout).
func frame_region(anim_name: StringName, index: int) -> Rect2:
	var entry := anim(anim_name)
	var size := frame_size()
	var column := int(entry.get("start", 0)) + clampi(index, 0, maxi(int(entry.get("count", 1)) - 1, 0))
	return Rect2(column * size.x, int(entry.get("row", 0)) * size.y, size.x, size.y)


## A per-frame point of `anim_name` ("hand", "palm", "head") relative to the origin, facing right.
func anchor(anim_name: StringName, kind: String, index: int) -> Vector2:
	var points: Array = anim(anim_name).get(kind, [])
	if points.is_empty():
		return Vector2.ZERO
	return vector(points[clampi(index, 0, points.size() - 1)])


## The layer sheets of an athlete, back to front (body, jersey, hair). A mirrored athlete (facing left) wears the
## jersey's `left` sheet, whose number is pre-flipped so it reads right once mirrored.
func athlete_layers(team: int, hair_style: StringName, mirrored: bool) -> Array[Texture2D]:
	var layers: Dictionary = frames.get("layers", {})
	var jersey: Dictionary = (layers.get("jersey", {}) as Dictionary).get(TEAMS[team], {})
	var hair: Dictionary = layers.get("hair", {})
	var style := String(hair_style) if hair.has(String(hair_style)) else str(AvatarLook.DEFAULTS[&"hair_style"])
	var result: Array[Texture2D] = []
	for path: String in [str(layers.get("body", "")), str(jersey.get("left" if mirrored else "right", "")), str(hair.get(style, ""))]:
		var sheet := texture(path)
		if sheet != null:
			result.append(sheet)
	return result


## The paperdoll's palette swap set to `look`'s skin tone and hair colour (one material per athlete).
static func swap_material(look: AvatarLook) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SWAP_SHADER
	var skin := CATALOG.find(&"skin", look.get_id(&"skin"))
	var hair := CATALOG.find(&"hair_colour", look.get_id(&"hair_colour"))
	material.set_shader_parameter(&"skin_from", CATALOG.skin_key)
	material.set_shader_parameter(&"hair_from", CATALOG.hair_key)
	material.set_shader_parameter(&"skin_to", skin.ramp if skin != null else CATALOG.skin_key)
	material.set_shader_parameter(&"hair_to", hair.ramp if hair != null else CATALOG.hair_key)
	return material


## Side-view chibi headgear & glasses overlays (`[texture, offset]`) synced from `look` (PD-080).
static func headgear_entries(look: AvatarLook) -> Array[Array]:
	if look == null:
		return []
	var out: Array[Array] = []
	var gl_id := look.get_id(&"glasses")
	if not gl_id.is_empty():
		var gl_path := HEADGEAR_DIR % String(gl_id)
		if ResourceLoader.exists(gl_path):
			out.append([load(gl_path) as Texture2D, GLASSES_OFFSET])
	var hat_id := look.get_id(&"accessory")
	if not hat_id.is_empty():
		var hat_path := HEADGEAR_DIR % String(hat_id)
		if ResourceLoader.exists(hat_path):
			out.append([load(hat_path) as Texture2D, HAT_OFFSET])
	return out


## Draws headgear `entries` (from headgear_entries()) centered on `head_anchor` in an already-oriented canvas
## (`AthleteView._draw`). The caller keeps `entries` alive: a texture loaded inside `_draw` and dropped when it
## returns is freed before the frame renders, and its quad comes out white.
static func draw_headgear(canvas: CanvasItem, entries: Array[Array], head_anchor: Vector2) -> void:
	for pair: Array in entries:
		var tex := pair[0] as Texture2D
		if tex != null:
			canvas.draw_texture(tex, (head_anchor + (pair[1] as Vector2)).round())


## A look for someone whose own look this screen does not know (the computer player, a remote player): the same
## `key` (a seat and a name) always gives the same look.
static func look_for(key: String) -> AvatarLook:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	return AvatarLook.random(CATALOG, rng)


## A seat's look: its avatar_json when the server sent one (a person, lenient: a bad value gives the defaults),
## else look_for(`key`) (the computer, or an older server that sends no looks).
static func look_of(avatar_json: String, key: String) -> AvatarLook:
	return AvatarLook.from_json(avatar_json, CATALOG) if not avatar_json.is_empty() else look_for(key)


func texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if not _textures.has(path):
		_textures[path] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _textures[path]


## [x, y] from the JSON tables as a Vector2 (zero when missing).
static func vector(value: Variant) -> Vector2:
	return Vector2(float(value[0]), float(value[1])) if value is Array and (value as Array).size() >= 2 else Vector2.ZERO


static func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return {}
	return json.data
