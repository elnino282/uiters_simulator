"""The wardrobe's Thể thao preview: each top and bottom of the wardrobe as a layer over the side-view athlete's
standing frame (idle 0 of athlete_v02), code-drawn, no image model.

The athlete wears a team jersey in a match; in the wardrobe the player wants to see the clothes they picked (owner,
2026-12-08). Each layer is one 64x96 frame in the athlete's cell: a top replaces the jersey, a bottom goes between the
body and the top. Shapes come from the athlete's own pixels (the jersey's mask for the torso, the near arm's skin for
the sleeves, the shorts and legs for trousers), so every layer fits the body exactly; colours are each item's own
ramp from its paperdoll sheet (char_paperdoll_v03), so the athlete wears the same colours as the campus doll.

    python game/art_source/athlete_outfit_v01/make_athlete_outfit_v01.py           writes the layers and the review sheet
    python game/art_source/athlete_outfit_v01/make_athlete_outfit_v01.py --check   fails if a file on disk differs
"""
from PIL import Image
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
ATHLETE = os.path.join(ROOT, "game/assets/minigames/basketball/side_v02")
OUT = os.path.join(ROOT, "game/assets/minigames/shared/outfit_v01")
REVIEW = os.path.join(HERE, "review")
CELL = (64, 96)
INK = "#222034"
# The athlete's key colours (upl_avatar_v1 skin_light; the game swaps them to the look's skin, so no layer may use them).
SKIN = {"#ffe3c2": "hi", "#f6cfa6": "fill", "#dba07c": "shade", "#a8685a": "dark"}
JERSEY = {"#ec8a6e": "hi", "#c46c56": "fill", "#914b4b": "shade"}
SHORTS = {"#6a80a8": "hi", "#45577d": "hi", "#323f5e": "fill", "#232c45": "shade"}
SOCKS = {"#eee5cf": "hi", "#c7c7b3": "fill", "#9b9c91": "shade"}

# Rows of the standing frame (y in the cell).
SHOULDER_TOP = 40
SHORT_SLEEVE_END = 47   # the last row of a short sleeve; the row after it is its hem
LONG_SLEEVE_END = 59    # the last row of a long sleeve; two cuff rows follow, then the hand
HEM = 60                # the jersey's trim row: a top's hem
WAIST = 61
COAT_END = 70           # a raincoat reaches the middle of the thigh
GOWN_END = 78           # a gown reaches the shin
LEGS = (69, 81)        # the skin trousers cover: from the shorts' hem to the ankle inside the sock
SOCK_COVER = (80, 82)   # trousers reach the ankle and leave one row of sock
# Columns (x in the cell) a coat's skirt spans: the outline of the shorts on both sides.
SKIRT = (23, 43)

# Each top: its ramp (dark, shade, fill, hi) from its paperdoll sheet, its sleeves, and what marks it.
TOPS = {
    "tee": {"ramp": ("#73304a", "#a24343", "#cf5f50", "#ec8a6e"), "sleeve": "short"},
    "shirt": {"ramp": ("#7e7a7c", "#b0aa9d", "#dcd6c8", "#f6f3ea"), "sleeve": "short", "collar": "#f6f3ea",
              "placket": "#b0aa9d"},
    "hoodie": {"ramp": ("#2d4838", "#426844", "#5e8d55", "#86b46f"), "sleeve": "long", "collar": "#2d4838",
               "pocket": True, "strings": "#eee5cf"},
    "uit_polo": {"ramp": ("#828cab", "#b6bfd6", "#e2e7f1", "#fbfcff"), "sleeve": "short", "collar": "#0954d3",
                 "cuff": "#0954d3"},
    "faculty_shirt": {"ramp": ("#1f2a57", "#2c3a75", "#3d4f96", "#5a6fb8"), "sleeve": "short", "collar": "#5a6fb8",
                      "logo": ("#fbfcff", "#3a7fe8")},
    "club_shirt": {"ramp": ("#3d3166", "#5a4a8f", "#7d6bb5", "#a99ad6"), "sleeve": "short", "collar": "#a99ad6",
                   "logo": ("#fbfcff", "#3a7fe8")},
    "youth_union": {"ramp": ("#152570", "#1f3593", "#2c47b4", "#4a68d8"), "sleeve": "short", "collar": "#4a68d8",
                    "logo": ("#d8343a", "#f7d44c")},
    "raincoat": {"ramp": ("#8f6a1c", "#c99a24", "#f2c53d", "#ffe98a"), "sleeve": "long", "collar": "#c99a24",
                 "placket": "#c99a24", "skirt": COAT_END},
    "mhx": {"ramp": ("#2d5e30", "#3f8638", "#5fae47", "#a3dd7f"), "sleeve": "short", "collar": "#a3dd7f",
            "logo": ("#fbfcff", "#f7d44c")},
    "xyt": {"ramp": ("#6e1a2a", "#a3262f", "#d63a3a", "#f27a6e"), "sleeve": "short", "collar": "#f27a6e",
            "logo": ("#fbfcff", "#f7d44c")},
    "grad_gown": {"ramp": ("#1c1a2b", "#2c2b40", "#3e3e54", "#5d5e74"), "sleeve": "long", "collar": "#5d5e74",
                  "skirt": GOWN_END, "stole": ("#0954d3", "#f7d44c")},
}
# Each bottom: long trousers in its ramp (shade, fill, hi).
BOTTOMS = {
    "jeans": ("#232c45", "#323f5e", "#45577d"),
    "kaki": ("#634f39", "#8b724e", "#b2966a"),
}


def hexc(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) + (255,)


def name_of(px):
    return "#%02x%02x%02x" % px[:3] if px[3] else None


def frame(sheet):
    return Image.open(os.path.join(ATHLETE, sheet)).convert("RGBA").crop((0, 0) + CELL)


def near_arm(body):
    """The near arm and its hand: the skin joined to the shoulder's first skin pixel, inside the body's outline."""
    start = next((x, SHOULDER_TOP) for x in range(CELL[0]) if name_of(body.getpixel((x, SHOULDER_TOP))) in SKIN)
    seen, todo = {start}, [start]
    while todo:
        x, y = todo.pop()
        for q in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if q not in seen and 0 <= q[0] < CELL[0] and 0 <= q[1] < CELL[1] and name_of(body.getpixel(q)) in SKIN:
                seen.add(q)
                todo.append(q)
    return seen


def top_layer(spec, body, jersey, arm):
    dark, shade, fill, hi = spec["ramp"]
    tone = {"dark": dark, "shade": shade, "fill": fill, "hi": hi}
    collar = spec.get("collar", shade)
    px = {}
    xs = [x for x in range(CELL[0]) for y in range(CELL[1]) if jersey.getpixel((x, y))[3]]
    left, right = min(xs), max(xs)
    # The torso: the jersey's own shape and shading, without its number; its trim row is the hem.
    for y in range(CELL[1]):
        for x in range(CELL[0]):
            name = name_of(jersey.getpixel((x, y)))
            if name is None:
                continue
            px[(x, y)] = dark if y == HEM else tone.get(JERSEY.get(name, "fill"), fill)
    # A jersey is cut away at the shoulders: a top covers them, up to a small neck opening with the collar around it.
    neck = [x for x in range(left, right + 1) if name_of(body.getpixel((x, SHOULDER_TOP + 1))) in SKIN and (x, SHOULDER_TOP + 1) not in arm]
    mid = (neck[0] + neck[-1]) // 2
    for y in range(SHOULDER_TOP + 1, SHOULDER_TOP + 5):
        open_half = max(0, 4 - (y - SHOULDER_TOP - 1) * 2)   # 4, 2, 0, 0: a shallow round neck
        for x in range(left, right + 1):
            if (x, y) in arm or name_of(body.getpixel((x, y))) not in SKIN:
                continue
            if abs(x - mid) < open_half:
                continue
            px[(x, y)] = collar if abs(x - mid) <= open_half else px.get((x, y), fill)
    # The sleeve over the near arm, shaded as the arm is; then its hem or cuff.
    end = SHORT_SLEEVE_END if spec["sleeve"] == "short" else LONG_SLEEVE_END
    cuff = spec.get("cuff", dark)
    cuff_rows = 1 if spec["sleeve"] == "short" else 2
    for (x, y) in arm:
        if y <= end:
            px[(x, y)] = tone[SKIN[name_of(body.getpixel((x, y)))]].replace(dark, shade)
        elif y <= end + cuff_rows and (spec["sleeve"] == "short" or x > min(a[0] for a in arm if a[1] == y)):
            px[(x, y)] = cuff
    # The far shoulder showing behind the chest.
    for y in range(SHOULDER_TOP, SHOULDER_TOP + 6):
        for x in range(right - 3, CELL[0]):
            if (x, y) not in px and (x, y) not in arm and name_of(body.getpixel((x, y))) in SKIN:
                px[(x, y)] = shade
    # A coat's skirt: from the waist down between the outlines of the shorts, shaded on the far side.
    if "skirt" in spec:
        for y in range(WAIST, spec["skirt"] + 1):
            for x in range(SKIRT[0], SKIRT[1] + 1):
                edge = x in SKIRT
                px[(x, y)] = INK if edge else (shade if x >= SKIRT[1] - 3 else (hi if x == SKIRT[0] + 2 and y > WAIST + 1 else fill))
        for x in range(SKIRT[0], SKIRT[1] + 1):
            px[(x, spec["skirt"] + 1)] = INK
            px[(x, HEM)] = fill if SKIRT[0] < x < SKIRT[1] - 3 else px.get((x, HEM), shade)
    front = mid + 1
    if "placket" in spec:   # the buttoned front, down to the hem (or the skirt's end)
        for y in range(SHOULDER_TOP + 4, spec.get("skirt", HEM - 1) + 1):
            px[(front, y)] = spec["placket"]
    if spec.get("pocket"):
        for y in range(52, 58):
            for x in range(mid - 5, mid + 3):
                px[(x, y)] = shade if y in (52, 57) or x in (mid - 5, mid + 2) else px.get((x, y), fill)
    if "strings" in spec:
        for dx in (-1, 2):
            for y in (SHOULDER_TOP + 4, SHOULDER_TOP + 5, SHOULDER_TOP + 6):
                px[(mid + dx, y)] = spec["strings"]
    if "logo" in spec:      # the badge on the chest, far side
        px[(mid + 4, 47)], px[(mid + 5, 47)] = spec["logo"]
    if "stole" in spec:     # the gown's two bands down the chest, tipped with gold
        band, tip = spec["stole"]
        for dx in (-2, 2):
            for y in range(SHOULDER_TOP + 3, 55):
                px[(mid + dx, y)] = band
            px[(mid + dx, 55)] = tip
    return px


def bottom_layer(ramp, body, arm):
    shade, fill, hi = ramp
    tone = {"dark": shade, "shade": shade, "fill": fill, "hi": hi}
    px = {}
    for y in range(WAIST + 1, SOCK_COVER[1] + 1):
        for x in range(CELL[0]):
            if (x, y) in arm:
                continue
            name = name_of(body.getpixel((x, y)))
            if name in SHORTS and y <= LEGS[0] + 1:
                px[(x, y)] = tone[SHORTS[name]]
            elif name in SKIN and LEGS[0] <= y <= LEGS[1] and x >= SKIRT[0]:
                px[(x, y)] = tone[SKIN[name]]
            elif name in SOCKS and SOCK_COVER[0] <= y <= SOCK_COVER[1]:
                px[(x, y)] = shade if y == SOCK_COVER[1] else tone[SOCKS[name]]
            elif name == "#eee5cf" and y in (69, 70):   # the shorts' hem glint
                px[(x, y)] = hi
    return px


def to_image(px):
    im = Image.new("RGBA", CELL, (0, 0, 0, 0))
    for (x, y), colour in px.items():
        assert colour not in SKIN, (x, y, colour)
        im.putpixel((x, y), hexc(colour))
    return im


def build():
    body, jersey = frame("athlete_v02_body.png"), frame("athlete_v02_jersey_red.png")
    arm = near_arm(body)
    layers = {f"mg_outfit_top_{name}_v01.png": to_image(top_layer(spec, body, jersey, arm)) for name, spec in TOPS.items()}
    layers.update({f"mg_outfit_bottom_{name}_v01.png": to_image(bottom_layer(ramp, body, arm)) for name, ramp in BOTTOMS.items()})
    return layers


def review(layers):
    """Every top over jeans, then both bottoms under the tee and the jersey for comparison, x4 on paper."""
    body, hair = frame("athlete_v02_body.png"), frame("athlete_v02_hair_short.png")
    looks = [(f"mg_outfit_top_{t}_v01.png", "mg_outfit_bottom_jeans_v01.png") for t in TOPS]
    looks += [("mg_outfit_top_tee_v01.png", "mg_outfit_bottom_kaki_v01.png"), (None, None)]
    cols = 7
    sheet = Image.new("RGBA", (cols * 66 + 2, ((len(looks) + cols - 1) // cols) * 98 + 2), hexc("#eee5cf"))
    for i, (top, bottom) in enumerate(looks):
        im = body.copy()
        im.alpha_composite(layers[bottom] if bottom else Image.new("RGBA", CELL))
        im.alpha_composite(layers[top] if top else frame("athlete_v02_jersey_red.png"))
        im.alpha_composite(hair)
        sheet.alpha_composite(im, (2 + (i % cols) * 66, 2 + (i // cols) * 98))
    return sheet.resize((sheet.width * 4, sheet.height * 4), Image.NEAREST)


def main():
    layers = build()
    if "--check" in sys.argv:
        stale = [name for name, im in layers.items() if not os.path.exists(os.path.join(OUT, name))
                 or Image.open(os.path.join(OUT, name)).convert("RGBA").tobytes() != im.tobytes()]
        if stale:
            sys.exit("stale: " + ", ".join(stale))
        print(f"{len(layers)} outfit layers up to date")
        return
    for d in (OUT, REVIEW):
        os.makedirs(d, exist_ok=True)
    for name, im in layers.items():
        im.save(os.path.join(OUT, name))
    review(layers).save(os.path.join(REVIEW, "preview_athlete_outfit_x4.png"))
    print({"tops": len(TOPS), "bottoms": len(BOTTOMS)})


if __name__ == "__main__":
    main()
