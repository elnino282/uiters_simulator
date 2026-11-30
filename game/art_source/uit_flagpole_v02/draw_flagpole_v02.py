"""Sân cờ flagpoles v02: slender steel poles and waving flags, code-drawn (no image model).

    python game/art_source/uit_flagpole_v02/draw_flagpole_v02.py

Writes to game/assets/campus/landscape/:
  uit_flagpole_v02.png, uit_flagpole_tall_v02.png      steel pole, gold ball finial, stone base
  uit_flag_vn_v02_sheet.png                             national flag, 6 frames side by side
  uit_flag_uit_v02_sheet.png                            white UIT flag (blue ring mark), 6 frames
  uit_flag_emblem_v02_sheet.png                         white flag with a blue round emblem, 6 frames
and review sheets (1x, 4x, animated GIF) next to this script.

Palette: upl_core_v1 plus the flag-cloth extension upl_flag_v1 (STYLE_GUIDE). Binary alpha, light from the upper
left, 3/4 top-down. The line-up (bare, white, national, UIT, bare; centre pole tallest) follows the owner's photos of
the Sân cờ (docs/CAMPUS_REFERENCE.md); the emblem on the left white flag is not identified.
"""
import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
sys.path.insert(0, str(ROOT / "game/art_source/_building_kit/codeart"))
from building_kit import upl_pixel as up  # noqa: E402

OUT = ROOT / "game/assets/campus/landscape"
FLAG_PALETTE = ROOT / "game/art_source/palettes/upl_flag_v1.json"

# Combined palette: upl_core_v1 indices 1..27 (up.P), then upl_flag_v1.
_flag = json.loads(FLAG_PALETTE.read_text(encoding="utf-8"))["colors"]
P = dict(up.P)
RGB = list(up.RGB)
for c in _flag:
    P[c["name"]] = len(RGB)
    h = c["hex"].lstrip("#")
    RGB.append(tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)))

FRAMES = 6
KEY = {"a": "ink", "s": "ink2", "1": "n1", "2": "n2", "3": "n3", "w": "n4",
       "E": "earth4", "o": "warm3", "m": "earth2"}


def stamp(a: np.ndarray, x: int, y: int, rows: list[str]) -> None:
    for j, row in enumerate(rows):
        for i, ch in enumerate(row):
            if ch not in ". ":
                a[y + j, x + i] = P[KEY[ch]]


def to_rgba(a: np.ndarray) -> Image.Image:
    lut = np.array([(r, g, b, 255) for r, g, b in RGB], np.uint8)
    lut[0] = (0, 0, 0, 0)
    return Image.fromarray(lut[a], "RGBA")


def save(a: np.ndarray, path: Path) -> tuple[int, int]:
    """Write the PNG and read it back: binary alpha, every opaque pixel in upl_core_v1 + upl_flag_v1."""
    to_rgba(a).save(path)
    arr = np.array(Image.open(path).convert("RGBA"))
    alpha = arr[:, :, 3]
    assert np.isin(alpha, (0, 255)).all(), f"{path.name}: soft alpha"
    ok = np.zeros(alpha.shape, bool)
    for rgb in RGB[1:]:
        ok |= (arr[:, :, 0] == rgb[0]) & (arr[:, :, 1] == rgb[1]) & (arr[:, :, 2] == rgb[2])
    assert (ok | (alpha == 0)).all(), f"{path.name}: colour outside the palette"
    return arr.shape[1], arr.shape[0]


# ---------------------------------------------------------------- pole

POLE_W = 7
FINIAL = [            # gold ball on a short collar; light from the upper left
    "...aa..",
    "..aEoa.",
    "..aoma.",
    "...aa..",
    "...w2s.",
]
BASE = [              # round stone foot with a short contact shadow inside the canvas
    "..2w2s.",
    ".a3332a",
    ".a2221a",
    "..ssss.",
]
HOIST_Y = 5           # first shaft row: the flag's top hoist corner hangs here


def pole(h: int) -> np.ndarray:
    """Steel pole h px tall: 2 px shaft (lit left, shaded right) with a dark edge on the shaded side only."""
    a = up.canvas(POLE_W, h)
    stamp(a, 0, 0, FINIAL)
    for y in range(len(FINIAL), h - len(BASE)):
        stamp(a, 0, y, ["...w2s."])
    stamp(a, 0, h - 16, ["...w21a"])          # halyard cleat
    stamp(a, 0, h - len(BASE), BASE)
    return a


# ---------------------------------------------------------------- flags

STAR = [              # five-pointed star, 7 x 7
    "...#...",
    "..###..",
    "#######",
    ".#####.",
    "..###..",
    ".##.##.",
    ".#...#.",
]
RING = [              # UIT mark: blue ring with a dark inner cross-stroke
    ".uuuu.",
    "uU..Uu",
    "u.UU.u",
    "u.UU.u",
    "uU..Uu",
    ".uuuu.",
]
DISC = [              # unidentified round emblem: solid blue disc, light centre
    ".UUUU.",
    "UuuuuU",
    "Uu33uU",
    "Uu33uU",
    "UuuuuU",
    ".UUUU.",
]
EMBLEM_KEY = {"u": "uit2", "U": "uit1", "3": "uit3"}

AMP = 1.5             # wave amplitude at the fly end (px)
WAVELEN = 11.0        # px
MARGIN_Y = 3          # rows above the hoist for crests (+ outline)


def wave(x: int, w: int, t: int) -> tuple[int, int]:
    """(vertical offset, shade -1/0/1) of cloth column x at frame t; waves travel from the hoist to the fly."""
    k = x / max(w - 1, 1)
    ph = 2 * math.pi * (x / WAVELEN - t / FRAMES)
    dy = round(AMP * k ** 1.5 * math.sin(ph) + k * k)      # ripple (calm near the hoist) + droop at the fly
    c = math.cos(ph) * k
    return dy, (1 if c > 0.35 else -1 if c < -0.35 else 0)


def flag_frame(kind: str, w: int, h: int, t: int) -> np.ndarray:
    W, H = w + 2, h + MARGIN_Y + 5
    a = up.canvas(W, H)
    tone = {"vn": ("flag_red_dark", "flag_red", "flag_red_light"),
            "uit": ("flag_white_shade", "flag_white", "flag_white"),
            "emblem": ("flag_white_shade", "flag_white", "flag_white")}[kind]
    if kind == "vn":
        mark, mkey = STAR, None
    else:
        mark, mkey = (RING if kind == "uit" else DISC), EMBLEM_KEY
    mh, mw = len(mark), len(mark[0])
    mx0, my0 = (w - mw) // 2, (h - mh) // 2
    mark_top = MARGIN_Y + wave(mx0 + mw // 2, w, t)[0] + my0   # the mark rides the wave as one piece (no shear)
    for x in range(w):
        dy, sh = wave(x, w, t)
        top = MARGIN_Y + dy
        a[top:top + h, 1 + x] = P[tone[sh + 1]]
        if x == 0:
            a[top:top + h, 1 + x] = P[tone[0]]     # hoist sleeve, a touch darker
        i = x - mx0
        if 0 <= i < mw:
            for j in range(mh):
                ch = mark[j][i]
                if ch == ".":
                    continue
                if mkey is None:
                    col = "flag_star"
                else:
                    col = mkey[ch]
                a[mark_top + j, 1 + x] = P[col]
    return up.outline(a)


def sheet(kind: str, w: int, h: int) -> tuple[np.ndarray, tuple[int, int]]:
    frames = [flag_frame(kind, w, h, t) for t in range(FRAMES)]
    fh, fw = frames[0].shape
    return np.concatenate(frames, axis=1), (fw, fh)


# ---------------------------------------------------------------- review

def review(poles: dict, flags: dict, meta: dict) -> None:
    """Line-up as placed in main.tscn on Sân cờ paving, every frame, 1x / 4x / GIF."""
    ground = RGB[P["n3"]]
    lineup = [(-71, -1012, False, ""), (-43, -1012, False, "emblem"), (-15, -1014, True, "vn"),
              (13, -1012, False, "uit"), (41, -1012, False, "")]
    images = []
    for t in range(FRAMES):
        im = Image.new("RGBA", (140, 110), ground + (255,))
        for x, y, tall, kind in lineup:
            p = poles[tall]
            bx, by = x + 85 - POLE_W // 2 - 1, y + 1012 + 100 - p.shape[0] + 1
            if kind:
                fw, fh = meta["frame_size"][kind]
                fr = flags[kind][:, t * fw:(t + 1) * fw]
                im.alpha_composite(to_rgba(fr), (bx + POLE_W - 2, by + HOIST_Y - MARGIN_Y))
            im.alpha_composite(to_rgba(p), (bx, by))
        images.append(im)
    images[0].save(HERE / "review_lineup_1x.png")
    images[0].resize((560, 440), Image.NEAREST).save(HERE / "review_lineup_4x.png")
    big = [i.resize((560, 440), Image.NEAREST).convert("P", palette=Image.ADAPTIVE) for i in images]
    big[0].save(HERE / "review_lineup_4x.gif", save_all=True, append_images=big[1:], duration=140, loop=0)


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    meta = {"frames": FRAMES, "fps": 7, "hoist_y": HOIST_Y, "margin_y": MARGIN_Y, "frame_size": {}, "files": {}}
    poles = {False: pole(72), True: pole(86)}
    for tall, name in ((False, "uit_flagpole_v02"), (True, "uit_flagpole_tall_v02")):
        meta["files"][name] = save(poles[tall], OUT / f"{name}.png")
    flags = {}
    for kind, w, h in (("vn", 17, 11), ("uit", 15, 10), ("emblem", 15, 10)):
        arr, size = sheet(kind, w, h)
        flags[kind] = arr
        meta["frame_size"][kind] = size
        meta["files"][f"uit_flag_{kind}_v02_sheet"] = save(arr, OUT / f"uit_flag_{kind}_v02_sheet.png")
    review(poles, flags, meta)
    (HERE / "flagpole_v02_meta.json").write_text(json.dumps(meta, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(meta))


if __name__ == "__main__":
    main()
