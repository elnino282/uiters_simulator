"""Hand-drawn 5x7 bitmap font for the small lines of the gate A sign (v04).

DejaVu without anti-aliasing drops Vietnamese marks below ~14 px (HỒ -> HÔ, ĐẠI -> ĐAI) and turns
t into l, so the small lines use this font instead. Marks are composed from explicit pixels, so every
diacritic is guaranteed to appear. A character the sign needs but the font lacks raises KeyError.
"""
from PIL import Image

PAD_TOP, PAD_BOTTOM = 6, 3      # rows reserved above the cap line (stacked marks) and below it (dot, comma)

_G = {
    "A": ".###. #...# #...# ##### #...# #...# #...#",
    "B": "####. #...# #...# ####. #...# #...# ####.",
    "C": ".###. #...# #.... #.... #.... #...# .###.",
    "D": "####. #...# #...# #...# #...# #...# ####.",
    "Đ": ".####. .#...# .#...# ###..# .#...# .#...# .####.",
    "E": "##### #.... #.... ####. #.... #.... #####",
    "F": "##### #.... #.... ####. #.... #.... #....",
    "G": ".###. #...# #.... #.### #...# #...# .###.",
    "H": "#...# #...# #...# ##### #...# #...# #...#",
    "I": "### .#. .#. .#. .#. .#. ###",
    "K": "#...# #..#. #.#.. ##... #.#.. #..#. #...#",
    "L": "#.... #.... #.... #.... #.... #.... #####",
    "M": "#...# ##.## #.#.# #.#.# #...# #...# #...#",
    "N": "#...# ##..# ##..# #.#.# #..## #..## #...#",
    "O": ".###. #...# #...# #...# #...# #...# .###.",
    "P": "####. #...# #...# ####. #.... #.... #....",
    "Q": ".###. #...# #...# #...# #.#.# #..#. .##.#",
    "R": "####. #...# #...# ####. #.#.. #..#. #...#",
    "S": ".#### #.... #.... .###. ....# ....# ####.",
    "T": "##### ..#.. ..#.. ..#.. ..#.. ..#.. ..#..",
    "U": "#...# #...# #...# #...# #...# #...# .###.",
    "W": "#...# #...# #...# #.#.# #.#.# ##.## #...#",
    "X": "#...# #...# .#.#. ..#.. .#.#. #...# #...#",
    "0": ".###. #...# #...# #...# #...# #...# .###.",
    "1": "..#.. .##.. ..#.. ..#.. ..#.. ..#.. .###.",
    "2": ".###. #...# ....# ...#. ..#.. .#... #####",
    "3": "####. ....# ....# .###. ....# ....# ####.",
    "4": "...#. ..##. .#.#. #..#. ##### ...#. ...#.",
    "5": "##### #.... ####. ....# ....# #...# .###.",
    "6": ".###. #.... #.... ####. #...# #...# .###.",
    "7": "##### ....# ...#. ..#.. ..#.. ..#.. ..#..",
    "8": ".###. #...# #...# .###. #...# #...# .###.",
    "b": "#.... #.... ####. #...# #...# #...# ####.",
    "d": "....# ....# .#### #...# #...# #...# .####",
    "e": "..... ..... .###. #...# ##### #.... .###.",
    "i": "# . # # # # #",
    "n": "..... ..... ####. #...# #...# #...# #...#",
    "s": "..... ..... .#### #.... .###. ....# ####.",
    "t": ".#.. .#.. ###. .#.. .#.. .#.. ..##",
    "u": "..... ..... #...# #...# #...# #..## .##.#",
    "v": "..... ..... #...# #...# #...# .#.#. ..#..",
    "w": "..... ..... #...# #...# #.#.# #.#.# .#.#.",
    ".": ". . . . . . #",
    ",": ".. .. .. .. .. .# .# #.",
    ":": ". . # . . # .",
    "-": "... ... ... ### ... ... ...",
    "/": "..# ..# .#. .#. .#. #.. #..",
}
_CIRC = [(2, -3), (1, -2), (3, -2)]
_MARKS = {
    "dot": [(2, 8)],
    "grave": [(1, -3), (2, -2)],
    "acute": [(3, -3), (2, -2)],
    "hook": [(1, -4), (2, -4), (3, -3), (2, -2)],
    "circ": _CIRC,
    "circ_acute": _CIRC + [(4, -3), (5, -4)],
    "circ_grave": _CIRC + [(4, -4), (5, -3)],
    "horn": [(5, -1), (5, 0)],
}
_COMPOSED = {
    "Ạ": ("A", "dot"), "À": ("A", "grave"), "Â": ("A", "circ"),
    "Í": ("I", None), "Ọ": ("O", "dot"), "Ố": ("O", "circ_acute"), "Ồ": ("O", "circ_grave"),
    "Ủ": ("U", "hook"), "Ứ": ("U", "acute", "horn"),
}

def _pixels(ch):
    """Return (set of (x, y) relative to the cap line, advance width without tracking)."""
    if ch == "Í":   # I is 3 px wide, so its acute sits one column in from the 5 px letters
        return _pixels("I")[0] | {(2, -3), (1, -2)}, 3
    base, *marks = _COMPOSED.get(ch, (ch,))
    rows = _G[base].split()
    pts = {(x, y) for y, r in enumerate(rows) for x, c in enumerate(r) if c == "#"}
    for m in marks:
        if m: pts |= set(_MARKS[m])
    return pts, len(rows[0])

def text_mask(txt, bold=False, tracking=1, space=4):
    """1-bit mask of a line. Row PAD_TOP is the cap line. bold doubles each vertical stroke."""
    pts, x = set(), 0
    for ch in txt:
        if ch == " ":
            x += space
            continue
        g, w = _pixels(ch)
        pts |= {(x + i, j) for i, j in g}
        if bold: pts |= {(x + i + 1, j) for i, j in g}
        x += w + (1 if bold else 0) + tracking
    width = x - tracking
    m = Image.new("1", (width, PAD_TOP + 7 + PAD_BOTTOM), 0)
    for i, j in pts:
        if 0 <= i < width: m.putpixel((i, j + PAD_TOP), 1)
    return m
