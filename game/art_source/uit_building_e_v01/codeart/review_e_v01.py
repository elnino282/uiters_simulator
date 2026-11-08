"""Review sheet for Tòa E v01: E with its surroundings, Tòa B v02 (building + props atlas, read-only) beside it on the
same ground line, the gate A v04 strip, and 16x24 mannequins: A at the stair foot, B on the lobby landing (32 px up),
C half behind the east end of E, D at Tòa B's convex door.

Sort used here: everything standing in front of E's long face or past its south-east end is drawn after E's upper
layer, everything behind it before. That is the intended look; how Godot gets there (strips / sort points) is open, see
the y_sort_note in uit_building_e_landmarks_v01.json.
Run from this folder after building_e_v01.py and surroundings_e_v01.py:  python review_e_v01.py
"""
import json, math, sys
from pathlib import Path
import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
SRC = HERE.parent
sys.path.insert(0, str(SRC.parent / "_building_kit" / "codeart"))
from building_kit.upl_pixel import P, ROOT, to_rgba, from_rgba, hash01       # noqa: E402
import building_e_v01 as E                                                  # noqa: E402

OUT, REV = SRC / "export_draft", SRC / "review"
BSRC = SRC.parent / "uit_building_b_v01" / "export_draft"
GATE = SRC.parent / "uit_gate_v04/review/gate_a_full_v04_1x.png"
MANNEQUIN = ROOT / "game/assets/campus/gate_demo/uit_scale_test_16x24.png"


def load(path):
    return from_rgba(Image.open(path))


def main():
    lm = json.loads((OUT / "uit_building_e_landmarks_v01.json").read_text(encoding="utf-8"))
    fp = json.loads((OUT / "uit_building_e_footprint_v01.json").read_text(encoding="utf-8"))
    sur = json.loads((OUT / "uit_building_e_surroundings_v01.json").read_text(encoding="utf-8"))
    ox, oy = fp["sprite_top_left_game_px"]
    piv = np.array(E.PIVOT, float)
    man = load(MANNEQUIN)
    tw = np.array(E.poly("tower"))
    v_front, v_back = float((tw @ E.NV)[tw @ E.NV > (tw @ E.NV).max() - 40].min()), float((tw @ E.NV).min())
    u_end = float((tw @ E.EU).max())

    def in_front(g):
        g = np.array(g, float)
        return (g @ E.NV) > v_front - 2 or (g @ E.EU) > u_end - 2

    under, behind, front = [], [], []            # (sort y, order, array, top-left game px)

    def add(lst, arr, tl, sort_y):
        lst.append((sort_y, len(under) + len(behind) + len(front), arr, (int(round(tl[0])), int(round(tl[1])))))

    # Tòa E: apron decal, base, upper; surroundings from the layout JSON
    for p in sur["placements"]:
        tl = (p["top_left_pivot_px"][0] + piv[0], p["top_left_pivot_px"][1] + piv[1])
        gr = (p["ground_pivot_px"][0] + piv[0], p["ground_pivot_px"][1] + piv[1])
        arr = load(ROOT / p["reuse"]) if p["reuse"] else load(OUT / f"{p['sprite']}.png")
        if p["sprite"].endswith("_apron_v01"):
            add(under, arr, tl, -1e9)
        else:
            add(front if in_front(gr) else behind, arr, tl, gr[1])
    add(under, load(OUT / "uit_building_e_base_v01.png"), (ox, oy), 0)
    e_upper = load(OUT / "uit_building_e_upper_v01.png")

    # mannequins
    foot, top = E.STAIR_FOOT, E.STAIR_TOP
    a = foot + E.NV * 8
    add(front, man, (a[0] - 8, a[1] - 23), a[1])
    b = top + E.NV * 4
    add(front, man, (b[0] - 8, b[1] - E.PODIUM - 23), b[1])
    c = np.array([190.0, -1195.0])
    add(behind, man, (c[0] - 8, c[1] - 23), c[1])

    # Tòa B v02 (read-only), moved so that its pivot shares E's ground line and sits left of E
    bmeta = json.loads((BSRC / "uit_building_b_v02.atlas.json").read_text(encoding="utf-8"))
    pmeta = json.loads((BSRC / "uit_building_b_props_v02.atlas.json").read_text(encoding="utf-8"))
    batlas, patlas = load(BSRC / bmeta["texture"]), load(BSRC / pmeta["texture"])
    b_right = -871 - 289 + 575
    e_left = min(ox, min(piv[0] + p["top_left_pivot_px"][0] for p in sur["placements"]))
    TB = np.array([e_left - 40 - b_right, piv[1] - (-1450)])
    b_items = []
    for meta, atlas in ((bmeta, batlas), (pmeta, patlas)):
        for n, r in meta["regions"].items():
            x, y, w, h = r["region"]
            node = np.array(r["node_pos_game_px"], float) + TB
            b_items.append((r["z_index"], node[1], len(b_items), atlas[y:y + h, x:x + w],
                            (int(node[0] + r["offset"][0]), int(node[1] + r["offset"][1]))))
    bdoor = next(x for x in json.loads((BSRC / "uit_building_b_landmarks_v01.json").read_text(encoding="utf-8"))["landmarks"]
                 if x["id"] == "convex_door")
    d = np.array(bdoor["game_px"]) + TB + np.array([2, 30])
    b_items.append((0, d[1], len(b_items), man, (int(d[0] - 8), int(d[1] - 23))))

    gate = load(GATE)[:90]

    # canvas bounds
    boxes = [(tl[0], tl[1], tl[0] + arr.shape[1], tl[1] + arr.shape[0]) for lst in (under, behind, front)
             for _, _, arr, tl in lst]
    boxes += [(ox, oy, ox + e_upper.shape[1], oy + e_upper.shape[0])]
    boxes += [(tl[0], tl[1], tl[0] + arr.shape[1], tl[1] + arr.shape[0]) for _, _, _, arr, tl in b_items]
    bx = np.array(boxes)
    X0, Y0 = int(bx[:, 0].min()) - 24, int(bx[:, 1].min()) - 16
    gate_x = int(bx[:, 2].max()) + 24
    gy0 = int(piv[1]) - 64
    X1 = gate_x + gate.shape[1] + 16
    Y1 = max(int(bx[:, 3].max()), gy0 + gate.shape[0]) + 24
    W, H = X1 - X0, Y1 - Y0
    yy, xx = np.mgrid[0:H, 0:W]
    n = hash01(xx, yy, 3)
    sheet = np.where(n < 0.06, P["veg3"], np.where(n > 0.95, P["veg1"], P["veg2"])).astype(np.uint8)
    sheet[:, gate_x - X0 - 8:] = P["ink"]

    def blit(arr, tl):
        x, y = tl[0] - X0, tl[1] - Y0
        h, w = arr.shape
        dst = sheet[y:y + h, x:x + w]
        src = arr[:dst.shape[0], :dst.shape[1]]
        dst[src > 0] = src[src > 0]

    for it in sorted(b_items, key=lambda t: (t[0], t[1], t[2])):
        blit(it[3], it[4])
    for lst in (under, sorted(behind, key=lambda t: (t[0], t[1]))):
        for _, _, arr, tl in lst:
            blit(arr, tl)
    blit(e_upper, (int(ox), int(oy)))
    for _, _, arr, tl in sorted(front, key=lambda t: (t[0], t[1])):
        blit(arr, tl)
    blit(gate, (gate_x, gy0))

    img = to_rgba(sheet).convert("RGB")
    img.save(REV / "building_e_full_v01_1x.png")
    img.resize((W * 4, H * 4), Image.NEAREST).save(REV / "building_e_full_v01_4x.png", optimize=True)
    cx, cy = int(top[0]) - X0, int(top[1]) - Y0
    crop = img.crop((cx - 110, cy - 130, cx + 110, cy + 90))
    crop.resize((crop.width * 4, crop.height * 4), Image.NEAREST).save(REV / "building_e_door_v01_4x.png")
    print("sheet", (W, H), "B shift", TB.tolist(), "gate x", gate_x)


if __name__ == "__main__":
    main()
