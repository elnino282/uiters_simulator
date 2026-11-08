"""Narrow 4x7 capital font with Vietnamese marks for rooftop letters seen along a diagonal facade (first used for
'TRƯỜNG ĐẠI HỌC CÔNG NGHỆ THÔNG TIN' on Tòa E, where the edge is only ~145 px on screen). Hand-drawn; every
diacritic is drawn explicitly. y = 0 is the cap line, marks go up to y = -3, the dot below sits at y = 8.
Unknown characters raise KeyError."""

_G = {
    "A": ".##. #..# #..# #### #..# #..# #..#",
    "C": ".##. #..# #... #... #... #..# .##.",
    "D": "###. #..# #..# #..# #..# #..# ###.",
    "Đ": ".###. .#..# .#..# ###.# .#..# .#..# .###.",
    "E": "#### #... #... ###. #... #... ####",
    "G": ".##. #..# #... #.## #..# #..# .###",
    "H": "#..# #..# #..# #### #..# #..# #..#",
    "I": "### .#. .#. .#. .#. .#. ###",
    "N": "#..# ##.# ##.# #.## #.## #..# #..#",
    "O": ".##. #..# #..# #..# #..# #..# .##.",
    "R": "###. #..# #..# ###. #.#. #..# #..#",
    "T": "### .#. .#. .#. .#. .#. .#.",
    "U": "#..# #..# #..# #..# #..# #..# .##.",
}
_MARKS = {
    "dot": [(1, 8), (2, 8)],
    "grave": [(0, -3), (1, -2)],
    "circ": [(1, -3), (2, -3), (0, -2), (3, -2)],
    "horn": [(4, -1), (4, 0)],
}
_COMPOSED = {
    "Ạ": ("A", "dot"), "Ọ": ("O", "dot"), "Ô": ("O", "circ"), "Ư": ("U", "horn"),
    "Ờ": ("O", "grave", "horn"), "Ệ": ("E", "circ", "dot"),
}


def glyph(ch, slim_i=False):
    """(set of (x, y) pixels, advance width without tracking) for one capital. slim_i: a 1 px wide I (saves 2 px a
    letter, used to make room for wider word gaps)."""
    base, *marks = _COMPOSED.get(ch, (ch,))
    rows = ("# # # # # # #" if slim_i and base == "I" else _G[base]).split()
    pts = {(x, y) for y, r in enumerate(rows) for x, c in enumerate(r) if c == "#"}
    for m in marks:
        pts |= set(_MARKS[m])
    w = len(rows[0]) + (1 if "horn" in marks else 0)      # the horn takes the column right of the letter
    return pts, w


def glyphs(txt, tracking=1, space=1, slim_i=False):
    """Yield (letter_x, pixels, width) per letter of one line."""
    x = 0
    for ch in txt:
        if ch == " ":
            x += space
            continue
        pts, w = glyph(ch, slim_i)
        yield x, pts, w
        x += w + tracking


def line_width(txt, tracking=1, space=1, slim_i=False):
    w = 0
    for x, _, gw in glyphs(txt, tracking, space, slim_i):
        w = x + gw
    return w


def line_pixels(txt, tracking=1, space=1, mirror=False):
    """All (x, y) pixels of a line; mirror=True gives the line as seen from behind (flipped left-right)."""
    pts = {(lx + dx, dy) for lx, g, _ in glyphs(txt, tracking, space) for dx, dy in g}
    if mirror:
        w = line_width(txt, tracking, space)
        pts = {(w - 1 - x, y) for x, y in pts}
    return pts
