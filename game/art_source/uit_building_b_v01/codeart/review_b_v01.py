"""Review sheet for Tòa B v01: building + surroundings on grass, two 16x24 mannequins and gate A on the same ground line.

Mannequin A stands in front of the convex door; mannequin B stands just behind the east end of block 1, so the upper
layer covers part of it (Y-sort check). Gate A is the approved v04 scene strip (uit_gate_v04/review), placed with its
ground line on the door's ground line.
Run from this folder after building_b_v01.py and surroundings_b_v01.py:  python review_b_v01.py
"""
import json, math
from pathlib import Path
import numpy as np
from PIL import Image

from modules.upl_pixel import P, RGB, to_rgba, from_rgba, hash01, ROOT
import building_b_v01 as B

HERE = Path(__file__).resolve().parent
SRC = HERE.parent
OUT, REV = SRC / "export_draft", SRC / "review"
GATE = SRC.parent / "uit_gate_v04/review/gate_a_full_v04_1x.png"
MANNEQUIN = ROOT / "game/assets/campus/gate_demo/uit_scale_test_16x24.png"
PIV = B.PIVOT


def load(path):
    return from_rgba(Image.open(path))


def main():
    base, upper = load(OUT / "uit_building_b_base_v01.png"), load(OUT / "uit_building_b_upper_v01.png")
    lm = json.loads((OUT / "uit_building_b_landmarks_v01.json").read_text(encoding="utf-8"))
    sur = json.loads((OUT / "uit_building_b_surroundings_v01.json").read_text(encoding="utf-8"))
    bpx, bpy = lm["pivot"]["sprite_px"]
    ML, MT, MR, MB = 60, 24, 70, 110                               # margins around the building sprite
    W, H = base.shape[1] + ML + MR, base.shape[0] + MT + MB
    ox, oy = PIV[0] - (bpx + ML), PIV[1] - (bpy + MT)              # game px of scene pixel (0, 0) (ground plane)

    scene = np.full((H, W), P["veg2"], np.uint8)
    jj, ii = np.mgrid[0:H, 0:W]
    n = hash01(ii, jj, 3)
    scene[n < 0.06] = P["veg3"]; scene[n > 0.95] = P["veg1"]

    def blit(arr, x, y):
        x, y = int(round(x)), int(round(y))
        h, w = arr.shape
        sx0, sy0 = max(0, -x), max(0, -y)
        dx0, dy0 = max(0, x), max(0, y)
        dx1, dy1 = min(W, x + w), min(H, y + h)
        if dx0 >= dx1 or dy0 >= dy1:
            return
        src = arr[sy0:sy0 + dy1 - dy0, sx0:sx0 + dx1 - dx0]
        dst = scene[dy0:dy1, dx0:dx1]
        dst[src > 0] = src[src > 0]

    def to_scene(pivot_rel):
        return pivot_rel[0] + PIV[0] - ox, pivot_rel[1] + PIV[1] - oy

    sprites = {}

    def sprite(p):
        name = p["sprite"]
        if name not in sprites:
            sprites[name] = load(ROOT / p["reuse"]) if p["reuse"] else load(OUT / f"{name}.png")
        return sprites[name]

    # path from the door straight down to the bottom of the sheet (ground)
    door = next(l for l in lm["landmarks"] if l["id"] == "convex_door")
    dxs, dys = to_scene(door["pivot_px"])
    scene[int(dys):, int(dxs) - 12:int(dxs) + 12] = P["n3"]
    scene[int(dys):, int(dxs) - 12] = P["n2"]; scene[int(dys):, int(dxs) + 11] = P["n2"]
    scene[(jj > dys) & (np.abs(ii - dxs) < 11) & (np.mod(jj, 8) == 0)] = P["n2"]

    apron = next(p for p in sur["placements"] if p["sprite"] == "uit_building_b_apron_v01")
    blit(sprite(apron), *to_scene(apron["top_left_pivot_px"]))

    bx, by = ML, MT
    blit(base, bx, by)

    # props and players, split into behind / in front of the convex wall
    items = [(p["ground_pivot_px"][1], "prop", p) for p in sur["placements"] if p["sprite"] != "uit_building_b_apron_v01"]
    man = load(MANNEQUIN)
    gx, gy = door["game_px"]
    a_ground = (gx - PIV[0] + 2, gy - PIV[1] + 34)                  # mannequin A, on the path below the steps
    a0 = math.radians(B.BLOCKS[0]["a0"])                          # east end wall of block 1
    b_game = (B.CX + B.R * math.cos(a0) + 1, B.CY + 300 * math.sin(a0))   # half behind that wall
    b_ground = (b_game[0] - PIV[0], b_game[1] - PIV[1])            # mannequin B, behind block 1's east end
    items += [(a_ground[1], "man", a_ground), (b_ground[1], "man", b_ground)]

    def in_front(ground_rel):
        x, y = ground_rel[0] + PIV[0], ground_rel[1] + PIV[1]
        r, a = math.hypot(x - B.CX, y - B.CY), math.degrees(math.atan2(y - B.CY, x - B.CX)) % 360
        return r > B.R - 1 and 40 < a < 200

    def draw(item):
        _, kind, p = item
        if kind == "man":
            x, y = to_scene(p)
            blit(man, x - 8, y - 23)
        else:
            blit(sprite(p), *to_scene(p["top_left_pivot_px"]))

    items.sort(key=lambda t: t[0])
    for it in items:
        if not in_front(it[2] if it[1] == "man" else it[2]["ground_pivot_px"]):
            draw(it)
    blit(upper, bx, by)
    for it in items:
        if in_front(it[2] if it[1] == "man" else it[2]["ground_pivot_px"]):
            draw(it)

    # gate A strip (approved v04 review, top 90 rows; its ground line is row 64) on the door's ground line
    gate = load(GATE)[:90]
    gap = 12
    sheet = np.full((H, W + gap + gate.shape[1] + gap), P["ink"], np.uint8)
    sheet[:, :W] = scene
    gy0 = int(dys) - 64
    sheet[gy0:gy0 + 90, W + gap:W + gap + gate.shape[1]] = gate
    REV.mkdir(exist_ok=True)
    im = to_rgba(sheet)
    im.save(REV / "building_b_full_v01_1x.png")
    im.resize((im.width * 4, im.height * 4), Image.NEAREST).save(REV / "building_b_full_v01_4x.png")
    # 4x close-up of the door area (players, steps, planters) for detail review
    cx, cy = int(dxs), int(dys)
    crop = im.crop((cx - 120, cy - 120, cx + 120, cy + 60))
    crop.resize((crop.width * 4, crop.height * 4), Image.NEAREST).save(REV / "building_b_door_v01_4x.png")
    print("sheet", im.size, "door scene px", (cx, cy), "mannequin B scene px", [round(v) for v in to_scene(b_ground)])


if __name__ == "__main__":
    main()
