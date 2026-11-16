"""Uiters paperdoll v02 (G4): a 16x32 player character drawn in code, one sheet per layer.

Code-drawn pixel art (no image model), upgraded from the owner's v1 handoff script (paperdoll_v1).
Sheet: 7 columns (idle0, idle1, walk0, walk1, walk2, walk3, sit) x 4 rows (down, left, right, up) of 16x32
frames, 112x128 px. Feet at the bottom centre of each frame. Left is the right view mirrored.

Layers, bottom to top: body (skin, eyes, shoes) -> bottom (pants) -> top (shirt) -> lanyard -> hair ->
accessory (G5b: the freshman cap, a UIT-blue cap with a white logo dot, worn over every hair style; G6b: the
headband, a red-orange sweatband with a white stripe; G7: the headphones, a dark band over the head with an ear
cup each side).
Every clothing layer is cut from the body's region labels of the same frame, so all layers line up pixel for
pixel in every frame. Skin and hair use key ramps (SKIN_KEY, HAIR_KEY) that the game's palette-swap shader
replaces with the chosen skin tone and hair colour; any layer may use them (the hair casts a skin shadow).

Techniques: 4-step hue-shifted ramps, light from the top left, selective outline (lit edges take the darkest
shade of the colour they hold), far leg two shades darker, a 1 px body drop on step frames, breathing on idle1.

    python make_paperdoll.py <runtime_out_dir> <review_out_dir> [<catalog.tres>]

From the repository root: python game/art_source/char_paperdoll_v02/make_paperdoll.py
    game/assets/characters/char_paperdoll_v02 game/art_source/char_paperdoll_v02/review
    game/data/avatar/avatar_catalog.tres
"""
from PIL import Image
import json
import os
import sys

W, H = 16, 32
KINDS = ["idle0", "idle1", "walk0", "walk1", "walk2", "walk3", "sit"]
DIRS = ["down", "left", "right", "up"]
E = "." * W


def hexc(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) + (255,)


# ---------------------------------------------------------------- palette (upl_avatar_v1)
OUTLINE = "#222034"
EYE = "#222034"
SKIN_TONES = {  # Figma 56:85 swatches are the base (index 1); hi, base, shade, deep
    "skin_light": ["#ffe3c2", "#f6cfa6", "#dba07c", "#a8685a"],
    "skin_medium": ["#f2bf93", "#e3a77d", "#c27f5f", "#8c5249"],
    "skin_tan": ["#d39a72", "#b9775a", "#925540", "#653733"],
}
HAIR_COLOURS = {  # Figma 56:85 swatches
    "hair_black": ["#4b3a4c", "#2b1d2a", "#1d1320", "#140c18"],
    "hair_dark_brown": ["#94603d", "#6e432b", "#523023", "#3a201d"],
    "hair_brown": ["#c38558", "#9b6440", "#774631", "#552f27"],
    "hair_blonde": ["#e8c27d", "#c99a5b", "#a2733f", "#795030"],
    "hair_grey": ["#b7bcc6", "#8a8f99", "#686b7a", "#4a4b5b"],
    "hair_red": ["#d97a5c", "#b5524a", "#8b3a3e", "#652a3b"],
}
SKIN_KEY = SKIN_TONES["skin_light"]
HAIR_KEY = HAIR_COLOURS["hair_brown"]
CLOTH = {
    "shoe": ["#6a5a70", "#463a4e", "#33293a", "#261e2c"],
    "tee": ["#ec8a6e", "#cf5f50", "#a24343", "#73304a"],
    "shirt": ["#f6f3ea", "#dcd6c8", "#b0aa9d", "#7e7a7c"],
    "hoodie": ["#86b46f", "#5e8d55", "#426844", "#2d4838"],
    "hoodie_string": ["#f6f3ea", "#f6f3ea", "#dcd6c8", "#b0aa9d"],
    "polo": ["#fbfcff", "#e2e7f1", "#b6bfd6", "#828cab"],
    "uit_blue": ["#3a7fe8", "#0954d3", "#0b3fa6", "#0f2c96"],  # STYLE_GUIDE UIT brand blues
    "jeans": ["#6a80a8", "#45577d", "#323f5e", "#232c45"],
    "kaki": ["#d6bd8a", "#b2966a", "#8b724e", "#634f39"],
    "card": ["#ffffff", "#f1f1ee", "#c9c9c4", "#9b9c91"],
}

# ---------------------------------------------------------------- body: region labels
# O outline, F face, E eye, N neck, T torso, A upper arm, W lower arm, P hand, U waist, L/M leg (l/m far leg),
# S/s shoe. Rows 0-24 are the upper body, 25-31 the legs.
DOWN_UPPER = [E, E, E,
    "....OOOOOOOO....",
    "...OFFFFFFFFO...",
    "..OFFFFFFFFFFO..",
    "..OFFFFFFFFFFO..",
    "..OFFFFFFFFFFO..",
    "..OFFFFFFFFFFO..",
    "..OFFFFFFFFFFO..",
    "..OFFFFFFFFFFO..",
    "..OFFEEFFEEFFO..",
    "..OFFFFFFFFFFO..",
    "...OFFFFFFFFO...",
    "....OFFFFFFO....",
    "....OOONNOOO....",
    "..OOTTTTTTTTOO..",
    ".OAOTTTTTTTTOAO.",
    ".OAOTTTTTTTTOAO.",
    ".OAOTTTTTTTTOAO.",
    ".OWOTTTTTTTTOWO.",
    ".OWOTTTTTTTTOWO.",
    ".OWOTTTTTTTTOWO.",
    ".OPOUUUUUUUUOPO.",
    ".OPOUUUOOUUUOPO."]
UP_UPPER = list(DOWN_UPPER)
UP_UPPER[10] = UP_UPPER[11] = "..OFFFFFFFFFFO.."
SIDE_UPPER = [E, E, E,
    ".....OOOOOO.....",
    "....OFFFFFFO....",
    "...OFFFFFFFFFO..",
    "...OFFFFFFFFFO..",
    "...OFFFFFFFFFO..",
    "...OFFFFFFFFFO..",
    "...OFFFFFFFFFO..",
    "...OFFFFFFFFFO..",
    "...OFFFFFFEEFO..",
    "...OFFFFFFFFFFO.",
    "...OFFFFFFFFFO..",
    "....OFFFFFFFO...",
    ".....OONNOOO....",
    "....OTTTTTTO....",
    "....OTOAATTO....",
    "....OTOAATTO....",
    "....OTOAATTO....",
    "....OTOWWTTO....",
    "....OTOWWTTO....",
    "....OTOWWTTO....",
    "....OUOPPOUO....",
    "....OUUOOUUO...."]
LOWER = {
    "down_idle": ["....OLLOOLLO....", "....OLLOOLLO....", "....OLLOOLLO....",
                  "....OMMOOMMO....", "....OMMOOMMO....", "...OSSSOOSSSO...",
                  "...OOOOOOOOOO..."],
    "down_step": ["....OLLOOLLO....", "....OLLOOLLO....", "....OLLOOLLO....",
                  "....OMMOOLLO....", "...OSSSOOMMO....", "...OOOOOOSSSO...",
                  "........OOOOO..."],
    "side_idle": [".....OLLLLO.....", ".....OLLLLO.....", ".....OLLLLO.....",
                  ".....OMMMMO.....", ".....OMMMMO.....", ".....OSSSSSO....",
                  ".....OOOOOOO...."],
    "side_step": ["....OLLLLLLO....", "...OmmO..OLLO...", "...OmmO..OLLO...",
                  "..OmmO....OMMO..", "..OmmO....OMMO..", ".OssO......OSSSO",
                  ".OOOO......OOOOO"],
}
SIT = {
    "front": ["...OLLLLLLLLO...", "...OMMMOOMMMO...", "...OSSSOOSSSO...", "...OOOOOOOOOO..."],
    "side": ["....OLLLLLLO....", "....OLLLLLLLO...", "........OMMO....", "........OSSSO..."],
}

# ---------------------------------------------------------------- hair: G hi, H base, M shade, D deep, O, k skin shadow
HAIR = {
    "short": {
        "down": [E, E, ".....OOOOOO.....", "...OOGGHHHHOO...", "..OGGHHHHHHHHO..", "..OHHHHHHHHHMO..",
                 ".OMHHHHHHHHHHMO.", ".OMHHHHHHHHHHDO.", ".OMHMHHMHHMHMDO.", ".OMMkMMkkMMkMDO.",
                 ".OD..........DO.", ".OD..........DO."],
        "up": [E, E, ".....OOOOOO.....", "...OOGGHHHHOO...", "..OGGHHHHHHHHO..", "..OHHHHHHHHHMO..",
               ".OHHHHHHHHHHHMO.", ".OHHHHHHHHHHHMO.", ".OMHHHHHHHHHMMO.", ".OMMHHHHHHHMMDO.",
               ".OMMMHHHHHHMMDO.", "..OMMMMMMMMDDO..", "...OODDDDDDOO...", ".....OOOOOO....."],
        "side": [E, E, "....OOOOOO......", "...OHHHHHHOO....", "..OHHGGHHHHHO...", "..OHHHHHHHHHHO..",
                 "..OMHHHHHHHHHHO.", "..OMHHHHHHHMMO..", "..OMMHHHHMMkk...", "..OMMMHM.kk.....",
                 "..ODMM..........", "...OO..........."],
    },
    "side_part": {
        "down": [E, E, "....OOOOOOO.....", "..OOGGHHHHHOO...", ".OGGHHHHHHHHHO..", ".OHHHHHHHHHHHMO.",
                 ".OMHHHHHHHHHHMO.", ".OMMHHHHHHHHMMO.", ".OMM.kMMMMMMMDO.", ".OD....kkMMMDDO.",
                 ".OD.........DDO."],
        "up": [E, E, "....OOOOOOO.....", "..OOGGHHHHHOO...", ".OGGHHHHHHHHHO..", ".OHHHHHHHHHHHMO.",
               ".OHHHHHHHHHHHMO.", ".OHHHHHHHHHHHMO.", ".OMHHHHHHHHHMMO.", ".OMMHHHHHHHMMDO.",
               ".OMMMHHHHHHMMDO.", "..OMMMMMMMMDDO..", "...OODDDDDDOO...", ".....OOOOOO....."],
        "side": [E, E, "....OOOOOOO.....", "...OGGHHHHHOO...", "..OGHHHHHHHHHO..", "..OHHHHHHHHHHHO.",
                 "..OMHHHHHHHHHMMO", "..OMHHHHHHMMMDO.", "..OMMHHM..kkDO..", "..OMMMM.........",
                 "..ODMM..........", "...OO..........."],
    },
    "curly": {
        "down": [E, "....OO.OO.OO....", "...OGGOHHOHHO...", "..OGGHHHHHHHHO..", ".OGHHMHHHMHHHMO.",
                 ".OHHHHHHHHHHHMO.", "OMHMHHHMHHHMHMMO", "OMHHMHHHHMHHMDDO", "OMM.kM.kk.Mk.MDO",
                 ".OMD.........DO.", ".OD..........DO."],
        "up": [E, "....OO.OO.OO....", "...OGGOHHOHHO...", "..OGGHHHHHHHHO..", ".OGHHMHHHMHHHMO.",
               ".OHHHHHHHHHHHMO.", "OMHMHHHMHHHMHMMO", "OMHHMHHHHMHHMDDO", "OMHHHMHHHMHHHMDO",
               "OMMHMHHHMHHMMDDO", ".OMMMHMMHMMMDDO.", ".OMDMMDMMDMMDDO.", "..ODDODDODDDDO..",
               "...OO.OO.OOOO..."],
        "side": [E, "...OO.OO.OO.....", "..OGGOHHOHHO....", ".OGGHHHHHHHHO...", ".OGHHMHHHMHHHO..",
                 "OMHHHHHHHHHHHMO.", "OMHMHHHMHHHHMMO.", "OMHHMHHHHMMkkO..", "OMMHMHMk........",
                 "OMDMMDM.........", ".OMDMMO.........", "..OOOO.........."],
    },
    "ponytail": {
        "down": [E, E, ".....OOOOOO.....", "...OOGGHHHHOO...", "..OGGHHHHHHHHO..", "..OHHHHHHHHHMO..",
                 ".OMHHHHHHHHHHMO.", ".OMkkkkkkkkkkMO.", ".OM..........MO.", ".OD..MM..MM..DO."],
        "up": [E, E, ".....OOOOOO.....", "...OOGGHHHHOO...", "..OGGHHHHHHHHO..", "..OHHHHHHHHHMO..",
               ".OHHHHHHHHHHHMO.", ".OHHHHHHHHHHHMO.", ".OMHHHHHHHHHMMO.", ".OMMHHHHHHHMMDO.",
               ".OMMMHHHHHHMMDO.", "..OMMMMGHMMDDO..", "...OODDHHDDOO...", "......OHMO......",
               "......OHMO......", "......OMDO......", ".......OO......."],
        "side": [E, E, "....OOOOOO......", "...OHHHHHHOO....", "..OHHGGHHHHHO...", "..OHHHHHHHHHHO..",
                 "..OMHHHHHHHHHHO.", ".OOMHHHHHMMkk...", "OHMOMHHMk.......", "OMDOMMM.........",
                 "OMDODMM.........", ".OO.OO.........."],
    },
    "long": {
        "down": [E, E, ".....OOOOOO.....", "...OOGGHHHHOO...", "..OGGHHHHHHHHO..", "..OHHHHHHHHHMO..",
                 ".OMHHHHHHHHHHDO.", ".OMHMHHMHHMHMDO.", ".OMMkMMkkMMkMDO.", "OMH..........HDO",
                 "OMH..........HDO", "OMH..........HDO", "OMH..........HDO", "OMMO........ODDO",
                 "OMMO........ODDO", "OMDO........ODDO", ".OO..........OO."],
        "up": [E, E, ".....OOOOOO.....", "...OOGGHHHHOO...", "..OGGHHHHHHHHO..", "..OHHHHHHHHHMO..",
               ".OHHHHHHHHHHHMO.", ".OHHHHHHHHHHHMO.", ".OMHHHHHHHHHMMO.", ".OMHHHHHHHHHHMO.",
               ".OHHHHHHHHHHHMO.", ".OMHHHHHHHHHHMO.", "OMHHHHHHHHHHHMDO", "OMHHHHHHHHHHHMDO",
               "OMMHHHHHHHHHMMDO", "OMMMHHHHHHHMMDDO", ".OMMMMMMMMMMDDO.", "..OOOOOOOOOOOO.."],
        "side": [E, E, "....OOOOOO......", "...OGGHHHHOO....", "..OGHHHHHHHHO...", "..OHHHHHHHHHHO..",
                 ".OMHHHHHHHHHHHO.", ".OMHHHHHHMMkk...", ".OMHHHHMk.......", ".OMHHHM.........",
                 ".OMHHMM.........", ".OMMHMO.........", ".OMMHMO.........", ".OMMMMO.........",
                 ".ODMMDO.........", "..ODDO..........", "...OO..........."],
    },
    "bun": {
        "down": ["......OOOO......", ".....OGGHMO.....", "....OOHHMDOO....", "...OGGHHHHHMO...",
                 "..OGHHHHHHHHMO..", "..OHHHHHHHHHMO..", ".OMHHHHHHHHHMMO.", ".OMkkkkkkkkkkMO.",
                 ".OM..........MO.", ".OD..MM..MM..DO."],
        "up": ["......OOOO......", ".....OGGHMO.....", "....OOHHMDOO....", "...OGGHHHHHMO...",
               "..OGHHHHHHHHMO..", "..OHHHHHHHHHHO..", ".OHHHHHHHHHHHMO.", ".OMHHHHHHHHHMMO.",
               ".OMHHHHHHHHHMMO.", ".OMMHHHHHHHMMDO.", "..OMMMMMMMMMDO..", "...OODDDDDDOO...",
               ".....OOOOOO....."],
        "side": ["...OOOO.........", "..OGHHMO........", "..OHHMDOOOO.....", "...OOGGHHHHOO...",
                 "..OGHHHHHHHHO...", "..OHHHHHHHHHHO..", "..OMHHHHHHHHHMO.", "..OMHHHHMkkkk...",
                 "..OMMHMk........", "..OMMMM.........", "..ODMM..........", "...OO..........."],
    },
}

# Accessories (G5b): label grids over the head, rows from the top of the frame. G/H/M/D are the accessory's ramp
# (light to dark), w its detail colour (ACC_RAMPS). The left view is the right ("side") view mirrored, like every layer.
ACCESSORIES = {
    "freshman_cap": {
        "down": [E, ".....OOOOOO.....", "...OOGGHHHHOO...", "..OGGHHwwHHHMO..", "..OGHHHwwHHHMO..",
                 ".OGHHHHHHHHHHMO.", ".OMMMMMMMMMMMDO.", ".OGHHHHHHHHHHMO.", "..OMMMMMMMMMMO..",
                 "...OOOOOOOOOO..."],
        "up": [E, ".....OOOOOO.....", "...OOGGHHHHOO...", "..OGGHHHHHHHMO..", "..OGHHHHHHHHMO..",
               ".OGHHHHHHHHHHMO.", ".OHHHHHHHHHHHMO.", ".OMMMMO..OMMMDO.", "..OOOOO..OOOOO.."],
        "side": [E, "....OOOOOO......", "...OGGHHHHOO....", "..OGHHHHHHHHO...", "..OHHHHHHHwwO...",
                 "..OHHHHHHHHHHO..", "..OMHHHHHHHHHMO.", "..OMMMMMMMHHHHHO", "...OOOOOOOMMMMDO",
                 "..........OOOOO."],
    },
    # G6b: a red-orange sweatband with a white stripe, round the forehead just above the brow (hair shows above).
    "headband": {
        "down": [E, E, E, E, E, "..OOOOOOOOOOOO..", ".OGGHHHHHHHHHMO.", ".OwwwwwwwwwwwwO.", ".OMMMMMMMMMMMDO.",
                 "..OOOOOOOOOOOO.."],
        "up": [E, E, E, E, E, "..OOOOOOOOOOOO..", ".OGGHHHHHHHHHMO.", ".OwwwwwwwwwwwwO.", ".OMMMMMMMMMMMDO.",
               "..OOOOOOOOOOOO.."],
        "side": [E, E, E, E, E, "...OOOOOOOOOOO..", "..OGHHHHHHHHHHO.", "..OwwwwwwwwwwwO.", "..OMMMMMMMMMMDO.",
                 "...OOOOOOOOOOO.."],
    },
    # G7: over-ear headphones. A dark band over the crown (lit top row, shaded underside) that runs down both sides
    # to a padded cup over each ear; from the side one cup with a cool accent and the band edge-on. The back view
    # shows the same band and cups.
    "headphones": {
        "down": [E, E, ".....OOOOOO.....", "...OOHHHHHHOO...", "..OGHMMMMMMMMO..", ".OH..........MO.",
                 ".OH..........MO.", "OOH..........MOO", "OGH..........HMO", "OwH..........HwO",
                 "OwM..........MwO", "OMM..........MDO", ".OO..........OO."],
        "up": [E, E, ".....OOOOOO.....", "...OOHHHHHHOO...", "..OGHMMMMMMMMO..", ".OH..........MO.",
               ".OH..........MO.", "OOH..........MOO", "OGH..........HMO", "OwH..........HwO",
               "OwM..........MwO", "OMM..........MDO", ".OO..........OO."],
        "side": [E, "......O.........", ".....OHO........", ".....OHO........", ".....OHO........",
                 ".....OMO........", ".....OMO........", ".....OOO........", "....OGHMO.......",
                 "....OHwMO.......", "....OHwMO.......", "....OMMDO.......", ".....OOO........"],
    },
}
# Each accessory's colours: (G/H/M/D ramp, w detail ramp). Every colour is in upl_core_v1 or upl_avatar_v1.
ACC_RAMPS = {
    "freshman_cap": (CLOTH["uit_blue"], CLOTH["card"]),
    "headband": (["#ec8a6e", "#c46c56", "#914b4b", "#73304a"], ["#eee5cf", "#eee5cf", "#c7c7b3", "#9b9c91"]),
    "headphones": (["#9b9c91", "#696a6a", "#3f3f55", "#222034"], ["#8bbbc1", "#8bbbc1", "#558999", "#35566b"]),
}

TOPS = {  # regions covered, colour ramp, sleeve trims and details per view: (row, col, part)
    "tee": {"cover": "TA", "ramp": "tee"},
    "shirt": {"cover": "TAW", "ramp": "shirt"},
    "hoodie": {"cover": "TAWN", "ramp": "hoodie"},
    "uit_polo": {"cover": "TA", "ramp": "polo"},
}
BOTTOMS = {"jeans": "jeans", "kaki": "kaki"}


def grid(rows, start=0):
    g = [["."] * W for _ in range(H)]
    for i, r in enumerate(rows):
        assert len(r) == W, (start + i, r, len(r))
        g[start + i] = list(r)
    return g


def shift(g, r0, r1, dy):
    src = [row[:] for row in g]
    for y in range(r0, r1 + 1):
        g[y] = ["."] * W
    for y in range(r0, r1 + 1):
        if 0 <= y + dy < H:
            for x in range(W):
                if src[y][x] != ".":
                    g[y + dy][x] = src[y][x]


def body_labels(view, kind):
    upper = {"down": DOWN_UPPER, "up": UP_UPPER, "side": SIDE_UPPER}[view]
    g = grid(upper)
    low_view = "side" if view == "side" else "down"
    low = LOWER[low_view + ("_step" if kind in ("walk1", "walk3") else "_idle")]
    if kind == "walk3" and low_view == "down":
        low = ["".join(reversed(r)) for r in low]
    for i, r in enumerate(low):
        g[25 + i] = list(r)
    if kind == "sit":
        for y in range(25, H):
            g[y] = ["."] * W
        shift(g, 0, 24, 3)
        rows = SIT["side" if view == "side" else "front"]
        for i, r in enumerate(rows):
            g[28 + i] = list(r)
    return g


# ---------------------------------------------------------------- layer label grids (before motion)
def top_labels(body, view, top):
    spec = TOPS[top]
    g = [["." if body[y][x] not in spec["cover"] else "c" for x in range(W)] for y in range(H)]
    neck_row = next(y for y in range(H) if "N" in body[y])
    torso_row = neck_row + 1

    def put(y, x, ch):
        if 0 <= y < H and 0 <= x < W and (g[y][x] != "." or ch in "Oq"):
            g[y][x] = ch

    if top == "tee":
        for x in range(W):
            if g[torso_row][x] == "c" and body[torso_row - 1][x] in "ON" and 5 <= x <= 10:
                g[torso_row][x] = "2"  # neckline in shade
    if top == "shirt":
        cols = [5, 6, 9, 10] if view == "down" else ([6, 7, 8, 9] if view == "up" else [8, 9, 10])
        for x in cols:
            put(torso_row, x, "0")  # white collar points
        if view == "down":
            for y in range(torso_row + 2, torso_row + 7, 2):
                put(y, 7, "3")  # buttons
    if top == "hoodie":
        if view == "down":
            for x in range(5, 11):
                put(torso_row, x, "2")
            put(torso_row + 1, 6, "s")
            put(torso_row + 2, 6, "s")
            put(torso_row + 1, 9, "s")
            put(torso_row + 2, 9, "s")
            for x in range(5, 11):
                put(torso_row + 5, x, "2")  # kangaroo pocket
            for x in range(6, 10):
                put(torso_row + 6, x, "2")
        elif view == "up":  # the hood lies on the upper back, under the hair
            for x in range(5, 11):
                g[neck_row][x] = "1"
            g[neck_row][4] = g[neck_row][11] = "O"
            for x in range(4, 12):
                g[torso_row][x] = "2"
            for x in range(5, 11):
                g[torso_row + 1][x] = "2" if x in (5, 10) else g[torso_row + 1][x]
        else:
            for y in (torso_row - 1, torso_row):
                for x in (4, 5):
                    g[y][x] = "2" if y == torso_row else "1"
            g[torso_row - 2][4] = "O"
            g[torso_row - 2][5] = "O"
            g[torso_row - 1][3] = "O"
            g[torso_row][3] = "O"
    if top == "uit_polo":
        if view == "down":
            for x in range(5, 11):
                put(torso_row, x, "b")  # UIT blue collar
            put(torso_row + 1, 7, "b")
            put(torso_row + 1, 8, "b")
            put(torso_row + 2, 10, "b")  # logo dot on the wearer's left chest
        elif view == "up":
            for x in range(5, 11):
                put(torso_row, x, "b")
        else:
            for x in (8, 9, 10):
                put(torso_row, x, "b")
        sleeve_end = torso_row + 3
        for x in range(W):
            if body[sleeve_end][x] == "A":
                g[sleeve_end][x] = "b"  # sleeve trim
    return g


def bottom_labels(body):
    return [["c" if body[y][x] in "ULM" else ("f" if body[y][x] in "lm" else ".") for x in range(W)]
            for y in range(H)]


def lanyard_labels(body, view):
    g = [["."] * W for _ in range(H)]
    neck_row = next(y for y in range(H) if "N" in body[y])
    t = neck_row + 1
    if view == "down":
        for (y, x) in ((t, 5), (t, 10), (t + 1, 6), (t + 1, 9), (t + 2, 7), (t + 2, 8)):
            g[y][x] = "b"
        card = ["cccc", "wpwg", "wwwg", "gggg"]
        for i, r in enumerate(card):
            for j, ch in enumerate(r):
                g[t + 3 + i][6 + j] = ch
    elif view == "up":
        for x in range(5, 11):
            g[t][x] = "b"
    else:
        for (y, x) in ((t, 9), (t + 1, 10), (t + 2, 10)):
            g[y][x] = "b"
        for i, ch in enumerate("cww"):
            g[t + 3 + i][11] = ch
            g[t + 3 + i][12] = "O"
        g[t + 6][11] = "O"
    return g


def hair_labels(style, view):
    return grid(HAIR[style][view])


def frame_layers(direction, kind):
    view = "side" if direction in ("left", "right") else direction
    base_kind = {"walk0": "idle0", "walk2": "idle0", "idle1": "idle0"}.get(kind, kind)
    body = body_labels(view, base_kind)
    layers = {"body": body, "bottom": bottom_labels(body), "lanyard": lanyard_labels(body, view)}
    for top in TOPS:
        layers["top_" + top] = top_labels(body, view, top)
    for style in HAIR:
        hair = hair_labels(style, view)
        if kind == "sit":
            shift(hair, 0, 24, 3)
        layers["hair_" + style] = hair
    for acc in ACCESSORIES:  # moves with the head, like the hair
        worn = grid(ACCESSORIES[acc][view])
        if kind == "sit":
            shift(worn, 0, 24, 3)
        layers["acc_" + acc] = worn
    if kind == "idle1":  # breathing: head and shoulders drop 1 px
        for g in layers.values():
            shift(g, 0, 16, 1)
    if kind in ("walk1", "walk3"):  # step: the body is lowest
        for g in layers.values():
            shift(g, 0, 24, 1)
    if direction == "left":
        layers = {k: [list(reversed(r)) for r in g] for k, g in layers.items()}
    return layers


# ---------------------------------------------------------------- colour
SKIN_REGIONS = "FNTAWPLMUlm"


def material(layer, ch):
    """(ramp, fixed index or None for auto shading) of a label in a layer; None if empty or outline."""
    if ch in ".O":
        return None
    if layer == "body":
        if ch == "E":
            return ([EYE] * 4, 1)
        if ch in "Ss":
            return (CLOTH["shoe"], 2 if ch == "s" else None)
        if ch in "lm":
            return (SKIN_KEY, 2)
        return (SKIN_KEY, None)
    if layer == "bottom":
        return None  # set by caller with the style ramp
    if layer.startswith("hair_"):
        if ch == "k":
            return (SKIN_KEY, 2)
        return (HAIR_KEY, {"G": 0, "H": 1, "M": 2, "D": 3}[ch])
    if layer.startswith("acc_"):
        ramp, detail = ACC_RAMPS[layer[4:]]
        if ch == "w":
            return (detail, 0)
        return (ramp, {"G": 0, "H": 1, "M": 2, "D": 3}[ch])
    if layer == "lanyard":
        return {"b": (CLOTH["uit_blue"], 1), "c": (CLOTH["uit_blue"], 0), "w": (CLOTH["card"], 0),
                "p": (CLOTH["uit_blue"], 3), "g": (CLOTH["card"], 3)}[ch]
    return None


def group(ch):
    if ch in SKIN_REGIONS + "E":
        return "skin"
    if ch in "c0123bsf":
        return "cloth"
    return ch


def shade(labels, fixed):
    """Auto shading with light from the top left: 1 = base; 2 where the right or lower neighbour is not the
    same fill; 3 where both are; 0 where the upper and left neighbours are not."""
    out = [[None] * W for _ in range(H)]

    def same(y, x, ch):
        return 0 <= y < H and 0 <= x < W and labels[y][x] not in ".O" and group(labels[y][x]) == group(ch)

    for y in range(H):
        for x in range(W):
            ch = labels[y][x]
            if ch in ".O":
                continue
            if fixed(ch) is not None:
                out[y][x] = fixed(ch)
                continue
            right, down = not same(y, x + 1, ch), not same(y + 1, x, ch)
            up, left = not same(y - 1, x, ch), not same(y, x - 1, ch)
            idx = 1
            if right and down:
                idx = 3 if not (up or left) else 2
            elif right or down:
                idx = 2
            elif up and left:
                idx = 0
            out[y][x] = idx
    return out


def render(layer, labels, ramp_for):
    img = [[(0, 0, 0, 0)] * W for _ in range(H)]
    fixed_idx = {}

    def fixed(ch):
        return fixed_idx.get(ch)

    for y in range(H):
        for x in range(W):
            m = ramp_for(labels[y][x])
            if m is not None and m[1] is not None:
                fixed_idx[labels[y][x]] = m[1]
    idx = shade(labels, fixed)
    for y in range(H):
        for x in range(W):
            ch = labels[y][x]
            if ch == "O":
                img[y][x] = hexc(OUTLINE)
            elif ch != ".":
                ramp, _ = ramp_for(ch)
                img[y][x] = hexc(ramp[idx[y][x]])
    # Selective outline: an outline pixel on the lit (top or left) side of a fill takes the fill's darkest shade.
    for y in range(H):
        for x in range(W):
            if labels[y][x] != "O":
                continue
            for dy, dx in ((1, 0), (0, 1)):
                ny, nx = y + dy, x + dx
                outside_y, outside_x = y - dy, x - dx
                if 0 <= ny < H and 0 <= nx < W and labels[ny][nx] not in ".O":
                    outer = not (0 <= outside_y < H and 0 <= outside_x < W) or labels[outside_y][outside_x] == "."
                    if outer and layer != "lanyard" and labels[ny][nx] not in "EPp":
                        ramp, _ = ramp_for(labels[ny][nx])
                        img[y][x] = hexc(ramp[3])
                        break
    return img


def ramp_lookup(layer, style=None):
    if layer == "bottom":
        ramp = CLOTH[BOTTOMS[style]]
        return lambda ch: None if ch in ".O" else (ramp, 2 if ch == "f" else None)
    if layer.startswith("top_"):
        top = layer[4:]
        ramp = CLOTH[TOPS[top]["ramp"]]

        def top_ramp(ch):
            if ch in ".O":
                return None
            if ch == "b":
                return (CLOTH["uit_blue"], 1)
            if ch == "s":
                return (CLOTH["hoodie_string"], 0)
            if ch in "0123":
                return (ramp, int(ch))
            return (ramp, None)
        return top_ramp
    return lambda ch: material(layer, ch)


SHEETS = {"body": ("body", None), "lanyard": ("lanyard", None)}
for _b in BOTTOMS:
    SHEETS["bottom_" + _b] = ("bottom", _b)
for _t in TOPS:
    SHEETS["top_" + _t] = ("top_" + _t, None)
for _h in HAIR:
    SHEETS["hair_" + _h] = ("hair_" + _h, None)
for _a in ACCESSORIES:
    SHEETS["accessory_" + _a] = ("acc_" + _a, None)


def build():
    sheets = {n: Image.new("RGBA", (W * len(KINDS), H * len(DIRS)), (0, 0, 0, 0)) for n in SHEETS}
    for ry, d in enumerate(DIRS):
        for cx, k in enumerate(KINDS):
            layers = frame_layers(d, k)
            for name, (layer, style) in SHEETS.items():
                img = render(layer, layers[layer], ramp_lookup(layer, style))
                for y in range(H):
                    for x in range(W):
                        if img[y][x][3]:
                            sheets[name].putpixel((cx * W + x, ry * H + y), img[y][x])
    return sheets


def swap(im, src, dst):
    m = {hexc(a)[:3]: hexc(b) for a, b in zip(src, dst)}
    out = im.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            p = px[x, y]
            if p[3] and p[:3] in m:
                px[x, y] = m[p[:3]]
    return out


def composite(sheets, look):
    order = ["body", "bottom_" + look["bottom"], "top_" + look["top"]]
    if look.get("lanyard"):
        order.append("lanyard")
    order.append("hair_" + look["hair"])
    if look.get("accessory"):
        order.append("accessory_" + look["accessory"])
    comp = Image.new("RGBA", sheets["body"].size, (0, 0, 0, 0))
    for n in order:
        comp = Image.alpha_composite(comp, sheets[n])
    comp = swap(comp, SKIN_KEY, SKIN_TONES[look["skin"]])
    return swap(comp, HAIR_KEY, HAIR_COLOURS[look["hair_colour"]])


def write_palette(path):
    colours = [("outline", OUTLINE)]
    for name, ramp in list(SKIN_TONES.items()) + list(HAIR_COLOURS.items()) + list(CLOTH.items()):
        colours += [(f"{name}_{i}", c) for i, c in enumerate(ramp)]
    seen, unique = set(), []
    for n, c in colours:
        if c not in seen:
            seen.add(c)
            unique.append({"name": n, "hex": c})
    data = {"name": "upl_avatar_v1", "extends": "upl_core_v1",
            "note": "Player paperdoll ramps (G4). Skin and hair bases are the Figma 56:85 swatches; UIT blues "
                    "follow STYLE_GUIDE. Skin key = skin_light, hair key = hair_brown (swapped in game).",
            "colors": unique}
    with open(path + ".json", "w") as f:
        json.dump(data, f, indent=2)
        f.write("\n")
    with open(path + ".gpl", "w") as f:
        f.write("GIMP Palette\nName: upl_avatar_v1\nColumns: 4\n#\n")
        for c in unique:
            r, g, b, _ = hexc(c["hex"])
            f.write(f"{r:3d} {g:3d} {b:3d}\t{c['name']}\n")


CATALOG_NAMES = {  # (id, Vietnamese name) in creator order; ids are stable
    "skin": [("skin_light", "Sáng"), ("skin_medium", "Trung bình"), ("skin_tan", "Ngăm")],
    "hair_style": [("short", "Ngắn gọn"), ("side_part", "Rẽ ngôi"), ("curly", "Uốn nhẹ"),
                   ("ponytail", "Buộc đuôi ngựa"), ("long", "Dài thẳng"), ("bun", "Búi tóc")],
    "hair_colour": [("hair_black", "Đen"), ("hair_dark_brown", "Nâu đậm"), ("hair_brown", "Nâu"),
                    ("hair_blonde", "Vàng"), ("hair_grey", "Bạc"), ("hair_red", "Đỏ")],
    "top": [("tee", "Áo thun"), ("shirt", "Sơ mi"), ("hoodie", "Hoodie"), ("uit_polo", "Polo UIT")],
    "bottom": [("jeans", "Jeans"), ("kaki", "Kaki")],
    "accessory": [("headphones", "Tai nghe", "Khóa · Piano hạng A"),
                  ("headband", "Băng đô", "Khóa · 20 quả bóng rổ"),
                  ("freshman_cap", "Mũ tân SV", "Khóa · Nhận ở tòa A")],
}
LOCKED = {"uit_polo": "Nhận ở tòa A"}


def write_catalog(path):
    """game/data/avatar/avatar_catalog.tres: the options, sheets and ramps (generated; do not edit by hand)."""
    tex_dir = "res://assets/characters/char_paperdoll_v02/char_paperdoll_v02_%s.png"
    ext = ['[ext_resource type="Script" path="res://scripts/avatar/avatar_catalog.gd" id="1_catalog"]',
           '[ext_resource type="Script" path="res://scripts/avatar/avatar_option.gd" id="2_option"]']
    tex_ids = {}

    def tex(name):
        if name not in tex_ids:
            tex_ids[name] = f"t_{name}"
            ext.append(f'[ext_resource type="Texture2D" path="{tex_dir % name}" id="t_{name}"]')
        return f'ExtResource("{tex_ids[name]}")'

    def colours(ramp):
        parts = []
        for h in ramp:
            r, g, b, _ = hexc(h)
            parts += [f"{r / 255:.6g}", f"{g / 255:.6g}", f"{b / 255:.6g}", "1"]
        return "PackedColorArray(" + ", ".join(parts) + ")"

    subs, lists = [], {}
    for kind, entries in CATALOG_NAMES.items():
        refs = []
        for entry in entries:
            oid, name = entry[0], entry[1]
            sid = f"{kind}_{oid}"
            lines = [f'[sub_resource type="Resource" id="{sid}"]', 'script = ExtResource("2_option")',
                     f'id = &"{oid}"', f'display_name = "{name}"']
            if kind == "skin":
                lines.append(f"ramp = {colours(SKIN_TONES[oid])}")
            elif kind == "hair_colour":
                lines.append(f"ramp = {colours(HAIR_COLOURS[oid])}")
            elif kind == "hair_style":
                lines.append(f"texture = {tex('hair_' + oid)}")
            elif kind == "top":
                lines.append(f"texture = {tex('top_' + oid)}")
            elif kind == "bottom":
                lines.append(f"texture = {tex('bottom_' + oid)}")
            elif kind == "accessory" and oid in ACCESSORIES:
                lines.append(f"texture = {tex('accessory_' + oid)}")
            if kind == "accessory" or oid in LOCKED:
                lines += ["locked = true", f'unlock_hint = "{entry[2] if kind == "accessory" else LOCKED[oid]}"']
            subs.append("\n".join(lines))
            refs.append(f'SubResource("{sid}")')
        lists[kind] = refs
    body, lanyard = tex("body"), tex("lanyard")
    out = ['[gd_resource type="Resource" script_class="AvatarCatalog" format=3]', ""] + [e for e in ext] + [""]
    out += [x + "\n" for x in subs]
    typed = lambda refs: 'Array[ExtResource("2_option")]([' + ", ".join(refs) + "])"
    out += ["[resource]", 'script = ExtResource("1_catalog")', f"body = {body}", f"lanyard = {lanyard}",
            f"skin_key = {colours(SKIN_KEY)}", f"hair_key = {colours(HAIR_KEY)}",
            f"skin_tones = {typed(lists['skin'])}", f"hair_styles = {typed(lists['hair_style'])}",
            f"hair_colours = {typed(lists['hair_colour'])}", f"tops = {typed(lists['top'])}",
            f"bottoms = {typed(lists['bottom'])}", f"accessories = {typed(lists['accessory'])}", ""]
    # ext_resources must precede sub_resources; tex() calls above appended them before this join.
    with open(path, "w", encoding="utf-8") as f:
        f.write("\n".join(out))


def main():
    runtime = sys.argv[1] if len(sys.argv) > 1 else "out/runtime"
    review = sys.argv[2] if len(sys.argv) > 2 else "out/review"
    os.makedirs(runtime, exist_ok=True)
    os.makedirs(review, exist_ok=True)
    sheets = build()
    for name, im in sheets.items():
        im.save(os.path.join(runtime, f"char_paperdoll_v02_{name}.png"))
    here = os.path.dirname(os.path.abspath(__file__))
    write_palette(os.path.join(here, "..", "palettes", "upl_avatar_v1"))
    if len(sys.argv) > 3:
        write_catalog(sys.argv[3])
    bg = hexc("#eee5cf")
    s = 6
    # Lineup: the default look in every frame, then one look per hair style, top, bottom and skin.
    looks = [  # Vietnamese students: black and dark brown hair first; the dyed colours stay as options.
        {"skin": "skin_light", "hair": "short", "hair_colour": "hair_black", "top": "tee", "bottom": "jeans"},
        {"skin": "skin_medium", "hair": "side_part", "hair_colour": "hair_black", "top": "shirt", "bottom": "kaki"},
        {"skin": "skin_tan", "hair": "curly", "hair_colour": "hair_dark_brown", "top": "hoodie", "bottom": "jeans"},
        {"skin": "skin_light", "hair": "ponytail", "hair_colour": "hair_black", "top": "uit_polo", "bottom": "kaki",
         "lanyard": True, "accessory": "freshman_cap"},
        {"skin": "skin_medium", "hair": "long", "hair_colour": "hair_dark_brown", "top": "tee", "bottom": "kaki"},
        {"skin": "skin_light", "hair": "bun", "hair_colour": "hair_brown", "top": "shirt", "bottom": "jeans",
         "lanyard": True, "accessory": "freshman_cap"},
    ]
    comps = [composite(sheets, lk) for lk in looks]
    sheet = Image.new("RGBA", (comps[0].width, comps[0].height), bg)
    sheet.alpha_composite(comps[0])
    sheet.resize((sheet.width * s, sheet.height * s), Image.NEAREST).save(os.path.join(review, "preview_sheet_x6.png"))
    # Lineup: each look facing down, left, right, up (idle0).
    pad = 4
    line = Image.new("RGBA", (len(looks) * (4 * W + 3 * pad) + (len(looks) - 1) * 8, H), bg)
    for i, comp in enumerate(comps):
        ox = i * (4 * W + 3 * pad + 8)
        for j in range(4):
            line.alpha_composite(comp.crop((0, j * H, W, j * H + H)), (ox + j * (W + pad), 0))
    line.resize((line.width * s, line.height * s), Image.NEAREST).save(os.path.join(review, "preview_lineup_x6.png"))
    # Walk GIF: four directions side by side, columns walk0..walk3.
    frames = []
    for col in (2, 3, 4, 5):
        f = Image.new("RGBA", (len(looks) * (W + pad), 4 * (H + pad)), bg)
        for i, comp in enumerate(comps):
            for j in range(4):
                f.alpha_composite(comp.crop((col * W, j * H, col * W + W, j * H + H)), (i * (W + pad), j * (H + pad)))
        frames.append(f.resize((f.width * s, f.height * s), Image.NEAREST).convert("P"))
    frames[0].save(os.path.join(review, "preview_walk_x6.gif"), save_all=True, append_images=frames[1:],
                   duration=125, loop=0, disposal=2)
    # Each accessory over every hair style (G5b cap, G6b headband, G7 headphones): each style facing down, left,
    # right, up, then sitting.
    for acc, tag, top, lanyard in (("freshman_cap", "cap", "uit_polo", True), ("headband", "headband", "shirt", False),
                                   ("headphones", "headphones", "tee", False)):
        caps = []
        for i, style in enumerate(HAIR):
            colour = ["hair_black", "hair_dark_brown"][i % 2]
            caps.append(composite(sheets, {"skin": "skin_light", "hair": style, "hair_colour": colour, "top": top,
                                           "bottom": "jeans", "lanyard": lanyard, "accessory": acc}))
        cap_line = Image.new("RGBA", (len(caps) * (5 * W + 4 * pad) + (len(caps) - 1) * 8, H), bg)
        for i, comp in enumerate(caps):
            ox = i * (5 * W + 4 * pad + 8)
            for j in range(4):
                cap_line.alpha_composite(comp.crop((0, j * H, W, j * H + H)), (ox + j * (W + pad), 0))
            cap_line.alpha_composite(comp.crop((6 * W, 0, 7 * W, H)), (ox + 4 * (W + pad), 0))
        cap_line.resize((cap_line.width * s, cap_line.height * s), Image.NEAREST).save(
            os.path.join(review, f"preview_{tag}_x6.png"))
    print(json.dumps({"ok": True, "sheets": len(sheets), "size": list(sheets["body"].size)}))


if __name__ == "__main__":
    main()
