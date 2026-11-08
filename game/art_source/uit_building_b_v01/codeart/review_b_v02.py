"""Review sheet for Tòa B v02, drawn the way Godot will draw it (PD-024):
decals and base first (z < 0, by z then y), then every z = 0 node sorted by its ground y: the six upper blocks,
planters, motorbikes, reused prop scenes and three 16x24 mannequins (A at the convex door, B half behind the east
end of block 1, C in the plaza by block 6). Gate A v04 strip on the door's ground line, as in v01.
Run from this folder after building_b_v02.py and surroundings_b_v02.py:  python review_b_v02.py
"""
import json, math, re
from pathlib import Path
import numpy as np
from PIL import Image

from modules.upl_pixel import P, to_rgba, from_rgba, hash01, ROOT
import building_b_v01 as V1

HERE = Path(__file__).resolve().parent
SRC = HERE.parent
OUT, REV = SRC / "export_draft", SRC / "review"
GATE = SRC.parent / "uit_gate_v04/review/gate_a_full_v04_1x.png"
MANNEQUIN = ROOT / "game/assets/campus/gate_demo/uit_scale_test_16x24.png"


def load(path):
    return from_rgba(Image.open(path))


def scene_sprite(res_path):
    """(index array, offset) of the Sprite2D in a reused prop scene."""
    text = (ROOT / "game" / res_path.replace("res://", "")).read_text(encoding="utf-8")
    tex = re.search(r'path="(res://[^"]+\.png)"', text).group(1)
    off = re.search(r"offset = Vector2\((-?[\d.]+), (-?[\d.]+)\)", text)
    return load(ROOT / "game" / tex.replace("res://", "")), (int(float(off.group(1))), int(float(off.group(2))))


def main():
    bmeta = json.loads((OUT / "uit_building_b_v02.atlas.json").read_text(encoding="utf-8"))
    pmeta = json.loads((OUT / "uit_building_b_props_v02.atlas.json").read_text(encoding="utf-8"))
    place = json.loads((OUT / "uit_building_b_surroundings_v02.json").read_text(encoding="utf-8"))
    batlas, patlas = load(OUT / bmeta["texture"]), load(OUT / pmeta["texture"])
    bikes = load(OUT / "uit_motorbike_v01.png")
    man = load(MANNEQUIN)

    items = []                                                        # (z, sort_y, order, array, top-left game px)

    def region(atlas, r):
        x, y, w, h = r["region"]
        return atlas[y:y + h, x:x + w]

    for meta, atlas in ((bmeta, batlas), (pmeta, patlas)):
        for n, r in meta["regions"].items():
            node = r["node_pos_game_px"]
            items.append((r["z_index"], node[1], len(items), region(atlas, r),
                          (node[0] + r["offset"][0], node[1] + r["offset"][1])))
    for b in place["bikes"]:
        node, f = b["node_pos_game_px"], b["frame"]
        items.append((0, node[1], len(items), bikes[:, f * 20:(f + 1) * 20], (node[0] + b["offset"][0], node[1] + b["offset"][1])))
    for r in place["reused"]:
        arr, off = scene_sprite(r["scene"])
        node = r["node_pos_game_px"]
        items.append((0, node[1], len(items), arr, (node[0] + off[0], node[1] + off[1])))
    door = next(l for l in json.loads((OUT / "uit_building_b_landmarks_v01.json").read_text(encoding="utf-8"))["landmarks"]
                if l["id"] == "convex_door")["game_px"]
    a0 = math.radians(V1.BLOCKS[0]["a0"])
    mans = {"A": (door[0] + 2, door[1] + 30),
            "B": (V1.CX + V1.R * math.cos(a0) + 1, V1.CY + 300 * math.sin(a0)),
            "C": (V1.CX + (V1.RI - 30) * math.cos(math.radians(205)), V1.CY + (V1.RI - 30) * math.sin(math.radians(205)))}
    for k, (x, y) in mans.items():
        items.append((0, y, len(items), man, (round(x) - 8, round(y) - 23)))

    ox0, oy0 = bmeta["sprite_top_left_game_px"]
    ML, MT, MR, MB = 60, 24, 70, 110
    W, H = 575 + ML + MR, 814 + MT + MB
    gx0, gy0 = ox0 - ML, oy0 - MT                                     # game px of scene (0, 0)
    scene = np.full((H, W), P["veg2"], np.uint8)
    jj, ii = np.mgrid[0:H, 0:W]
    n = hash01(ii, jj, 3)
    scene[n < 0.06] = P["veg3"]; scene[n > 0.95] = P["veg1"]
    dxs, dys = int(door[0] - gx0), int(door[1] - gy0)
    scene[dys:, dxs - 12:dxs + 12] = P["n3"]
    scene[dys:, dxs - 12] = P["n2"]; scene[dys:, dxs + 11] = P["n2"]

    for z, _, _, arr, (tx, ty) in sorted(items, key=lambda t: (t[0], t[1], t[2])):
        x, y = int(tx - gx0), int(ty - gy0)
        h, w = arr.shape
        sx0, sy0 = max(0, -x), max(0, -y)
        dx0, dy0, dx1, dy1 = max(0, x), max(0, y), min(W, x + w), min(H, y + h)
        if dx0 < dx1 and dy0 < dy1:
            src = arr[sy0:sy0 + dy1 - dy0, sx0:sx0 + dx1 - dx0]
            dst = scene[dy0:dy1, dx0:dx1]
            dst[src > 0] = src[src > 0]

    gate = load(GATE)[:90]
    gap = 12
    sheet = np.full((H, W + gap + gate.shape[1] + gap), P["ink"], np.uint8)
    sheet[:, :W] = scene
    sheet[dys - 64:dys + 26, W + gap:W + gap + gate.shape[1]] = gate
    im = to_rgba(sheet)
    im.save(REV / "building_b_full_v02_1x.png")
    im.resize((im.width * 4, im.height * 4), Image.NEAREST).save(REV / "building_b_full_v02_4x.png")
    crop = im.crop((dxs - 120, dys - 120, dxs + 120, dys + 60))
    crop.resize((crop.width * 4, crop.height * 4), Image.NEAREST).save(REV / "building_b_door_v02_4x.png")
    cx, cy = int(mans["C"][0] - gx0), int(mans["C"][1] - gy0)
    crop = im.crop((cx - 80, cy - 80, cx + 80, cy + 40))
    crop.resize((crop.width * 4, crop.height * 4), Image.NEAREST).save(REV / "building_b_plaza_v02_4x.png")
    print("sheet", im.size)


if __name__ == "__main__":
    main()
