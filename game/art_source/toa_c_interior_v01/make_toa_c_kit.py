"""Tòa C interior runtime kit v01: the art the floor levels use, cut from the approved Figma prototype.

The prototype (figma_proto/make_proto.py, the owner's review page "Tòa C – Nội thất") draws every component and lays
out the floors; this script reuses it and writes what Godot needs:

- toa_c_<floor>_ground_v01.png: the whole floor at 1x with everything the player never walks in front of or behind
  (floor tiles, wall faces and tops, ledges, the courtyard and its trees, stair flights). A level shows it as one
  Sprite2D under its Y-sorted props.
- prop_toa_c_<name>_v01.png: the upright props the player can pass in front of and behind (columns, desks, benches,
  planters, the torii, folding gates, the stair markers, the study sets of T2/T3). Levels place them bottom-centre with their own footprint.
- toa_c_f1_flags_v01.png: the T1 lobby flag strings (national flags only), drawn above everyone.

The prototype's light overlay (sunpatch_lobby) is half-transparent in Figma; here each pixel under it is lifted one
step up its upl_core_v1 ramp instead, so the ground stays on the palette. Code-drawn (Python + Pillow), no image
model. Fails on a colour outside upl_core_v1 (the flag cloth colours only in the flags) or a half-transparent pixel.

    python make_toa_c_kit.py            # write the kit and the review sheets
    python make_toa_c_kit.py --check    # exit 1 if a written file differs from what the script draws
"""
import io
import json
import os
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "figma_proto"))
import make_proto as proto  # noqa: E402  (builds every sprite and floor layout on import)

REPO = proto.REPO
OUT_DIR = os.path.join(REPO, "game", "assets", "interiors", "toa_c")
REVIEW_DIR = os.path.join(HERE, "review")
# Floors with a level in the game (PD-090).
FLOORS = {"T1": "f1", "T2": "f2", "T3": "f3"}
# Upright props: the level places these, Y-sorted, with a footprint.
YSORT = ["torii_gate", "column_stone", "desk_long", "bench_white", "bench_blue", "planter", "planter_palm",
         "tree_decor_orange", "stair_gate_green", "gate_folding_open", "gate_folding_closed", "stair_gate_green_down",
         "column_cyan", "study_set"]
# Drawn above every character: prototype sprite -> runtime file.
OVERHEAD = {"lobby_flags": "toa_c_f1_flags_v01.png"}
# Scale figures of the prototype: not part of the game.
SKIP_PREFIX = ("student_",)
# One step lighter along each upl_core_v1 ramp (sunlight).
LIGHTER = {}
for ramp in ((proto.OUT, proto.DS, proto.N1, proto.N2, proto.N3, proto.N4),
             (proto.V1, proto.V2, proto.V3, proto.V4), (proto.E1, proto.E2, proto.E3, proto.E4),
             (proto.C1, proto.C2, proto.C3), (proto.W1, proto.W2, proto.W3), (proto.B1, proto.B2, proto.B3)):
    for a, b in zip(ramp, ramp[1:]):
        LIGHTER[a] = b
FLAG = {proto.FLAG_R, proto.FLAG_RS, proto.FLAG_Y}
# Ground sprites that show flag strings (the T2 atrium strings, the strings one or two floors down): flag cloth colours
# are allowed inside their boxes only.
FLAG_GROUND = {"bunting", "atrium_view_t2", "atrium_view_t3"}
PALETTE = set(proto.P.values())


def ground(floor):
    """The floor without its Y-sorted props, overhead strings and scale figures; light overlays lift the ramp."""
    im = proto.new(proto.WIDTH[floor], proto.H, proto.DS)
    for tile, x, y, w, h in proto.ZONES[floor]:
        t = proto.SPRITES[tile][0]
        for ty in range(y, y + h, t.height):
            for tx in range(x, x + w, t.width):
                crop = t.crop((0, 0, min(t.width, x + w - tx), min(t.height, y + h - ty)))
                if tile in proto.OVERLAY:
                    _lighten(im, crop, tx, ty)
                else:
                    im.paste(crop, (tx, ty))
    for name, x, y in proto.PLACED[floor]:
        if name in YSORT or name in OVERHEAD or name.startswith(SKIP_PREFIX):
            continue
        s = proto.SPRITES[name][0]
        if name in proto.OVERLAY:
            _lighten(im, s, x, y)
        else:
            im.alpha_composite(s, (x, y))
    return im


def _lighten(im, mask, x0, y0):
    a = mask.getchannel("A")
    for y in range(mask.height):
        for x in range(mask.width):
            if a.getpixel((x, y)) and 0 <= x0 + x < im.width and 0 <= y0 + y < im.height:
                c = im.getpixel((x0 + x, y0 + y))
                im.putpixel((x0 + x, y0 + y), LIGHTER.get(c, c))


def placements(floor):
    """Bottom-centre position of each Y-sorted prop and the top-left of each overhead string, in floor pixels."""
    props, overhead = [], []
    for name, x, y in proto.PLACED[floor]:
        s = proto.SPRITES[name][0]
        if name in YSORT:
            props.append([name, x + s.width // 2, y + s.height])
        elif name in OVERHEAD:
            overhead.append([name, x, y])
    return {"width": proto.WIDTH[floor], "height": proto.H, "props": props, "overhead": overhead,
            "notes": proto.NOTES.get(floor, [])}


def flag_boxes(floor):
    """The boxes of the flag sprites drawn into a floor's ground."""
    return [(x, y, x + proto.SPRITES[n][0].width, y + proto.SPRITES[n][0].height)
            for n, x, y in proto.PLACED[floor] if n in FLAG_GROUND]


def outputs():
    """File name -> image, for every runtime file."""
    files = {}
    for floor, short in FLOORS.items():
        files[f"toa_c_{short}_ground_v01.png"] = ground(floor)
    for name in YSORT:
        files[f"prop_toa_c_{name}_v01.png"] = proto.SPRITES[name][0]
    for name, file in OVERHEAD.items():
        files[file] = proto.SPRITES[name][0]
    return files


def validate(name, im, boxes=()):
    """upl_core_v1 and binary alpha; flag cloth colours only in the overhead strings or inside `boxes`."""
    allowed = PALETTE | (FLAG if name in OVERHEAD.values() or boxes else set())
    data = im.convert("RGBA").get_flattened_data()
    for (r, g, b, a) in set(data):
        if a not in (0, 255):
            raise SystemExit(f"{name}: half-transparent pixel")
        if a == 255 and (r, g, b, 255) not in allowed:
            raise SystemExit(f"{name}: colour #{r:02x}{g:02x}{b:02x} is not in upl_core_v1")
    if boxes:
        for i, c in enumerate(data):
            if c in FLAG:
                x, y = i % im.width, i // im.width
                if not any(x0 <= x < x1 and y0 <= y < y1 for x0, y0, x1, y1 in boxes):
                    raise SystemExit(f"{name}: flag colour outside a flag string at ({x}, {y})")


def png_bytes(im):
    buf = io.BytesIO()
    im.save(buf, "PNG", optimize=False)
    return buf.getvalue()


def main(argv):
    check = "--check" in argv
    files = outputs()
    stale = []
    boxes = {f"toa_c_{short}_ground_v01.png": flag_boxes(floor) for floor, short in FLOORS.items()}
    for name, im in files.items():
        validate(name, im, boxes.get(name, ()))
        path = os.path.join(OUT_DIR, name)
        if check:
            if not os.path.exists(path):
                stale.append(name)
                continue
            with Image.open(path) as old:
                if old.convert("RGBA").tobytes() != im.convert("RGBA").tobytes() or old.size != im.size:
                    stale.append(name)
        else:
            os.makedirs(OUT_DIR, exist_ok=True)
            with open(path, "wb") as fh:
                fh.write(png_bytes(im))
    if check:
        if stale:
            print("stale (run make_toa_c_kit.py):", ", ".join(stale))
            return 1
        print(f"toa_c kit up to date ({len(files)} files)")
        return 0
    os.makedirs(REVIEW_DIR, exist_ok=True)
    for floor, short in FLOORS.items():
        g = files[f"toa_c_{short}_ground_v01.png"]
        g.save(os.path.join(REVIEW_DIR, f"toa_c_{short}_ground_1x.png"))
        g.resize((g.width * 2, g.height * 2), Image.NEAREST).save(os.path.join(REVIEW_DIR, f"toa_c_{short}_ground_2x.png"))
        with open(os.path.join(REVIEW_DIR, f"toa_c_{short}_placements.json"), "w", encoding="utf-8") as fh:
            json.dump(placements(floor), fh, ensure_ascii=False, indent=1)
    print("wrote", len(files), "files to", os.path.relpath(OUT_DIR, REPO))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
