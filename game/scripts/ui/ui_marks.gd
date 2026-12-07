class_name UiMarks
extends RefCounted
## The marks Uiters Pixel has no glyph for (UI_STYLE §5) and a 1 px frame. Everything is filled rects on whole
## pixels: no glyphs, no system font fallback, no antialiasing.

const INK := Color("222034")
const DONE := Color("527a49")
const CURSOR_SIZE := Vector2(4, 7)
const CHECK_SIZE := Vector2(12, 10)
## Row widths of the ▸ cursor, one pixel per row.
const CURSOR_ROWS: Array[int] = [1, 2, 3, 4, 3, 2, 1]
## Cells of the ✓ mark. One cell is 2 px, the size of a font pixel at 25 px.
const CHECK_CELLS: Array[Vector2i] = [
	Vector2i(5, 0),
	Vector2i(4, 1), Vector2i(5, 1),
	Vector2i(0, 2), Vector2i(3, 2), Vector2i(4, 2),
	Vector2i(0, 3), Vector2i(1, 3), Vector2i(2, 3), Vector2i(3, 3),
	Vector2i(1, 4), Vector2i(2, 4),
]
const CHECK_CELL_SIZE := 2


static func draw_cursor(item: CanvasItem, origin: Vector2) -> void:
	for row in CURSOR_ROWS.size():
		item.draw_rect(Rect2(origin + Vector2(0, row), Vector2(CURSOR_ROWS[row], 1)), INK)


static func draw_check(item: CanvasItem, origin: Vector2) -> void:
	var cell_size := Vector2(CHECK_CELL_SIZE, CHECK_CELL_SIZE)
	for cell in CHECK_CELLS:
		item.draw_rect(Rect2(origin + Vector2(cell) * CHECK_CELL_SIZE, cell_size), DONE)


## A 1 px frame just inside `rect`. Four filled rects, because an unfilled draw_rect straddles the pixel grid.
static func draw_frame(item: CanvasItem, rect: Rect2, color: Color) -> void:
	item.draw_rect(Rect2(rect.position, Vector2(rect.size.x, 1)), color)
	item.draw_rect(Rect2(rect.position.x, rect.end.y - 1, rect.size.x, 1), color)
	item.draw_rect(Rect2(rect.position, Vector2(1, rect.size.y)), color)
	item.draw_rect(Rect2(rect.end.x - 1, rect.position.y, 1, rect.size.y), color)


## The favourite mark of the piano's song list, one character a pixel: '#' ink, 'x' the filling.
const HEART: PackedStringArray = [
	".##...##.",
	"#xx#.#xx#",
	"#xxx#xxx#",
	"#xxxxxxx#",
	".#xxxxx#.",
	"..#xxx#..",
	"...#x#...",
	"....#....",
]
const HEART_SIZE := Vector2(9, 8)
const HEART_ON := Color("c46c56")


static func draw_heart(item: CanvasItem, origin: Vector2, on: bool) -> void:
	for y in HEART.size():
		for x in HEART[y].length():
			if HEART[y][x] != ".":
				var color := INK if HEART[y][x] == "#" else (HEART_ON if on else PAPER)
				item.draw_rect(Rect2(origin + Vector2(x, y), Vector2.ONE), color)


## Pixel bitmaps for the world markers (PD-037): '#' ink, 'o' paper, 'g' highlight, '.' empty. One char is one
## MARK_CELL (2 px, the size of a font pixel at 25 px), so the marks read as clearly as the UI text.
const MARK_CELL := 2
const PAPER := Color("eee5cf")
const HIGHLIGHT := Color("e5ac69")
const EXCLAIM: PackedStringArray = [
	".###.", "#ggg#", "#ggg#", "#ggg#", "#ggg#", ".#g#.", ".#g#.", "..#..", ".###.", "#ggg#", ".###.",
]
const BUBBLE: PackedStringArray = [
	".#######.", "#ooooooo#", "#o#o#o#o#", "#ooooooo#", ".#######.", "..#o#....", "..##.....",
]
const EYE: PackedStringArray = [
	"..#####..", ".#ooooo#.", "#oo###oo#", "#oo###oo#", ".#ooooo#.", "..#####..",
]


## Size in pixels of `rows` drawn with draw_bitmap.
static func bitmap_size(rows: PackedStringArray) -> Vector2:
	return Vector2(rows[0].length(), rows.size()) * MARK_CELL


## Draws `rows` with its bottom-centre at `anchor`, on whole pixels.
static func draw_bitmap(item: CanvasItem, anchor: Vector2, rows: PackedStringArray) -> void:
	var size := bitmap_size(rows)
	var origin := (anchor - Vector2(size.x / 2.0, size.y)).floor()
	var cell := Vector2.ONE * MARK_CELL
	for y in rows.size():
		for x in rows[y].length():
			var c := rows[y][x]
			if c == ".":
				continue
			var color := INK if c == "#" else (HIGHLIGHT if c == "g" else PAPER)
			item.draw_rect(Rect2(origin + Vector2(x, y) * MARK_CELL, cell), color)
