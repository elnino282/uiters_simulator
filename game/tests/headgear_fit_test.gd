extends SceneTreeTest
## godot --headless --path game --script res://tests/headgear_fit_test.gd
## Headgear v02 (PD-080) fits the side-view athlete in every frame of basketball, head football and badminton, with
## every hair style, composed here from the sheets the game draws (no renderer needed):
## - glasses: every eye pixel sits inside a lens (frame on all four sides); no visible glasses pixel floats off the
##   head; the glasses never use the outline colour (#222034), which is also the eyes and the hair line;
## - hats that cover the hair (cap, helmet, santa hat, graduation cap): no hair shows above the hat over the face, or
##   in front of the hat (the hat follows the head's tilt);
## - the scoreboard head (AthleteHead) holds every hat from its top outline down to the chin.

const GLASSES: Array[StringName] = [&"glasses_square", &"glasses_round"]
const HATS: Array[StringName] = [&"freshman_cap", &"helmet_uit", &"santa_hat", &"grad_cap"]
const INK := Color("222034")
## Over the face: from the back of the eye socket to the nose (rel x), where hair above a hat would show.
const FACE_COLUMNS := Vector2i(-8, 14)
## Eight-way neighbours: an arm's outline runs diagonally across the face.
const NEIGHBOURS: Array[Vector2i] = [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 0), Vector2i(1, 0),
		Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1)]
## Lens frames are looked for this far from an eye pixel.
const REACH := 8


func run_tests() -> void:
	for pair: Array in [[VersusArt.new(), "Basketball"], [FootballArt.new(), "Football"], [BadmintonArt.new(), "Badminton"]]:
		var art: VersusArt = pair[0]
		var name: String = pair[1]
		_test_glasses(art, name)
		_test_hats(art, name)
	_test_scoreboard_head()


## (anim, frame) pairs of an art's frame table.
func _frames(art: VersusArt) -> Array[Array]:
	var out: Array[Array] = []
	for anim_name: String in (art.frames.get("anims", {}) as Dictionary):
		for i in int(art.anim(StringName(anim_name)).get("count", 1)):
			out.append([StringName(anim_name), i])
	return out


func _sheet(art: VersusArt, hair: StringName) -> Array[Image]:
	var out: Array[Image] = []
	for tex in art.athlete_layers(0, hair, false):
		out.append(AthleteHead._image_of(tex))
	return out


func _gear_image(id: StringName) -> Image:
	return AthleteHead._image_of(load(VersusArt.HEADGEAR_DIR % String(id)) as Texture2D)


## The pixel of `img` at (x, y) of the frame whose top-left is `corner` (transparent outside the image).
func _at(img: Image, corner: Vector2i, x: int, y: int) -> Color:
	var p := corner + Vector2i(x, y)
	if p.x < 0 or p.y < 0 or p.x >= img.get_width() or p.y >= img.get_height():
		return Color(0, 0, 0, 0)
	return img.get_pixel(p.x, p.y)


func _test_glasses(art: VersusArt, name: String) -> void:
	var size := Vector2i(art.frame_size())
	var origin := Vector2i(art.origin())
	for id in GLASSES:
		var glasses := _gear_image(id)
		var ink_pixels := 0
		for y in glasses.get_height():
			for x in glasses.get_width():
				ink_pixels += int(glasses.get_pixel(x, y).a > 0.5 and glasses.get_pixel(x, y).is_equal_approx(INK))
		check_eq(ink_pixels, 0, "%s: no pixel of %s uses the outline colour" % [name, id])
		var lost := []
		var floating := []
		for frame: Array in _frames(art):
			var corner := Vector2i(art.frame_region(frame[0], frame[1]).position)
			var head := art.anchor(frame[0], "head", frame[1])
			var at := Vector2i(VersusArt.headgear_position([null, false], head, art.tilt(frame[0], frame[1]))) + origin
			var layers := _sheet(art, &"short")
			var body := layers[0]
			var hx := origin.x + int(head.x)
			var hy := origin.y + int(head.y)
			for eye: Vector2i in _eye_pixels(body, corner, Vector2i(hx, hy), size):
				if not _enclosed(glasses, eye.x - at.x, eye.y - at.y):
					lost.append("%s %d (%d,%d)" % [frame[0], frame[1], eye.x - hx, eye.y - hy])
			for hair: StringName in art.frames.get("hair_styles", ["short"]):
				var hair_img := _sheet(art, hair)[2]
				for gy in glasses.get_height():
					for gx in glasses.get_width():
						var fx := at.x + gx
						var fy := at.y + gy
						if glasses.get_pixel(gx, gy).a < 0.5 or _at(hair_img, corner, fx, fy).a > 0.5:
							continue
						if _at(body, corner, fx, fy).a < 0.5:
							floating.append("%s %s %d (%d,%d)" % [hair, frame[0], frame[1], fx - hx, fy - hy])
		check(lost.is_empty(), "%s: every eye sits inside the %s lenses (outside: %s)" % [name, id, lost.slice(0, 6)])
		check(floating.is_empty(), "%s: %s never float off the head (%s)" % [name, id, floating.slice(0, 6)])


## The eyes of a frame: small clusters of outline-coloured pixels lying wholly inside the face from the brow to y +7
## (the mouth starts at +8). A
## hand or arm in front of the face also has outline pixels there, but they run on past the face (or reach its edge).
func _eye_pixels(body: Image, corner: Vector2i, head: Vector2i, size: Vector2i) -> Array[Vector2i]:
	var box := Rect2i(head + Vector2i(-8, -2), Vector2i(21, 10))
	var seen: Dictionary[Vector2i, bool] = {}
	var eyes: Array[Vector2i] = []
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			var start := Vector2i(x, y)
			if seen.has(start) or not _is_ink(body, corner, start):
				continue
			var cluster: Array[Vector2i] = [start]
			seen[start] = true
			var whole := true
			var k := 0
			while k < cluster.size():
				var p := cluster[k]
				k += 1
				if not box.has_point(p) or _on_edge(body, corner, p.x, p.y, size):
					whole = false
				for dir: Vector2i in NEIGHBOURS:
					var q := p + dir
					if not seen.has(q) and _is_ink(body, corner, q) and q.distance_to(start) < 14.0:
						seen[q] = true
						cluster.append(q)
			if whole and cluster.size() <= 16:
				eyes.append_array(cluster)
	return eyes


func _is_ink(img: Image, corner: Vector2i, p: Vector2i) -> bool:
	var c := _at(img, corner, p.x, p.y)
	return c.a > 0.5 and c.is_equal_approx(INK)


## Whether (x, y) of `glasses` has a frame pixel within REACH on its left, right, top and bottom, and none on itself.
func _enclosed(glasses: Image, x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= glasses.get_width() or y >= glasses.get_height() or glasses.get_pixel(x, y).a > 0.5:
		return false
	for dir: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var found := false
		for k in range(1, REACH + 1):
			var p := Vector2i(x, y) + dir * k
			if p.x >= 0 and p.y >= 0 and p.x < glasses.get_width() and p.y < glasses.get_height() and glasses.get_pixel(p.x, p.y).a > 0.5:
				found = true
				break
		if not found:
			return false
	return true


func _on_edge(img: Image, corner: Vector2i, x: int, y: int, size: Vector2i) -> bool:
	for dir: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var p := Vector2i(x, y) + dir
		if p.x < 0 or p.y < 0 or p.x >= size.x or p.y >= size.y or _at(img, corner, p.x, p.y).a < 0.5:
			return true
	return false


func _test_hats(art: VersusArt, name: String) -> void:
	var origin := Vector2i(art.origin())
	for id in HATS:
		var hat := _gear_image(id)
		var poking := []
		for hair: StringName in art.frames.get("hair_styles", ["short"]):
			var hair_img := _sheet(art, hair)[2]
			for frame: Array in _frames(art):
				var corner := Vector2i(art.frame_region(frame[0], frame[1]).position)
				var head := art.anchor(frame[0], "head", frame[1])
				var at := Vector2i(VersusArt.headgear_position([null, true], head, art.tilt(frame[0], frame[1]))) + origin
				var hx := origin.x + int(head.x)
				# Per column over the face: the hat's top row; hair above it shows through.
				for dx in range(FACE_COLUMNS.x, FACE_COLUMNS.y + 1):
					var fx := hx + dx
					var top := -1
					for gy in hat.get_height():
						var gx := fx - at.x
						if gx >= 0 and gx < hat.get_width() and hat.get_pixel(gx, gy).a > 0.5:
							top = at.y + gy
							break
					if top < 0:
						continue
					for fy in range(maxi(top - 12, 0), top):
						if _at(hair_img, corner, fx, fy).a > 0.5:
							poking.append("%s %s %d x%+d" % [hair, frame[0], frame[1], dx])
							break
				# In front: in every row the hat covers, no hair pixel further forward than the hat.
				for gy in hat.get_height():
					var front := -1
					for gx in range(hat.get_width() - 1, -1, -1):
						if hat.get_pixel(gx, gy).a > 0.5:
							front = at.x + gx
							break
					if front < 0 or at.y + gy > origin.y + int(head.y) - 8:
						continue
					for fx in range(front + 1, front + 6):
						if _at(hair_img, corner, fx, at.y + gy).a > 0.5:
							poking.append("%s %s %d front y%+d" % [hair, frame[0], frame[1], at.y + gy - origin.y - int(head.y)])
							break
		check(poking.is_empty(), "%s: no hair shows through or in front of the %s (%d places, e.g. %s)" % [name, id, poking.size(), poking.slice(0, 6)])


func _test_scoreboard_head() -> void:
	for id: StringName in HATS + [&"headband", &"headphones"]:
		var hat := _gear_image(id)
		var used := hat.get_used_rect()
		var top := used.position.y + int(VersusArt.HEADGEAR_ORIGIN.y)
		var bottom := used.end.y + int(VersusArt.HEADGEAR_ORIGIN.y)
		check(top >= AthleteHead.CROP_FROM.y, "The scoreboard head holds the top of the %s (%d >= %d)" % [id, top, AthleteHead.CROP_FROM.y])
		check(bottom <= AthleteHead.CROP_FROM.y + AthleteHead.CROP.y or id == &"helmet_uit",
				"and its bottom (%d)" % bottom)
	var art := VersusArt.new()
	var look := AvatarLook.new()
	look.set_id(&"glasses", &"glasses_round")
	look.set_id(&"accessory", &"santa_hat")
	var small := AthleteHead.small(art, look, 0).get_image()
	check_eq(small.get_size(), Vector2i(AthleteHead.CROP / 2), "The scoreboard head is half the box")
	var gold := false
	for y in small.get_height():
		for x in small.get_width():
			gold = gold or small.get_pixel(x, y).is_equal_approx(Color("e5ac47"))
	check(gold, "and draws the round glasses' gold frame at half size")
