"""What a character wears on the head or carries: glasses, hats, backpacks and held things of char_paperdoll_v04.

Masks as in clothes.py: `x` is the item lit by its form, + lighter, - and = darker, other letters the item's own details.
The rows facing right hold no pinned light, because the left row is the same shape lit again.
"""
from __future__ import annotations

from dataclasses import dataclass, field

from forms import CLOTH, OUTLINE, PALE, RAMPS, STRANDS, WHITE, Colour, Layer, Pixel, paint, pieces
from hair import HAIR
from rig import Rig

R = RAMPS
GOLD, BLUE, RED, DARK = R["gold"], R["uit_blue"], R["red"], R["dark"]
Part = tuple[int, list[str]]


@dataclass(frozen=True)
class Item:
	ramp: str
	parts: dict[str, Part]
	letters: dict[str, str] = field(default_factory=dict)
	fixed: dict[str, Colour] = field(default_factory=dict)
	## Worn on the whole hair, which shows all round it.
	on_hair: bool = False


# -- hats -----------------------------------------------------------------------------------------------------------------
## The hats that cover the hair hide everything above hair.HAT_LINE.
HATS: dict[str, Item] = {
	"freshman_cap": Item("uit_blue", {
		"down": (1, [
			"........xxxxxxxx........",
			".......xxxxxxxxxx.......",
			"......xxxxxwwxxxxx......",
			"......xxxxxwwxxxxx......",
			"......xxxxxxxxxxxx......",
			".....++xxxxxxxxxxxx.....",
			"......333333333333......",
		]),
		"right": (1, [
			"........xxxxxxxx........",
			"......xxxxxxxxxxxx......",
			"......xxxxxxxxxxwxx.....",
			"......xxxxxxxxxxwxx.....",
			"......xxxxxxxxxxxxx.....",
			"......--------xxxxxxx...",
			"...............333333...",
		]),
		"up": (1, [
			"........xxxxxxxx........",
			".......xxxxxxxxxx.......",
			"......xxxxxxxxxxxx......",
			"......xxxxxxxxxxxx......",
			"......xxxx3333xxxx......",
			"......------------......",
		]),
	}, fixed={"w": WHITE}),
	"helmet_uit": Item("uit_blue", {
		"down": (1, [
			".......xxxxxxxxxx.......",
			"......xx++xxxxxxxx......",
			".....xx++xxxxxxxxxx.....",
			".....xxxxxxxxxxxxxx.....",
			".....cccbbcbcbbbccc.....",
			".....kkkkkkkkkkkkkk.....",
			"......nnnnnnnnnnnn......",
		]),
		"right": (1, [
			".......xxxxxxxxx........",
			".....xxxxxxxxxxxxx......",
			".....xxxxxxxxxxxxxx.....",
			"....xxxxxxxxxxxxxxx.....",
			"....ccccbbcbcbbbccc.....",
			"....xxxxxxx----kkkkkk...",
			".....======.....nnnnnn..",
			"..........k.............",
			"..........k.............",
			"...........k............",
			"............k...........",
		]),
		"up": (1, [
			".......xxxxxxxxxx.......",
			"......xx++xxxxxxxx......",
			".....xx++xxxxxxxxxx.....",
			".....xxxxxxxxxxxxxx.....",
			".....cccbbcbcbbbccc.....",
			".....xxxxxxxxxxxxxx.....",
			"......------------......",
		]),
	}, {"c": "polo"}, {"b": BLUE[1], "k": DARK[2], "n": OUTLINE}),
	"grad_cap": Item("gown", {
		"down": (1, [
			"..........0000..........",
			".......0000gg0000.......",
			"....00000000gg000000....",
			"....2110000001gg1121....",
			"......22110011222g......",
			"......xxxxxxxxxx-g......",
			".......--------.gg......",
			"................hh......",
		]),
		"right": (1, [
			"..........xxxx..........",
			".......++++gg+++++......",
			"....++++++++gg++++++....",
			"....-xx++++++xggxxx-....",
			"......--xxxxxxx--g......",
			"......xxxxxxxxxx-g......",
			".......--------.gg......",
			"................hh......",
		]),
		"up": (1, [
			"..........0000..........",
			".......0000gg0000.......",
			"....000000gg00000000....",
			"....2110gg0000001121....",
			"......g2110011222x......",
			"......g-xxxxxxxxxx......",
			"......gg.--------.......",
			"......hh................",
		]),
	}, fixed={"g": GOLD[1], "h": GOLD[2]}),
	"santa_hat": Item("xyt", {
		"down": (1, [
			".........xxxxx..........",
			".......xxxxxxxxxx.......",
			"......xxxxxxxxxxxxxc....",
			"......xxxxxxxxxx-xccc...",
			".....cccccccccccccccc...",
			".....cccccccccccccc.....",
		]),
		"right": (1, [
			".........xxxxxx.........",
			".......xxxxxxxxxx.......",
			"....cxxxxxxxxxxxxx......",
			"...cccx-xxxxxxxxxxx.....",
			"...cccccccccccccccc.....",
			".....cccccccccccccc.....",
		]),
		"up": (1, [
			"..........xxxxx.........",
			".......xxxxxxxxxx.......",
			"....cxxxxxxxxxxxxx......",
			"...cccx-xxxxxxxxxx......",
			"...cccccccccccccccc.....",
			".....cccccccccccccc.....",
		]),
	}, {"c": "cream"}),
	"guard_cap": Item("navy", {
		"down": (1, [
			".......xxxxxxxxxx.......",
			"....xxxxxxxxxxxxxxxx....",
			"....xxxxxxxhgxxxxxxx....",
			".....-----xggx-----.....",
			"......gghggggggggo......",
			"......kknnnnnnnnnn......",
			".......nnnnnnnnnn.......",
		]),
		"right": (1, [
			".......xxxxxxxxxx.......",
			"....xxxxxxxxxxxxxxxx....",
			"....xxxxxxxxxxxxxxhx....",
			".....----------xxxg.....",
			"......gggggggggggg......",
			"......--------nnnnnn....",
			"................nnnnn...",
		]),
		"up": (1, [
			".......xxxxxxxxxx.......",
			"....xxxxxxxxxxxxxxxx....",
			"....xxxxxxxxxxxxxxxx....",
			".....--------------.....",
			"......gghggggggggo......",
			"......------------......",
		]),
	}, fixed={"g": GOLD[1], "h": GOLD[0], "o": GOLD[2], "k": DARK[2], "n": OUTLINE}),
	"headband": Item("red", {
		"down": (4, ["......xxxxxxxxxxxx......", "......cccccccccccc......", "......xxxxxxxxxxxx......"]),
		"right": (4, ["......xxxxxxxxxxxxx.....", "......ccccccccccccc.....", "......xxxxxxxxxxxx......"]),
		"up": (4, ["......xxxxxxxxxxxx......", "......cccccccccccc......", "......xxxxxxxxxxxx......"]),
	}, {"c": "cream"}, on_hair=True),
	"headphones": Item("dark", {
		"down": (1, [
			".......bbbbbbbbbb.......",
			"......bb........bb......",
			".....bb..........bb.....",
			".....b............b.....",
			".....b............b.....",
			".....b............b.....",
			"....tk............kt....",
			"....tk............kt....",
			"....tk............kt....",
			"....uk............ku....",
		]),
		"right": (1, [
			"..........bb............",
			"..........bb............",
			"..........bb............",
			"..........bb............",
			"..........bb............",
			"..........bb............",
			".........kkkk...........",
			"........kkttkk..........",
			"........kktukk..........",
			".........kkkk...........",
		]),
		"up": (1, [
			".......bbbbbbbbbb.......",
			"......bb........bb......",
			".....bb..........bb.....",
			".....b............b.....",
			".....b............b.....",
			".....b............b.....",
			"....tk............kt....",
			"....tk............kt....",
			"....tk............kt....",
			"....uk............ku....",
		]),
	}, fixed={"b": DARK[1], "k": DARK[2], "t": R["cool"][1], "u": R["cool"][2]}, on_hair=True),
}


def hat_layer(r: Rig, name: str, body: Layer) -> Layer:
	item = HATS[name]
	layer = Layer()
	y0, rows = item.parts[r.src]
	part = r.cells(rows, y0)
	paint(layer, part, {"x": item.ramp}, STRANDS, "ball", fixed=item.fixed)
	for letter, ramp in item.letters.items():
		paint(layer, {c: "x" for c, ch in part.items() if ch == letter}, {"x": ramp}, PALE, "cyl")
	raised = r.raised()
	layer.erase(raised)
	# No line between the hat and the hair or face under it: the hat's own dark edge is enough.
	under = {(r.x(x), y + r.dy) for x in range(6, 18) for y in range(6, 14)}
	if item.on_hair:
		# Where every hair style lies under it.
		under |= set.intersection(*(set(r.cells(rows, y0)) for y0, rows in (style[r.src] for style in HAIR.values())))
	layer.outline(body.solid | under)
	layer.erase(raised)
	return layer


# -- glasses --------------------------------------------------------------------------------------------------------------
## The frame is open towards the nose and has almost no rim below, so the eyes and the mouth stand alone. `w` is the glint
## in each lens; eyes closed by a smile leave no room for it.
GLASSES: dict[str, dict[str, Part]] = {
	"square": {
		"down": (8, [
			".......ffff..ffff.......",
			"......ffw..ffw..ff......",
			".......f........f.......",
		]),
		"right": (8, [
			"............ffff........",
			"..........bbfw..........",
			"............f...........",
		]),
	},
	"round": {
		"down": (8, [
			"........fff..fff........",
			"......bfw..bbw..fb......",
			".......f........f.......",
			"........e......e........",
		]),
		"right": (8, [
			".............fff........",
			"..........bbfw..........",
			"............f...........",
			".............e..........",
		]),
	},
}
FRAME = {
	"square": {"f": OUTLINE, "b": DARK[2], "w": WHITE},
	"round": {"f": GOLD[3], "e": GOLD[2], "b": GOLD[2], "w": WHITE},
}


def glasses_layer(r: Rig, name: str) -> Layer:
	layer = Layer()
	if r.src != "up":
		y0, rows = GLASSES[name][r.src]
		for cell, ch in r.cells(rows, y0).items():
			if ch != "w" or r.face != "happy":
				layer.put(*cell, FRAME[name][ch])
		layer.erase(r.raised())
	return layer


# -- backpacks ------------------------------------------------------------------------------------------------------------
BAGS = {"uit_red": "red", "uit_yellow": "yellow"}
BAG: dict[str, Part] = {
	## The straps, with a coloured edge.
	"down": (14, [
		"........xt....xt........",
		"........xt....xt........",
		"........xt....xt........",
		"........xt....xt........",
		"........xt....xt........",
		"........xt....xt........",
		"........x......x........",
	]),
	"right": (14, [
		"....xxxx...xx...........",
		"...xxxxxx...xx..........",
		"...xtxxxx....x..........",
		"...xtxxxx....x..........",
		"...xtxxxx....x..........",
		"...xtxxxx....x..........",
		"...xtmmmm...x...........",
		"...xxmmmm...............",
		"....xxxx................",
	]),
	"up": (13, [
		"..........xxxx..........",
		"........xxxxxxxx........",
		".......xxxxxxxxxx.......",
		".......xtxxxxxxxx.......",
		".......xttttttttx.......",
		".......xtxxxxxxxx.......",
		".......xtxxwwxxxx.......",
		".......xtxwxxwxxx.......",
		".......xtxxxxxxxm.......",
		".......xxxxxxxxxm.......",
		"........xxxxxxxx........",
	]),
}


def bag_layer(r: Rig, name: str, body: Layer) -> Layer:
	layer = Layer()
	y0, rows = BAG[r.src]
	paint(layer, r.cells(rows, y0), {"x": "navy", "t": BAGS[name]}, CLOTH, "cyl", fixed={"w": WHITE, "m": DARK[2]})
	if r.src == "right":
		# The near arm swings in front of the bag and the strap.
		layer.erase(r.arms[-1].part)
		inside = body.solid
	elif r.src == "up":
		layer.erase(r.raised())
		inside = set()
	else:
		inside = body.solid
	for piece in pieces(layer.px):
		if len(piece) < 4:
			layer.erase(piece)
	layer.outline(inside)
	return layer


# -- held things ----------------------------------------------------------------------------------------------------------
@dataclass(frozen=True)
class Held:
	"""`rows` is the thing itself; `grip` its cell that lies in the hand, `rest` that cell when it stands on the lap."""
	ramp: str
	rows: list[str]
	grip: Pixel
	rest: Pixel
	letters: dict[str, str] = field(default_factory=dict)
	fixed: dict[str, Colour] = field(default_factory=dict)


HELD: dict[str, Held] = {
	"power_strip": Held("polo", [
		".kk.",
		"xxxx",
		"xrrx",
		"xxxx",
		"xkkx",
		"xxxx",
		"xkkx",
		"xxxx",
	], (1, 1), (1, 6), fixed={"k": OUTLINE, "r": RED[1]}),
	"thesis": Held("red", [
		"xxxxxx",
		"gxxxxx",
		"xxxggx",
		"xxxggx",
		"gxxxxx",
		"xxxxxx",
		"cccccc",
	], (2, 1), (2, 5), {"c": "cream"}, {"g": GOLD[1]}),
	"diploma": Held("cream", [
		"xxxx",
		"xxxx",
		"xxxx",
		"rrrr",
		"xggx",
		"xxrx",
		"xxxx",
		"xxxx",
	], (1, 1), (1, 6), fixed={"r": RED[1], "g": GOLD[1]}),
	"uit_folder": Held("uit_blue", [
		".ccccc",
		"xxxxxx",
		"xxxxxx",
		"xwwwxx",
		"xwwwxx",
		"xxxxxx",
		"xxxxxx",
	], (2, 1), (2, 5), {"c": "cream"}, {"w": WHITE}),
	"lecture_notes": Held("cream", [
		"xbbbx",
		"xxxxx",
		"xttxx",
		"xxxxx",
		"xtttx",
		"xxxxx",
		"xttxx",
	], (2, 1), (2, 5), fixed={"b": BLUE[1], "t": DARK[0]}),
}


def held_layer(r: Rig, name: str) -> Layer:
	layer = Layer()
	if r.hand is None:
		return layer
	item = HELD[name]
	arm = next(a for a in r.arms if r.hand in a.part)
	gx, gy = item.rest if r.column == "sit" else item.grip
	# The thing lies away from the body: to the left of the viewer's left hand.
	flip = arm.mirror if r.src == "right" else not arm.mirror
	part: dict[Pixel, str] = {}
	for j, row in enumerate(item.rows):
		for i, ch in enumerate(row):
			if ch != ".":
				part[(r.hand[0] + (gx - i if flip else i - gx), r.hand[1] + j - gy)] = ch
	pale = item.ramp in ("polo", "cream")
	paint(layer, part, {"x": item.ramp, **item.letters}, PALE if pale else STRANDS, "cyl", fixed=item.fixed)
	last = r.hand[1]
	layer.erase([c for c in arm.part if c[1] in (last, last - 1)])
	layer.outline({c for c in arm.part if c[1] in (last, last - 1)})
	return layer
