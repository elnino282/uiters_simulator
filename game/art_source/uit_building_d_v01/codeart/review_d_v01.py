"""Review sheet for Tòa D v01 in its cluster: Tòa C v02, Tòa E v02 and the C-E link v01 (all read-only) at their real
game positions, drawn the way Godot draws them (decals by z, z 0 by ground y, the link roof at z 1 on top), with the
generated campus trees, Tòa D v01 in the intended order (apron and base first, everything behind its front face, the
upper layer, then everything in front), the gate A v04 strip at the side for scale and 16x24 mannequins: A at D's door,
B in front of D's long face, C behind D (hidden).
Outputs: ../review/building_d_v01_1x.png, building_d_v01_4x.png, building_d_door_v01_4x.png.
Run from this folder after building_d_v01.py and surroundings_d_v01.py:  python review_d_v01.py
"""
import json, sys
from pathlib import Path
import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
SRC = HERE.parent
ART = SRC.parent
sys.path.insert(0, str(ART / "_building_kit" / "codeart"))
sys.path.insert(0, str(ART / "uit_building_c_v01" / "codeart"))
from building_kit.upl_pixel import P, ROOT, to_rgba, hash01                # noqa: E402
import review_c_v01 as R1                                                  # noqa: E402 (read-only helpers)
import building_d_v01 as D                                                 # noqa: E402

OUT, REV = SRC / "export_draft", SRC / "review"
CSRC = ART / "uit_building_c_v01" / "export_draft"
LSRC = ART / "uit_link_c_e_v01" / "export_draft"
MANNEQUIN = ROOT / "game/assets/campus/gate_demo/uit_scale_test_16x24.png"


def main():
    under, behind, front, roof_items = [], [], [], []

    def add(lst, z, y, arr, tl):
        lst.append((z, y, len(under) + len(behind) + len(front), arr, (int(round(tl[0])), int(round(tl[1])))))

    for src, a, p, s in ((CSRC, "uit_building_c_v02.atlas.json", "uit_building_c_props_v02.atlas.json",
                          "uit_building_c_surroundings_v02.json"),
                         (R1.ESRC, "uit_building_e_v02.atlas.json", "uit_building_e_props_v02.atlas.json",
                          "uit_building_e_surroundings_v02.json")):
        for z, sy, arr, tl in R1.godot_items(src, a, p, s):
            add(under if z < 0 else front, z, sy, arr, tl)
    lay = json.loads((LSRC / "c_e_link_layout_v01.json").read_text(encoding="utf-8"))
    meta = json.loads((LSRC / "c_e_link_props_v01.atlas.json").read_text(encoding="utf-8"))
    add(under, lay["terrace"]["z_index"], 0, R1.load(LSRC / lay["terrace"]["texture"]), lay["terrace"]["node_pos_game_px"])
    atlas = R1.load(LSRC / meta["texture"])
    for r in meta["regions"].values():
        if r["region"] is None:
            continue
        x, y, w, h = r["region"]; node = r["node_pos_game_px"]
        add(front, 0, node[1], atlas[y:y + h, x:x + w], (node[0] + r["offset"][0], node[1] + r["offset"][1]))
    roof_items.append((R1.load(LSRC / lay["roof"]["texture"]), lay["roof"]["node_pos_game_px"]))

    # Tòa D v01: intended order (behind / in front of its front face)
    fp = json.loads((OUT / "uit_building_d_footprint_v01.json").read_text(encoding="utf-8"))
    sur = json.loads((OUT / "uit_building_d_surroundings_v01.json").read_text(encoding="utf-8"))
    ox, oy = fp["sprite_top_left_game_px"]
    piv = np.array(D.PIVOT, float)

    def d_behind(g):
        g = np.asarray(g, float)
        u, w = float(g @ D.EU), float(g @ D.NV)
        return D.U0 - 2 <= u <= D.U1 + 2 and w < D.W1 - 2

    for p in sur["placements"]:
        tl = (p["top_left_pivot_px"][0] + piv[0], p["top_left_pivot_px"][1] + piv[1])
        gr = (p["ground_pivot_px"][0] + piv[0], p["ground_pivot_px"][1] + piv[1])
        arr = R1.load(ROOT / p["reuse"]) if p["reuse"] else R1.load(OUT / f"{p['sprite']}.png")
        if p["sprite"].endswith("_apron_v01"):
            add(under, -3, -1e9, arr, tl)
        else:
            add(behind if d_behind(gr) else front, 0, gr[1], arr, tl)
    add(under, -2, 0, R1.load(OUT / "uit_building_d_base_v01.png"), (ox, oy))
    d_upper = R1.load(OUT / "uit_building_d_upper_v01.png")
    for scene, pos in R1.campus_trees((-760, -2950, 620, -1150)):
        arr, off = R1.scene_sprite(scene)
        add(behind if d_behind(pos) else front, 0, pos[1], arr, (pos[0] + off[0], pos[1] + off[1]))
    man = R1.load(MANNEQUIN)
    lmk = {x["id"]: x for x in json.loads((OUT / "uit_building_d_landmarks_v01.json").read_text(encoding="utf-8"))["landmarks"]}
    men = {"A door": np.array(lmk["main_entrance"]["game_px"], float),
           "B long face": np.array(D.uw(D.WINDOWS[0]["u"][0] + 4, D.W1 + 18)),
           "C behind": np.array(D.uw((D.U0 + D.U1) / 2, D.W0 - 14))}
    for g in men.values():
        add(behind if d_behind(g) else front, 0, int(round(g[1])), man, (g[0] - 8, g[1] - 23))

    gate = R1.load(R1.GATE)[:90]
    corners = np.array([D.uw(u, w) for u in (D.U0 - 120, D.U1 + 120) for w in (D.W0 - 60, D.W1 + 120)])
    cl = [(-420, -2380), (520, -1360)]                              # Tòa C sprite and the link (game px)
    pts = np.vstack([corners, np.array(cl)])
    X0, Y0 = int(pts[:, 0].min()) - 40, int(pts[:, 1].min()) - 100
    gate_x = int(pts[:, 0].max()) + 24
    W, H = gate_x + gate.shape[1] + 16 - X0, int(pts[:, 1].max()) + 40 - Y0
    yy, xx = np.mgrid[0:H, 0:W]
    n = hash01(xx + X0, yy + Y0, 3)
    sheet = np.where(n < 0.06, P["veg3"], np.where(n > 0.95, P["veg1"], P["veg2"])).astype(np.uint8)
    sheet[:, gate_x - X0 - 8:] = P["ink"]

    def blit(arr, tl):
        x, y = tl[0] - X0, tl[1] - Y0
        h, w = arr.shape
        xa, ya, xb, yb = max(x, 0), max(y, 0), min(x + w, W), min(y + h, H)
        if xa >= xb or ya >= yb:
            return
        src = arr[ya - y:yb - y, xa - x:xb - x]
        d = sheet[ya:yb, xa:xb]
        d[src > 0] = src[src > 0]

    for z, sy, o, arr, tl in sorted(under, key=lambda t: (t[0], t[1], t[2])):
        blit(arr, tl)
    for z, sy, o, arr, tl in sorted(behind, key=lambda t: t[1]):
        blit(arr, tl)
    blit(d_upper, (int(ox), int(oy)))
    for z, sy, o, arr, tl in sorted(front, key=lambda t: t[1]):
        blit(arr, tl)
    for arr, tl in roof_items:
        blit(arr, tl)
    gy0, gx0 = int(D.PIVOT[1]) - Y0 - 40, gate_x - X0
    sub = sheet[gy0:gy0 + gate.shape[0], gx0:gx0 + gate.shape[1]]
    sub[gate > 0] = gate[gate > 0]
    img = to_rgba(sheet).convert("RGB")
    img.save(REV / "building_d_v01_1x.png")
    img.resize((W * 4, H * 4), Image.NEAREST).save(REV / "building_d_v01_4x.png", optimize=True)
    g = men["A door"]
    cx, cy = int(g[0]) - X0, int(g[1]) - Y0
    c = img.crop((cx - 100, cy - 110, cx + 100, cy + 50))
    c.resize((c.width * 4, c.height * 4), Image.NEAREST).save(REV / "building_d_door_v01_4x.png")
    print("sheet", (W, H), "mannequins", {k: [round(float(v[0])), round(float(v[1]))] for k, v in men.items()})


if __name__ == "__main__":
    main()
