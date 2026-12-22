"""Hair of char_paperdoll_v04: 8 styles, each with its `_capped` sheet for the hats that cover the hair.

Every style has its own outline, so it can be told at 1x: a tuft, a parting, a cloud of curls, a high tail, a straight
curtain with a fringe, a knot on top. Letters: `x` is lit, + lighter, - and = darker, 0-3 pinned, `r` the hair tie, `s`
silver. A tail is a part of its own: it follows the head one frame late in the walk.
"""
from __future__ import annotations

from forms import STRANDS, Layer, Pixel, cells, paint, pieces
from rig import BOB, Rig

Part = tuple[int, list[str]]

HAIR: dict[str, dict[str, Part]] = {
	## Swept to the viewer's right, with a loose tuft on the crown.
	"short": {
		"down": (1, [
			"............xx..........",
			"........xx+++xxxx.......",
			"......xx+++xxxxxxx......",
			"......x+++xxxxxxxx......",
			"......x+xxxxxxxxxxx.....",
			"......xxxxxxx-xxxx......",
			"......xxxx-x..-xxx......",
			"......xx.......xxx......",
			"......2..........2......",
		]),
		"right": (1, [
			"............xx..........",
			"........xxx+++xxx.......",
			"......xxx+++xxxxxx......",
			"......x+++xxxxxxxxx.....",
			"......x+xxxxxxxxxxx.....",
			"......xxxxxxxxxx-xx.....",
			"......xxxxxxx-x..-......",
			"......xxxxx-............",
			"......xxxx-.............",
			"......-xx-..............",
			".......-................",
		]),
		"up": (1, [
			"..........xx............",
			".......xx+++xxxx........",
			"......xx+++xxxxxxx......",
			"......x+++xxxxxxxx......",
			".....xx+xxxxxxxxxx......",
			"......xxxxxxxxxxxx......",
			"......xxxxxxxxxxxx......",
			"......xxxxxxxxxxxx......",
			"......-xxx-xxx-xx-......",
			".......-xx-xxx-x-.......",
			"........-x.-x.--........",
		]),
	},
	## Combed: a parting on the character's right, the long side swept over, the forehead bare under it.
	"side_part": {
		"down": (1, [
			"..........xxxxxx........",
			"........=x+++xxxxx......",
			".......x=x++++xxxxx.....",
			"......x+=x+++xxxxxx.....",
			"......x+-..xxxxxxxx.....",
			"......x-....-xxxxxx.....",
			"......x.......-xxxx.....",
			"......2.........-xx.....",
			".................-......",
		]),
		"right": (1, [
			".........xxxxxxxx.......",
			".......xxx++++xxxx......",
			"......xxx++++xxxxxx.....",
			"......xx+++xxxxxxxxx....",
			"......x+x========xxx....",
			"......xxxxxxxx-..-x.....",
			"......xxxxxx-...........",
			"......xxxx-.............",
			"......xxx-..............",
			".......x-...............",
		]),
		"up": (1, [
			"........xxxxxx..........",
			"......xxx++xxx=x........",
			".....xxx++xxxx=xx.......",
			".....xx++xxxxxx=xx......",
			".....xx+xxxxxxxxxx......",
			".....xxxxxxxxxxxxx......",
			".....-xxxxxxxxxxxx......",
			"......xxxxxxxxxxxx......",
			"......-xxxxxxxxxx-......",
			".......-xxxxxxxx-.......",
			"........=======.........",
		]),
	},
	## A cloud of curls, wider than the head all round.
	"curly": {
		"down": (1, [
			"........xx.xxx..xx......",
			"......x+xxx++xxxxxxx....",
			".....x++x-x+xx-x+xxx....",
			"....xx+x-xxx-xx+xx-xx...",
			"....x+x-x++x-x+x-xxxx...",
			".....xx-x+x-xx+x-xx-....",
			"....x+x-xx-xxx-xx-xxx...",
			"....x+x.-....-..x-xxx...",
			".....x-..........xx-....",
			"....-x...........-xx....",
			".....-............-.....",
		]),
		"right": (1, [
			".......xx.xxx.xxx.......",
			".....xx+xx++xxx+xxx.....",
			"....x++x-x+x-xx+xxxx....",
			"...xx+x-xx+x-xxx-xxxx...",
			"...x+x-x++x-x+xx-xxx....",
			"....xx-x+x-xx+x-xxxxx...",
			"...x+x-xx-xxx-x.x-xx....",
			"...x+xx-x+x-x....-......",
			"....xx-xx+x-............",
			"...-x+x-xx-.............",
			"....-xx-x-..............",
			"......-.-...............",
		]),
		"up": (1, [
			".......xx.xxx.xxx.......",
			".....xx+xx++xxxxxxx.....",
			"....x++x-x+xx-x+xxxx....",
			"...xx+x-xxx-xx+xx-xxx...",
			"...x+x-x++x-x+x-xxxx....",
			"....xx-x+x-xx+x-xx-xx...",
			"...x+x-xx-xxx-xx-xxxx...",
			"...x+xx-x+x-x+x-xx-x....",
			"....xx-xx+x-xxx-xxxx....",
			"....-x+x-xx-x+x-xx-.....",
			".....-xx-x-xx-x-x-......",
			".......-..-..-.-........",
		]),
	},
	## Tied high; the tail falls over the character's left shoulder, so it shows from the front and from behind.
	"ponytail": {
		"down": (2, [
			"........xxx++xxx........",
			".......x+++xxxxxx.......",
			"......x+++xxxxxxxxr.....",
			"......x+xxxxxxxxxxr.....",
			"......xxxxxxxxxxxx......",
			"......xxxx-xxx-xxx......",
			"......xx-......-xx......",
			"......xx........xx......",
			"......xx........xx......",
			"......-x........x-......",
			".......-........-.......",
		]),
		"right": (2, [
			".........xxx++xx........",
			".......xx+++xxxxx.......",
			"......xx+++xxxxxxx......",
			".....rxx+xxxxxxxxx......",
			".....rxxxxxxxxxxxx......",
			"......xxxxxxxx-xxx......",
			"......xxxxxx-...-x......",
			"......-xxxx-............",
			".......-xxx-............",
			"........-.x-............",
			"..........-.............",
		]),
		"up": (2, [
			"........xx++xxxx........",
			".......x+++xxxxxx.......",
			"......x++xxxxxxxxx......",
			"......x+x-rrrxxxxx......",
			"......xx-xxxxx-xxx......",
			"......xx-xxxxx-xxx......",
			"......x-xxxxx-xxxx......",
			"......x-xxxxx-xxx-......",
			"......-xxxxxx-xx-.......",
		]),
	},
	## A straight fringe and a curtain to the chest.
	"long": {
		"down": (1, [
			".........xxxxxx.........",
			".......xx+++xxxxx.......",
			"......xx+++xxxxxxx......",
			"......x+++xxxxxxxx......",
			".....xx++xxxxxxxxxx.....",
			".....x+xxxxxxxxxxxx.....",
			".....x+xx-xxx-xx-xx.....",
			".....x+..........xx.....",
			".....x+..........xx.....",
			".....x+..........xx.....",
			".....xx..........xx.....",
			".....xxx........xxx.....",
			".....x+x........xxx.....",
			".....x+x........x-x.....",
			".....x+x........x-x.....",
			".....xxx........xxx.....",
			".....-xx........xx-.....",
			"......-..........-......",
		]),
		"right": (1, [
			".........xxxxxxx........",
			".......xxx+++xxxx.......",
			"......xx++++xxxxxx......",
			".....xx+++xxxxxxxx......",
			".....x+++xxxxxxxxxx.....",
			".....x++xxxxxxxxxxx.....",
			".....x+xxxxxxxx-xxx.....",
			".....x+x-xxxx-..........",
			".....x+x-xxx-...........",
			".....x+x-xxx-...........",
			".....x+x-xx-............",
			".....x+x-xx-............",
			".....x+x-xx-............",
			".....x+x-x-.............",
			".....xxx-x-.............",
			".....xxx-x-.............",
			".....-xx-x..............",
			"......-xx-..............",
			".......--...............",
		]),
		"up": (1, [
			".........xxxxxx.........",
			".......xx+++xxxx........",
			"......xx+++xxxxxxx......",
			"......x+++xxxxxxxx......",
			".....xx++xxxxxxxxxx.....",
			".....x++xxxxxxxxxxx.....",
			".....x++xxxxxxxxxxx.....",
			".....x+xxxxxxxxxxxx.....",
			".....x+x-xxxx-xxxxx.....",
			".....x+x-x+xx-xx-xx.....",
			".....x+x-x+xx-xx-xx.....",
			".....x+x-x+xx-xx-xx.....",
			".....xxx-x+xx-xx-xx.....",
			".....xxx-x+xx-xx-xx.....",
			".....xxx-xxxx-xx-xx.....",
			".....-xx-xxxx-xx-x-.....",
			"......xx-xxx--xx-x......",
			"......-x-xxx-xx--.......",
			".......-.-x-.-..........",
		]),
	},
	## A knot on top, the front parted, a thin lock before each ear.
	"bun": {
		"down": (1, [
			".........xxxxxx.........",
			".........0++xxx.........",
			"........==xxxx==........",
			".......xx+====xxx.......",
			"......x+++x--xxxxx......",
			"......x++x-..-xxxx......",
			"......xxx-....-xxx......",
			"......x-........-x......",
			"......x..........x......",
			"......x..........x......",
			"......x..........x......",
			"......-..........-......",
		]),
		"right": (1, [
			"....xxxxx...............",
			"...x++xxxx.xxxx.........",
			"...x+xxxx=xx+++xx.......",
			"...xxxxx=xx+++xxxx......",
			"....xx-=xx++xxxxxxx.....",
			"......=xxx+xxxxx-xx.....",
			"......xxxxxxxx-...-.....",
			"......-xxxx-x...........",
			".......-xx-.x...........",
			"........--..x...........",
			"............x...........",
			"............-...........",
		]),
		"up": (1, [
			".........xxxxxx.........",
			"........x++xxxxx........",
			".......=x++xxxxx=.......",
			"......xx=xxxxxx=xx......",
			"......x++======xxx......",
			"......x++x-xx-xxxx......",
			"......x+xx-xx-xxxx......",
			"......-xxx-xx-xxx-......",
			".......-xx-xx-xx-.......",
			"........--xxxx--........",
			"..........----..........",
		]),
	},
	## The lecturer's comb-over, silver at the temples.
	"lecturer_silver": {
		"down": (1, [
			".........xxxxxxx........",
			".......x=x+++xxxx.......",
			"......xx=x+++xxxxx......",
			"......xx=x++xxxxxx......",
			"......ss-...xxxxss......",
			"......ss......-xss......",
			"......ss........ss......",
			"......s..........s......",
		]),
		"right": (1, [
			".........xxxxxxx........",
			".......xxx++++xxx.......",
			"......xxx++++xxxxx......",
			"......xx+++xxxxxxxx.....",
			"......x+x=======xxx.....",
			"......xxxxxsss-...-.....",
			"......xxxxssss..........",
			"......-xxss.............",
			".......-ss..............",
			"........s...............",
		]),
		"up": (1, [
			"........xxxxxxx.........",
			".......xx++xxx=x........",
			"......xx++xxxx=xxx......",
			"......x++xxxxxx=xx......",
			"......x+xxxxxxxxxx......",
			"......sxxxxxxxxxxs......",
			"......ssxxxxxxxxss......",
			"......-sxxxxxxxxs-......",
			".......-xxxxxxxx-.......",
			"........========........",
		]),
	},
	## Cropped close, a high hairline.
	"lecturer_short": {
		"down": (2, [
			"........xxxxxxxx........",
			".......x+++xxxxxx.......",
			"......x++xxxxxxxxx......",
			"......xxx=xxxx=xxx......",
			"......xx........xx......",
			"......x..........x......",
			"......2..........2......",
		]),
		"right": (2, [
			"........xxxxxxxx........",
			".......x+++xxxxxx.......",
			"......x++xxxxxxxxx......",
			"......x+xxxxxxxx==......",
			"......xxxxxxxx..........",
			"......xxxxx--...........",
			"......-xxx..............",
			".......-x...............",
			"........-...............",
		]),
		"up": (2, [
			"........xxxxxxxx........",
			".......x++xxxxxxx.......",
			"......x++xxxxxxxxx......",
			"......x+xxxxxxxxxx......",
			"......xxxxxxxxxxxx......",
			"......xxxxxxxxxxxx......",
			"......-xxxxxxxxxx-......",
			".......-xxxxxxxx-.......",
			"........========........",
		]),
	},
}
TAIL: dict[str, dict[str, Part]] = {
	"ponytail": {
		"down": (4, [
			"...................xx...",
			"...................x+x..",
			"...................x+xx.",
			"...................x+xx.",
			"...................xxxx.",
			"...................xxxx.",
			"....................xxx.",
			"....................xx..",
			"....................x...",
		]),
		"right": (4, [
			"...xx...................",
			"..xx+...................",
			".xx+x...................",
			".xx+x...................",
			".xx+x...................",
			".xxxx...................",
			".xxxx...................",
			".-xxx...................",
			"..xxx...................",
			"..-xx...................",
			"...x....................",
		]),
		"up": (6, [
			".........xx+x...........",
			".........x++x...........",
			"........xx+xx...........",
			"........x++x............",
			".......xx+xx............",
			"......xx+xx.............",
			"......x+xxx.............",
			"......x+xxx.............",
			"......xxxx-.............",
			"......-xx-..............",
			".......--...............",
		]),
	},
}
## A covering hat hides the head above this row: a capped sheet keeps no hair there.
HAT_LINE = 6


def hair_layer(r: Rig, style: str, body: Layer, capped: bool = False) -> Layer:
	layer = Layer()
	ramps = {"x": "hair", "r": "red", "s": "silver"}
	y0, rows = HAIR[style][r.src]
	line = HAT_LINE + r.dy if capped else 0

	def seen(part: dict[Pixel, str]) -> dict[Pixel, str]:
		# Beside the hat a capped lock starts one row lower, which leaves room for its own outline.
		return {c: ch for c, ch in part.items() if c[1] >= line + (0 if 6 <= c[0] <= 17 or not capped else 1)}

	paint(layer, seen(r.cells(rows, y0)), ramps, STRANDS, "ball")
	raised = r.raised()
	if style in TAIL and not (r.src == "down" and raised):
		# A raised left arm hides the tail that hangs behind that shoulder.
		y0, rows = TAIL[style][r.src]
		late = r.dy if r.step is None else BOB[r.step - 1]
		paint(layer, seen(cells(rows, y0 + late, r.mirror)), ramps, STRANDS, "ball")
	layer.erase(raised)
	# A raised arm or a hat can cut a lock off: what is left of it goes too.
	for i, piece in enumerate(pieces(layer.px)):
		if len(piece) < 4 or (raised and i > 0):
			layer.erase(piece)
	layer.outline(body.solid)
	layer.erase(raised)
	if capped:
		layer.erase([c for c in layer.px if c[1] < line])
	return layer
