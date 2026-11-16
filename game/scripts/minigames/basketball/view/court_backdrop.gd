class_name CourtBackdrop
extends RefCounted
## The backdrop of Ném bóng (G6), pixel art drawn in code after the owner's photo of the court behind Tòa C
## (game/references/basketball/uit_court_1_reference.png): a building with white upper floors (windows, air
## conditioners) and a blue ground floor, a row of tall slim trees whose crowns cover most of it, a low hedge with round
## bushes, a paved strip and the small portable hoop on the right. Colours from upl_core_v1; a fixed seed draws the
## same picture every time. The bottom row is the ground at ShootoutParams.backdrop_y; CourtView places it by the
## camera and draws it at 1:1, so pixels stay whole. No real signs or names are drawn.

const WIDTH := 800
const HEIGHT := 190
const SEED := 1607
const SKY := Color("8bbbc1")
const WALL := Color("eee5cf")
const WALL_SHADE := Color("c7c7b3")
const WALL_DARK := Color("9b9c91")
const FRAME := Color("696a6a")
const GLASS := Color("3f3f55")
const INK := Color("222034")
const BLUE := Color("558999")
const BLUE_LIGHT := Color("8bbbc1")
const BLUE_DARK := Color("35566b")
const TRUNK := Color("674c3b")
const TRUNK_SHADE := Color("70483f")
const LEAVES := [Color("365b3d"), Color("527a49"), Color("71936b")]
const LEAF_LIGHT := Color("a4bb72")
## Leaf colours by weight: mostly the two darker greens, as in the photo.
const SHADES := [0, 0, 1, 1, 1, 2]
const RIM := Color("c46c56")
## Rows: the top of the blue ground floor, the building's base, the hedge's base (the paving starts there).
const BLUE_TOP := 108
const BASE := 160
const HEDGE := 174
const BAY := 52
const TREES := [96, 248, 412, 572, 734]


## The backdrop as an image (bottom-centre = the ground straight behind the hoop).
static func build() -> Image:
	var image := Image.create_empty(WIDTH, HEIGHT, false, Image.FORMAT_RGBA8)
	image.fill(SKY)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	_building(image)
	_hedge(image, rng)
	_trees(image, rng)
	_portable_hoop(image, 560)
	return image


static func _rect(image: Image, x: int, y: int, w: int, h: int, colour: Color) -> void:
	var area := Rect2i(x, y, w, h).intersection(Rect2i(0, 0, WIDTH, HEIGHT))
	if area.has_area():
		image.fill_rect(area, colour)


static func _disc(image: Image, cx: int, cy: int, radius: int, colour: Color) -> void:
	for y in range(cy - radius, cy + radius + 1):
		for x in range(cx - radius, cx + radius + 1):
			if (x - cx) * (x - cx) + (y - cy) * (y - cy) <= radius * radius and x >= 0 and y >= 0 and x < WIDTH and y < HEIGHT:
				image.set_pixel(x, y, colour)


## White upper floors with slabs, piers, windows and air conditioners; a blue ground floor with columns and dark glass.
static func _building(image: Image) -> void:
	_rect(image, 24, 4, WIDTH - 24, BLUE_TOP - 4, WALL)
	for slab_y: int in [4, 40, 76]:
		_rect(image, 24, slab_y + 30, WIDTH - 24, 4, WALL_SHADE)
		_rect(image, 24, slab_y + 34, WIDTH - 24, 1, WALL_DARK)
	for bay_x in range(24, WIDTH, BAY):
		_rect(image, bay_x, 4, 5, BLUE_TOP - 4, WALL_SHADE)
		for floor_y: int in [8, 44, 80]:
			for pane_x: int in [bay_x + 9, bay_x + 29]:
				_rect(image, pane_x, floor_y, 16, 22, FRAME)
				_rect(image, pane_x + 1, floor_y + 1, 14, 20, GLASS)
				_rect(image, pane_x + 7, floor_y + 1, 1, 20, FRAME)
			if floor_y > 8:
				_rect(image, bay_x + 12, floor_y - 7, 9, 6, WALL_SHADE)
				_rect(image, bay_x + 12, floor_y - 2, 9, 1, WALL_DARK)
				_rect(image, bay_x + 15, floor_y - 5, 3, 2, FRAME)
	_rect(image, 0, BLUE_TOP, WIDTH, BASE - BLUE_TOP, BLUE)
	_rect(image, 0, BLUE_TOP, WIDTH, 3, BLUE_LIGHT)
	_rect(image, 0, BLUE_TOP + 3, WIDTH, 5, BLUE_DARK)
	for bay_x in range(24, WIDTH, BAY):
		_rect(image, bay_x, BLUE_TOP + 8, 7, BASE - BLUE_TOP - 8, BLUE_LIGHT)
		_rect(image, bay_x + 12, BLUE_TOP + 16, 34, 30, FRAME)
		_rect(image, bay_x + 13, BLUE_TOP + 17, 32, 28, INK)
		for mullion: int in [bay_x + 23, bay_x + 34]:
			_rect(image, mullion, BLUE_TOP + 17, 1, 28, GLASS)
	_rect(image, 0, BASE - 3, WIDTH, 3, BLUE_DARK)
	# The side wing on the left, set back: a plain blue wall.
	_rect(image, 0, 4, 24, BLUE_TOP - 4, BLUE_LIGHT)
	for wing_y in range(10, BLUE_TOP - 6, 14):
		_rect(image, 4, wing_y, 16, 2, BLUE)


## Slim trunks down to the paving and crowns of overlapping leaf blobs with light flecks.
static func _trees(image: Image, rng: RandomNumberGenerator) -> void:
	for trunk_x: int in TREES:
		_rect(image, trunk_x, 30, 4, HEIGHT - 30, TRUNK)
		_rect(image, trunk_x + 3, 30, 1, HEIGHT - 30, TRUNK_SHADE)
		_rect(image, trunk_x - 6, 60, 7, 2, TRUNK)
	for trunk_x: int in TREES:
		for blob in 42:
			var x := trunk_x + rng.randi_range(-78, 78)
			var y := rng.randi_range(-8, 76 - absi(x - trunk_x) / 3)
			_disc(image, x, y, rng.randi_range(8, 17), LEAVES[SHADES[rng.randi_range(0, SHADES.size() - 1)]])
		for fleck in 60:
			var x := trunk_x + rng.randi_range(-70, 70)
			var y := rng.randi_range(0, 70)
			if image.get_pixel(clampi(x, 0, WIDTH - 1), y) != WALL:
				_rect(image, x, y, 2, 1, LEAF_LIGHT)


## The low hedge along the building, round bushes on it, and the paving in front.
static func _hedge(image: Image, rng: RandomNumberGenerator) -> void:
	_rect(image, 0, BASE - 2, WIDTH, HEDGE - BASE + 2, LEAVES[0])
	for x in range(0, WIDTH, 6):
		_disc(image, x + 3, BASE - 1, 3, LEAVES[1])
	for bush_x in range(48, WIDTH, 104):
		var cx := bush_x + rng.randi_range(-6, 6)
		_disc(image, cx, BASE - 8, 13, LEAVES[0])
		_disc(image, cx - 2, BASE - 10, 11, LEAVES[1])
		_disc(image, cx - 5, BASE - 15, 4, LEAVES[2])
	_rect(image, 0, HEDGE, WIDTH, HEIGHT - HEDGE, WALL_DARK)
	for seam in range(0, WIDTH, 14):
		_rect(image, seam, HEDGE + 1, 1, HEIGHT - HEDGE - 1, WALL_SHADE)
	_rect(image, 0, HEDGE, WIDTH, 1, WALL_SHADE)


## The small portable hoop that stands on the paving to the right of the main one.
static func _portable_hoop(image: Image, x: int) -> void:
	_rect(image, x - 1, 112, 3, HEIGHT - 112, WALL)
	_rect(image, x - 8, HEIGHT - 4, 17, 4, WALL_SHADE)
	_rect(image, x - 18, 88, 37, 26, INK)
	_rect(image, x - 17, 89, 35, 24, WALL)
	_rect(image, x - 7, 99, 15, 11, INK)
	_rect(image, x - 6, 100, 13, 9, WALL)
	_rect(image, x - 6, 111, 13, 2, RIM)
	for strand: int in [x - 5, x - 1, x + 3, x + 6]:
		_rect(image, strand, 113, 1, 6, WALL_SHADE)
