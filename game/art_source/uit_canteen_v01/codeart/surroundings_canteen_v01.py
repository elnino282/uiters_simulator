"""Nhà ăn v01 surroundings: the ground decal (apron) and the placement of reused props.

The game ground is flat, so the model's ground round Nhà ăn (../blender/ref_canteen_context.json: the paved ring and
paths on the 6.5 px plateau, the pavements 15 px lower, the slope between them, the walkway floor and two coloured
patches south-west of the small drum) is drawn as one decal under the building (z -3), within 60 px of the footprint
and round the walkway and its steps. Lawn is left transparent (the campus tiles show through).
- Ring and plateau paths: light stone pavers. Pavements at road level: brick pavers (360 photo). Slope: turf-block
  pavers (360 photo). Walkway floor: grey pavers. Steps: three granite treads beyond the walkway's outer end.
- Lily bed: 8 px of leaves and white flowers outside the railing in front of the drums (360 photo).
- Coloured patches (model materials B03_Apricot_Glow / J05_Violet_Prism, purpose unknown): drawn as low planting
  beds; flagged for review.
- Reused prop scenes: uit_tree_round at the model's tree east of the steps; uit_tree_tall for the pine in the 360
  photo (position estimated from the photo, flagged).
Outputs: ../export_draft/uit_canteen_apron_v01.png, uit_canteen_surroundings_v01.json.
Run from this folder after building_canteen_v01.py and ../blender/build_canteen_proj.py:  python surroundings_canteen_v01.py
"""
import json, math
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

import building_canteen_v01 as B
from building_kit.upl_pixel import P, save, hash01                      # noqa: E402
from building_kit.solids import edge_distance, inside                   # noqa: E402
from building_kit import terrace                                        # noqa: E402
from building_kit.ramps import register                                 # noqa: E402

HERE = Path(__file__).resolve().parent
OUT = HERE.parent / "export_draft"
CTX = HERE.parent / "blender" / "ref_canteen_context.json"
Z0 = 0.03471 * 256
REACH = 60.0
LILY_W = 8.0
CLASSES = ["none", "ring", "pavement", "slope", "walk_floor", "patch", "lawn"]
register({"cs_tread": {"L": "n3", "M": "n3", "S": "n3"}, "cs_nosing": {"L": "n4", "M": "n4", "S": "n4"},
          "cs_shadow": {"L": "n1", "M": "n1", "S": "n1"}})
TREES = [{"scene": "res://scenes/campus/gate_demo/props/uit_tree_round.tscn", "game_px": [-1040, -2172],
          "source": "model tree (canopy cells round (-1040, -2172), top 78 px)"},
         {"scene": "res://scenes/campus/gate_demo/props/uit_tree_tall.tscn", "game_px": [-1196, -2170],
          "source": "the pine left of the walkway in the 360 'Trước nhà phục vụ sinh viên'; position estimated from the "
                    "photo, not in the model (unverified)"}]


def classify(m, z):
    if m == "UIT_Wall_White_PBR":
        return "ring" if z > 0 else "pavement"
    if m.startswith("M05_Graphite"):
        return "slope"
    if m == "UIT_Wall_Azure_PBR" and z < 8:
        return "walk_floor"
    if m.startswith(("B03_", "J05_")):
        return "patch"
    if m.startswith("UIT_Grass"):
        return "lawn"
    return None


def label_image(x0, y0, w, h):
    faces = []
    for f in json.loads(CTX.read_text(encoding="utf-8"))["faces"]:
        if f["n"][2] < 0.7:
            continue
        z = float(np.mean([v[2] for v in f["v"]])) * 256 - Z0
        c = classify(f["m"], z)
        if c:
            faces.append((z, CLASSES.index(c), [(v[0] * 256 - x0, -v[1] * 256 - y0) for v in f["v"]]))
    im = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(im)
    for z, c, pts in sorted(faces, key=lambda t: t[0]):
        d.polygon([(x - 0.5, y - 0.5) for x, y in pts], fill=c)
    return np.array(im)


def main():
    walk = B.ccw([B.wk(0, -1.25), B.wk(B.LEN + B.STEP_RUN + 24, -1.25), B.wk(B.LEN + B.STEP_RUN + 24, 1.25),
                  B.wk(0, 1.25)])
    pts = np.array(B.RING + walk)
    x0, y0 = math.floor(pts[:, 0].min() - REACH), math.floor(pts[:, 1].min() - REACH)
    w, h = math.ceil(pts[:, 0].max() + REACH) - x0, math.ceil(pts[:, 1].max() + REACH) - y0
    lab = label_image(x0, y0, w, h)
    yy, xx = np.mgrid[0:h, 0:w]
    gx, gy = xx + x0 + 0.5, yy + y0 + 0.5
    fp = B.footprint_game()
    near = (edge_distance(gx, gy, B.WALLS) < REACH) | inside(gx, gy, walk)
    lab[~near | inside(gx, gy, B.WALLS)] = 0
    M = lambda *n: np.isin(lab, [CLASSES.index(k) for k in n])
    s, t = (gx - B.A[0]) * B.AX[0] + (gy - B.A[1]) * B.AX[1], ((gx - B.A[0]) * B.NV[0] + (gy - B.A[1]) * B.NV[1]) / (B.WID / 2)
    in_walk = (s >= 0) & (s <= B.LEN) & (np.abs(t) <= 1.0)
    steps = (s > B.LEN) & (s <= B.LEN + B.STEP_RUN) & (np.abs(t) <= 1.0)
    lab[in_walk] = CLASSES.index("walk_floor")

    a = np.zeros((h, w), np.uint8)
    terrace.paint_pavers(a, M("ring"), gx, gy, 6, "n4", "n3", seed=31, speckle="n3")
    terrace.paint_pavers(a, M("pavement"), gx, gy, 8, "n3", "n2", stagger=True, seed=32, speckle="n4")
    sl = M("slope")
    a[sl] = P["n3"]
    a[sl & (np.mod(np.floor(gx), 4) < 2) & (np.mod(np.floor(gy), 4) < 2)] = P["veg2"]          # turf-block holes
    terrace.paint_pavers(a, M("walk_floor"), s, t * B.WID / 2, 5, "n3", "n2", seed=33)
    patch = M("patch")
    a[patch] = P["veg3"]
    a[patch & (hash01(np.floor(gx), np.floor(gy), 34) < 0.25)] = P["veg2"]
    a[patch & (hash01(np.floor(gx), np.floor(gy), 35) < 0.06)] = P["warm3"]

    # lily bed outside the railing in front of the drums (lawn or slope only)
    front_y = min(c[1] for c, _ in B.DRUMS.values()) - 10
    dr = edge_distance(gx, gy, B.RING)
    lily = (dr < LILY_W) & ~inside(gx, gy, B.RING) & (gy > front_y) & M("lawn", "slope", "none") & near \
        & ~inside(gx, gy, B.offset_polygon(B.WALKWAY, 6))
    a[lily] = P["veg2"]
    a[lily & (hash01(np.floor(gx), np.floor(gy), 36) < 0.35)] = P["veg3"]
    a[lily & (hash01(np.floor(gx), np.floor(gy), 37) < 0.08)] = P["n4"]
    lab[lily] = 99

    # steps beyond the outer end, rising towards the walkway
    tone = np.full(a.shape, "M")
    edges = [B.LEN + B.STEP_RUN * k / B.STEP_N for k in range(1, B.STEP_N)]
    a[steps] = 0
    terrace.paint_treads(a, steps, s, edges, tone, prefix="cs")
    lab[steps] = 98

    # 1 px lines where paved classes meet anything else
    solid = (lab > 0) & ~M("lawn")
    diff = np.zeros(lab.shape, bool)
    diff[1:] |= (lab[1:] != lab[:-1]) & solid[1:] & solid[:-1]
    diff[:, 1:] |= (lab[:, 1:] != lab[:, :-1]) & solid[:, 1:] & solid[:, :-1]
    a[diff & ~steps & ~lily & (a > 0)] = P["n2"]
    a[M("lawn")] = 0

    ys, xs = np.nonzero(a)
    crop = a[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    tl = [int(x0 + xs.min()), int(y0 + ys.min())]
    size = save(crop, OUT / "uit_canteen_apron_v01.png")
    lm = {x["id"]: x for x in json.loads((OUT / "uit_canteen_landmarks_v01.json").read_text(encoding="utf-8"))["landmarks"]}
    door = lm["main_entrance"]["game_px"]
    place = {"asset": "uit_canteen_surroundings_v01", "frame": "game px",
             "decals": [{"name": "Apron", "texture": "uit_canteen_apron_v01.png", "node_pos_game_px": tl,
                         "z_index": -3}],
             "reused": [{"scene": t_["scene"], "node_pos_game_px": t_["game_px"], "note": t_["source"]} for t_ in TREES],
             "locations": {"loc_nha_an_door": [int(round(door[0])), int(round(door[1]))]},
             "interactables": {"door_nha_an": {"game_px": [int(round(door[0])), int(round(door[1]))],
                                               "dialogue": "Đang chuẩn bị",
                                               "note": "placeholder until the interior exists (owner)"}},
             "not_placed": ["Potted plants in the walkway mouth (360 photo)",
                            "The far model tree at (-1379, -1853): Tòa B's area"]}
    for t_ in TREES:
        g = np.array(t_["game_px"], float)
        ds = float((g - B.A) @ B.AX)
        dt = float((g - B.A) @ B.NV) / (B.WID / 2)
        assert not (ds > B.LEN - 4 and abs(dt) < 1.4 and ds < B.LEN + B.STEP_RUN + 30), f"tree blocks the steps: {t_}"
    (OUT / "uit_canteen_surroundings_v01.json").write_text(json.dumps(place, indent=2, ensure_ascii=False), encoding="utf-8")
    print("apron", size, "at", tl, "door", place["locations"])


if __name__ == "__main__":
    main()
