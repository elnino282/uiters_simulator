class_name AreaChecks
extends RefCounted
## Shared checks of the campus area and building suites: a player-sized box against the walls and props of the physics
## space, the picture of a player against a sprite sheet's opaque pixels, and the import settings of the art.

const WORLD_LAYER := 2
## The player's collision box (scenes/player/player.tscn), and the picture of a player standing on its ground point.
const PLAYER_BOX := Vector2(13, 14)
const MANNEQUIN := Vector2(16, 24)


## The sprites of `uppers` (regions of `art`) with an opaque pixel inside a player standing at `ground`.
static func covering(ground: Vector2, uppers: Array[Sprite2D], art: Image) -> Array[Sprite2D]:
	var player := Rect2(ground - Vector2(MANNEQUIN.x / 2.0, MANNEQUIN.y - 1.0), MANNEQUIN)
	var out: Array[Sprite2D] = []
	for upper in uppers:
		var rect := Rect2(upper.position + upper.offset, upper.region_rect.size)
		var overlap := rect.intersection(player)
		if overlap.size.x <= 0.0 or overlap.size.y <= 0.0:
			continue
		var hit := false
		for y in range(int(overlap.position.y), int(overlap.end.y)):
			for x in range(int(overlap.position.x), int(overlap.end.x)):
				var src := upper.region_rect.position + Vector2(x, y) - rect.position
				if art.get_pixel(int(src.x), int(src.y)).a > 0.5:
					hit = true
					break
			if hit:
				break
		if hit:
			out.append(upper)
	return out


## Whether a player box at `at` touches no wall and no prop.
static func is_free(space: PhysicsDirectSpaceState2D, at: Vector2) -> bool:
	var query := _player_query()
	query.transform = Transform2D(0.0, at)
	return space.intersect_shape(query, 1).is_empty()


## One check per leg: a player box walks straight from each of `points` to the next.
static func check_way(test: SceneTreeTest, space: PhysicsDirectSpaceState2D, points: Array[Vector2], label: String) -> void:
	for index in points.size() - 1:
		test.check_eq(_free_part(space, points[index], points[index + 1]), 1.0,
				"The way to the %s from %s to %s is clear" % [label, points[index].round(), points[index + 1].round()])


## Whether a player box walks straight from each of `points` to the next.
static func way_is_free(space: PhysicsDirectSpaceState2D, points: Array[Vector2]) -> bool:
	for index in points.size() - 1:
		if _free_part(space, points[index], points[index + 1]) < 1.0:
			return false
	return true


## The pictures at `paths` are imported lossless and without mipmaps.
static func check_imports(test: SceneTreeTest, paths: Array[String]) -> void:
	for path in paths:
		var text := FileAccess.get_file_as_string(path + ".import")
		test.check(text.contains("compress/mode=0"), "%s is imported lossless" % path.get_file())
		test.check(text.contains("mipmaps/generate=false"), "%s has no mipmaps" % path.get_file())


## How much of the way from `from` to `to` a player box covers before it hits something (1 = all of it).
static func _free_part(space: PhysicsDirectSpaceState2D, from: Vector2, to: Vector2) -> float:
	var query := _player_query()
	query.transform = Transform2D(0.0, from)
	query.motion = to - from
	return space.cast_motion(query)[0]


static func _player_query() -> PhysicsShapeQueryParameters2D:
	var box := RectangleShape2D.new()
	box.size = PLAYER_BOX
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = box
	query.collision_mask = WORLD_LAYER
	return query
