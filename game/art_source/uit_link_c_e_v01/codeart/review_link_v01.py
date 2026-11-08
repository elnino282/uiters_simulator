"""Review sheet for the C-E link v01, drawn the way Godot will draw it: decals by z (link terrace -4, aprons -3, bases
-2), then every z = 0 node by its ground y (Tòa C and Tòa E v02 strips and props, the link's posts / beds / umbrellas,
the generated campus trees, 16x24 mannequins), then the link roof at z 1 on top.
Tòa C v02 and Tòa E v02 are read-only (their atlases and layouts); nothing of theirs is written.
Mannequins: A under the canopy at Tòa C's end, B on the plaza, C at the foot of the east steps, D behind a post.
Outputs: ../review/c_e_link_v01_1x.png, c_e_link_v01_4x.png (roof opaque) and c_e_link_v01_faded_1x.png (roof at the
in-game faded alpha 0.35, for review only: blended colours are not palette art).
Run from this folder after link_c_e_v01.py:  python review_link_v01.py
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
import link_c_e_v01 as L                                                   # noqa: E402

OUT, REV = SRC / "export_draft", SRC / "review"
CSRC = ART / "uit_building_c_v01" / "export_draft"
MANNEQUIN = ROOT / "game/assets/campus/gate_demo/uit_scale_test_16x24.png"


def main():
    items = []                                                        # (z, sort y, order, array, top-left)

    def add(z, y, arr, tl):
        items.append((z, y, len(items), arr, (int(round(tl[0])), int(round(tl[1])))))

    for src, a, p, s in ((CSRC, "uit_building_c_v02.atlas.json", "uit_building_c_props_v02.atlas.json",
                          "uit_building_c_surroundings_v02.json"),
                         (R1.ESRC, "uit_building_e_v02.atlas.json", "uit_building_e_props_v02.atlas.json",
                          "uit_building_e_surroundings_v02.json")):
        for z, sy, arr, tl in R1.godot_items(src, a, p, s):
            add(z, sy, arr, tl)
    lay = json.loads((OUT / "c_e_link_layout_v01.json").read_text(encoding="utf-8"))
    meta = json.loads((OUT / "c_e_link_props_v01.atlas.json").read_text(encoding="utf-8"))
    t = lay["terrace"]
    add(t["z_index"], 0, R1.load(OUT / t["texture"]), t["node_pos_game_px"])
    atlas = R1.load(OUT / meta["texture"])
    for n, r in meta["regions"].items():
        if r["region"] is None:
            continue
        x, y, w, h = r["region"]; node = r["node_pos_game_px"]
        add(0, node[1], atlas[y:y + h, x:x + w], (node[0] + r["offset"][0], node[1] + r["offset"][1]))
    for scene, pos in R1.campus_trees((-750, -2000, 150, -1150)):
        arr, off = R1.scene_sprite(scene)
        add(0, pos[1], arr, (pos[0] + off[0], pos[1] + off[1]))
    man = R1.load(MANNEQUIN)
    st = max(L.G["steps"], key=lambda s: s["u"][0])
    men = {"A under the canopy": np.array(L.uv(1066, -1205)),
           "B on the plaza": np.array(L.uv(1330, -900)),
           "C east steps foot": np.array(L.uv((st["u"][0] + st["u"][1]) / 2, st["v"][0] - 8)),
           "D behind a post": np.array(L.uv(1088, -1140))}
    for g in men.values():
        add(0, int(round(g[1])), man, (g[0] - 8, g[1] - 23))
    roof = R1.load(OUT / lay["roof"]["texture"])
    rtl = lay["roof"]["node_pos_game_px"]

    # canvas: the link region plus a margin
    corners = np.array([L.uv(u, v) for u in (980, 1560) for v in (-1300, -690)])
    X0, Y0 = int(corners[:, 0].min()), int(corners[:, 1].min()) - 140
    X1, Y1 = int(corners[:, 0].max()), int(corners[:, 1].max()) + 20
    W, H = X1 - X0, Y1 - Y0
    yy, xx = np.mgrid[0:H, 0:W]
    n = hash01(xx + X0, yy + Y0, 3)
    sheet = np.where(n < 0.06, P["veg3"], np.where(n > 0.95, P["veg1"], P["veg2"])).astype(np.uint8)

    def blit(dst, arr, tl):
        x, y = tl[0] - X0, tl[1] - Y0
        h, w = arr.shape
        xa, ya = max(x, 0), max(y, 0)
        xb, yb = min(x + w, W), min(y + h, H)
        if xa >= xb or ya >= yb:
            return
        src = arr[ya - y:yb - y, xa - x:xb - x]
        d = dst[ya:yb, xa:xb]
        d[src > 0] = src[src > 0]

    for z, sy, o, arr, tl in sorted(items, key=lambda t_: (t_[0], t_[1], t_[2])):
        blit(sheet, arr, tl)
    base = sheet.copy()
    blit(sheet, roof, rtl)
    img = to_rgba(sheet).convert("RGB")
    img.save(REV / "c_e_link_v01_1x.png")
    img.resize((W * 4, H * 4), Image.NEAREST).save(REV / "c_e_link_v01_4x.png", optimize=True)
    # faded roof (alpha 0.35 over the scene below it)
    under = np.array(to_rgba(base).convert("RGB"), float)
    over = np.array(img, float)
    rm = np.zeros((H, W), bool)
    rr = np.zeros((H, W), np.uint8)
    blit(rr, roof, rtl)
    rm = rr > 0
    mix = under.copy()
    mix[rm] = under[rm] * 0.65 + over[rm] * 0.35
    Image.fromarray(mix.astype(np.uint8)).save(REV / "c_e_link_v01_faded_1x.png")
    print("sheet", (W, H), "mannequins", {k: [round(float(v[0])), round(float(v[1]))] for k, v in men.items()})


if __name__ == "__main__":
    main()
