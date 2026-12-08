"""G12 UI art (PROGRESSION §3), code-drawn, no image model.

- Wardrobe icons, 24x24: each wearable option cut from its own paperdoll sheet (char_paperdoll_v02), scaled by the
  largest whole number that fits and centred, so the icon always matches what the player wears; plus hand-drawn icons for titles and the empty slot.
- Badges: school year 1-4 and the bachelor's cap (graduated), 9x9; the lock, the tick and the "new" dot, 7x7.
- The student card's portrait frame, 44x56.
- Christmas props: a pine tree 32x48 and a string of lights 48x8.

    python game/art_source/ui_g12_v01/make_ui_g12.py   (from the repository root)
"""
from PIL import Image
import os

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
SHEETS = os.path.join(ROOT, "game", "assets", "characters", "char_paperdoll_v02")
ICONS = os.path.join(ROOT, "game", "assets", "ui", "wardrobe", "icons")
BADGES = os.path.join(ROOT, "game", "assets", "ui", "progression")
XMAS = os.path.join(ROOT, "game", "assets", "props", "xmas")
REVIEW = os.path.join(os.path.dirname(__file__), "review")
W, H = 16, 32
INK = "#222034"


def hexc(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) + (255,)


# (sheet name, direction row, top row, bottom row): the band of the frame the item lives in.
BANDS = {"top": (0, 14, 27), "bottom": (0, 22, 32), "accessory": (0, 0, 13), "bag": (3, 14, 26),
         "held": (0, 22, 32), "lanyard": (0, 15, 24)}
ICON_SOURCES = {
    "top": ["tee", "shirt", "hoodie", "uit_polo", "faculty_shirt", "club_shirt", "youth_union", "raincoat", "mhx",
            "xyt", "grad_gown"],
    "bottom": ["jeans", "kaki"],
    "accessory": ["freshman_cap", "headband", "headphones", "helmet_uit", "grad_cap", "santa_hat"],
    "bag": ["uit_red", "uit_yellow"],
    "held": ["power_strip", "thesis", "diploma"],
    "lanyard": ["", "intern"],
}


def sheet_name(kind, oid):
    if kind == "lanyard":
        return "lanyard" + ("_" + oid if oid else "")
    return f"{kind}_{oid}"


def cut_icon(kind, oid):
    im = Image.open(os.path.join(SHEETS, f"char_paperdoll_v02_{sheet_name(kind, oid)}.png"))
    row, y0, y1 = BANDS[kind]
    frame = im.crop((0, row * H + y0, W, row * H + y1))
    box = frame.getbbox()
    item = frame.crop(box)
    k = max(1, min(22 // item.width, 22 // item.height))  # whole-number scale that still fits, pixels stay square
    item = item.resize((item.width * k, item.height * k), Image.NEAREST)
    icon = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    icon.alpha_composite(item, ((24 - item.width) // 2, (24 - item.height) // 2))
    return icon


def draw(rows, colours):
    im = Image.new("RGBA", (len(rows[0]), len(rows)), (0, 0, 0, 0))
    for y, r in enumerate(rows):
        assert len(r) == im.width, (y, r)
        for x, ch in enumerate(r):
            if ch != ".":
                im.putpixel((x, y), hexc(colours[ch]))
    return im


# Title: a ribbon rosette. Empty slot: a dashed square.
TITLE_ICON = [
    "........................", "........................", "........................", "........OOOOOOO.........",
    ".......OyyyyyyyO........", "......OyyGGGGGyyO.......", "......OyGyyyyyGyO.......", "......OyGyyyyyGyO.......",
    "......OyGyyyyyGyO.......", "......OyyGGGGGyyO.......", ".......OyyyyyyyO........", "........OOrrrOO.........",
    ".......OrrO.OrrO........", "......OrrO...OrrO.......", "......OrO.....OrO.......", "......OO.......OO.......",
    "........................", "........................", "........................", "........................",
    "........................", "........................", "........................", "........................",
]
TITLE_COLOURS = {"O": INK, "y": "#f0c040", "G": "#c9942a", "r": "#d8343a"}

DIGITS = {
    "1": [".O.", "OO.", ".O.", ".O.", "OOO"],
    "2": ["OOO", "..O", "OOO", "O..", "OOO"],
    "3": ["OOO", "..O", ".OO", "..O", "OOO"],
    "4": ["O.O", "O.O", "OOO", "..O", "..O"],
}
# The fill is the UI highlight (PROGRESSION §2.5), never a skin tone: the ink digit must read on it at 1x.
BADGE_COLOURS = {"O": INK, "p": "#e5ac69", "b": INK}


def year_badge(d):
    """9x9: an ink border, the highlight fill, the 3x5 digit in ink with a 2 px margin around it."""
    rows = [list("bbbbbbbbb")] + [list("bpppppppb") for _ in range(7)] + [list("bbbbbbbbb")]
    for y, r in enumerate(DIGITS[d]):
        for x, ch in enumerate(r):
            if ch == "O":
                rows[2 + y][3 + x] = "O"
    return draw(["".join(r) for r in rows], BADGE_COLOURS)


GRAD_BADGE = ["bbbbbbbbb", "bpppppppb", "bpppOpppb", "bpOOOOOpb", "bppOOOypb", "bppOOOypb", "bpppppypb", "bpppppppb",
              "bbbbbbbbb"]
LOCK = [".OOO...", "O...O..", "O...O..", "OOOOOOO", "OgggggO", "OggOggO", "OOOOOOO"]
TICK = ["......O", ".....Og", "O...Og.", "gO.Og..", ".gOg...", "..g....", "......."]
NEW_DOT = [".......", "..rr...", ".rRRr..", ".rRRr..", "..rr...", ".......", "......."]
FRAME = None  # built in code below

TREE = [
    "...............O................",
    "..............OyO...............",
    ".............OyyyO..............",
    "..............OyO...............",
    ".............OGGGO..............",
    "............OGHHHMO.............",
    "...........OGHHHHHMO............",
    "..........OGHHrHHHHMO...........",
    "...........OOHHHHHOO............",
    "..........OGHHHHHHHMO...........",
    ".........OGHHHHHHyHHMO..........",
    "........OGHHHbHHHHHHHMO.........",
    "..........OOHHHHHHHOO...........",
    ".........OGHHHHHHHHHMO..........",
    "........OGHHyHHHHHHHHMO.........",
    ".......OGHHHHHHHHrHHHHMO........",
    "......OGHHHHHHHHHHHHHHHMO.......",
    "........OOOHHHHHHHHHOOO.........",
    ".......OGHHHHHHHHHHHHHMO........",
    "......OGHHHbHHHHHHHHHHHMO.......",
    ".....OGHHHHHHHHHHyHHHHHHMO......",
    "....OGHHHHHHHHHHHHHHHHHHHMO.....",
    "...OGHHHrHHHHHHHHHHHHbHHHHMO....",
    ".....OOOOHHHHHHHHHHHHHOOOO......",
    "....OGHHHHHHHHHHHHHHHHHHHMO.....",
    "...OGHHHHHHHyHHHHHHHHHHHHHMO....",
    "..OGHHbHHHHHHHHHHHHHrHHHHHHMO...",
    ".OGHHHHHHHHHHHHHHHHHHHHHHHHHMO..",
    "OGHHHHHHHrHHHHHHHHHHHHHyHHHHMMO.",
    "OMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMO",
    ".OOOOOOOOOOOOOOOOOOOOOOOOOOOOOO.",
    "..............OttO..............",
    "..............OttO..............",
    "..............OttO..............",
    "...........OOOOOOOOOO...........",
    "..........OppppppppppO..........",
    "..........OpwwwwwwwwpO..........",
    "..........OpppppppppPO..........",
    "..........OPPPPPPPPPPO..........",
    "...........OOOOOOOOOO...........",
]
TREE_COLOURS = {"O": INK, "G": "#71936b", "H": "#527a49", "M": "#365b3d", "y": "#f0c040", "r": "#d8343a",
                "b": "#7fa0e6", "t": "#674c3b", "p": "#c46c56", "w": "#eee5cf", "P": "#914b4b"}
LIGHTS = [
    "O.......O.......O.......O.......O.......O.......",
    ".O.....O.O.....O.O.....O.O.....O.O.....O.O.....O",
    "..OO.OO...OO.OO...OO.OO...OO.OO...OO.OO...OO.OO.",
    "....O.......O.......O.......O.......O.......O...",
    "...ORO.....OYO.....OBO.....OGO.....ORO.....OYO..",
    "...ORO.....OYO.....OBO.....OGO.....ORO.....OYO..",
    "....O.......O.......O.......O.......O.......O...",
    "................................................",
]
LIGHT_COLOURS = {"O": INK, "R": "#d8343a", "Y": "#f0c040", "B": "#7fa0e6", "G": "#71936b"}


def portrait_frame():
    """44x56: a thin UIT-blue frame with a white mat, transparent inside, for the card photo."""
    im = Image.new("RGBA", (44, 56), (0, 0, 0, 0))
    for x in range(44):
        for y in range(56):
            edge = min(x, y, 43 - x, 55 - y)
            if edge == 0:
                im.putpixel((x, y), hexc("#0f2c96"))
            elif edge == 1:
                im.putpixel((x, y), hexc("#0954d3"))
            elif edge == 2:
                im.putpixel((x, y), hexc("#ffffff"))
    for cx, cy in ((3, 3), (40, 3), (3, 52), (40, 52)):
        im.putpixel((cx, cy), hexc("#7fa0e6"))
    return im


def main():
    for d in (ICONS, BADGES, XMAS, REVIEW):
        os.makedirs(d, exist_ok=True)
    icons = []
    for kind, ids in ICON_SOURCES.items():
        for oid in ids:
            name = {"lanyard": "card_" + (oid or "student"), "accessory": "hat_" + oid}.get(kind, f"{kind}_{oid}")
            icon = cut_icon(kind, oid)
            icon.save(os.path.join(ICONS, f"icon_{name}.png"))
            icons.append(icon)
    title = draw(TITLE_ICON, TITLE_COLOURS)
    title.save(os.path.join(ICONS, "icon_title.png"))
    icons.append(title)
    badges = [year_badge(d) for d in "1234"] + [draw(GRAD_BADGE, dict(BADGE_COLOURS, y="#f0c040"))]
    for i, b in enumerate(badges):
        b.save(os.path.join(BADGES, f"badge_year_{i + 1 if i < 4 else 'grad'}.png"))
    extras = {"lock": draw(LOCK, {"O": INK, "g": "#9b9c91"}), "tick": draw(TICK, {"O": "#365b3d", "g": "#71936b"}),
              "new_dot": draw(NEW_DOT, {"r": "#914b4b", "R": "#d8343a"}), "portrait_frame": portrait_frame()}
    for name, im in extras.items():
        im.save(os.path.join(BADGES, f"ui_{name}.png"))
    tree = draw(TREE, TREE_COLOURS)
    tree.save(os.path.join(XMAS, "prop_xmas_tree_v01.png"))
    lights = draw(LIGHTS, LIGHT_COLOURS)
    lights.save(os.path.join(XMAS, "prop_xmas_lights_v01.png"))
    # Review sheet x6 on paper.
    bg = hexc("#eee5cf")
    sheet = Image.new("RGBA", (len(icons) * 26 + 2, 26 + 10 + 58), bg)
    for i, ic in enumerate(icons):
        sheet.alpha_composite(ic, (2 + i * 26, 2))
    x = 2
    for im in badges + list(extras.values()) + [tree, lights]:
        sheet.alpha_composite(im, (x, 36))
        x += im.width + 4
    sheet = sheet.resize((sheet.width * 6, sheet.height * 6), Image.NEAREST)
    sheet.save(os.path.join(REVIEW, "preview_ui_g12_x6.png"))
    print({"icons": len(icons), "badges": len(badges), "extras": len(extras)})


if __name__ == "__main__":
    main()
