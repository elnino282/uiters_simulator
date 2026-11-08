"""Review sheet for Tòa D v02, drawn the way Godot will draw it (PD-028): decals and bases first (z < 0, by z then y),
then every z = 0 node by its ground y, then the C-E link roof (z 1). Tòa C v02, Tòa E v02 and the C-E link v01 are
read-only. Mannequins test the sort: A at the door (loc_toa_d_door), B under the porch, C in front of the long face,
D beside the visible short end, E behind the building (hidden).
Outputs: ../review/building_d_full_v02_1x.png, building_d_full_v02_4x.png, building_d_door_v02_4x.png
Run from this folder after building_d_v02.py and surroundings_d_v02.py:  python review_d_v02.py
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
import review_c_v01 as R1                                                  # noqa: E402
import building_d_v01 as D                                                 # noqa: E402

OUT, REV = SRC / "export_draft", SRC / "review"
CSRC = ART / "uit_building_c_v01" / "export_draft"
LSRC = ART / "uit_link_c_e_v01" / "export_draft"
MANNEQUIN = ROOT / "game/assets/campus/gate_demo/uit_scale_test_16x24.png"


def main():
    items, top = [], []

    def add(z, y, arr, tl):
        items.append((z, y, len(items), arr, (int(round(tl[0])), int(round(tl[1])))))

    for src, a, p, s in ((CSRC, "uit_building_c_v02.atlas.json", "uit_building_c_props_v02.atlas.json",
                          "uit_building_c_surroundings_v02.json"),
                         (R1.ESRC, "uit_building_e_v02.atlas.json", "uit_building_e_props_v02.atlas.json",
                          "uit_building_e_surroundings_v02.json"),
                         (OUT, "uit_building_d_v02.atlas.json", "uit_building_d_props_v02.atlas.json",
                          "uit_building_d_surroundings_v02.json")):
        for z, sy, arr, tl in R1.godot_items(src, a, p, s):
            add(z, sy, arr, tl)
    lay = json.loads((LSRC / "c_e_link_layout_v01.json").read_text(encoding="utf-8"))
    meta = json.loads((LSRC / "c_e_link_props_v01.atlas.json").read_text(encoding="utf-8"))
    add(lay["terrace"]["z_index"], 0, R1.load(LSRC / lay["terrace"]["texture"]), lay["terrace"]["node_pos_game_px"])
    atlas = R1.load(LSRC / meta["texture"])
    for r in meta["regions"].values():
        if r["region"] is None:
            continue
        x, y, w, h = r["region"]; node = r["node_pos_game_px"]
        add(0, node[1], atlas[y:y + h, x:x + w], (node[0] + r["offset"][0], node[1] + r["offset"][1]))
    top.append((R1.load(LSRC / lay["roof"]["texture"]), lay["roof"]["node_pos_game_px"]))
    for scene, pos in R1.campus_trees((-760, -2950, 620, -1150)):
        arr, off = R1.scene_sprite(scene)
        add(0, pos[1], arr, (pos[0] + off[0], pos[1] + off[1]))
    place = json.loads((OUT / "uit_building_d_surroundings_v02.json").read_text(encoding="utf-8"))
    man = R1.load(MANNEQUIN)
    men = {"A door": np.array(place["locations"]["loc_toa_d_door"], float),
           "B under the porch": np.array(D.uw(D.DOOR_U, D.W1 + 8)),
           "C long face": np.array(D.uw(D.WINDOWS[0]["u"][0] + 4, D.W1 + 18)),
           "D beside the end": np.array(D.uw(D.U0 - 14, (D.W0 + D.W1) / 2)),
           "E behind": np.array(D.uw((D.U0 + D.U1) / 2, D.W0 - 14))}
    for g in men.values():
        add(0, int(round(g[1])), man, (g[0] - 8, g[1] - 23))

    corners = np.array([D.uw(u, w) for u in (D.U0 - 120, D.U1 + 120) for w in (D.W0 - 60, D.W1 + 120)])
    X0, Y0 = int(corners[:, 0].min()), int(corners[:, 1].min()) - 80
    W, H = int(corners[:, 0].max()) - X0, int(corners[:, 1].max()) + 20 - Y0
    yy, xx = np.mgrid[0:H, 0:W]
    n = hash01(xx + X0, yy + Y0, 3)
    sheet = np.where(n < 0.06, P["veg3"], np.where(n > 0.95, P["veg1"], P["veg2"])).astype(np.uint8)

    def blit(arr, tl):
        x, y = tl[0] - X0, tl[1] - Y0
        h, w = arr.shape
        xa, ya, xb, yb = max(x, 0), max(y, 0), min(x + w, W), min(y + h, H)
        if xa >= xb or ya >= yb:
            return
        src = arr[ya - y:yb - y, xa - x:xb - x]
        d = sheet[ya:yb, xa:xb]
        d[src > 0] = src[src > 0]

    for z, sy, o, arr, tl in sorted(items, key=lambda t: (t[0], t[1], t[2])):
        blit(arr, tl)
    for arr, tl in top:
        blit(arr, tl)
    img = to_rgba(sheet).convert("RGB")
    img.save(REV / "building_d_full_v02_1x.png")
    img.resize((W * 4, H * 4), Image.NEAREST).save(REV / "building_d_full_v02_4x.png", optimize=True)
    g = men["A door"]
    cx, cy = int(g[0]) - X0, int(g[1]) - Y0
    c = img.crop((cx - 100, cy - 110, cx + 100, cy + 50))
    c.resize((c.width * 4, c.height * 4), Image.NEAREST).save(REV / "building_d_door_v02_4x.png")
    print("sheet", (W, H), "mannequins", {k: [round(float(v[0])), round(float(v[1]))] for k, v in men.items()})


if __name__ == "__main__":
    main()
