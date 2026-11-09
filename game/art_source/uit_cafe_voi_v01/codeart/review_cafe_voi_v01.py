"""Review sheet for Café Vối v01 at its real game position (Phase 01 layout = satellite layout) beside Tòa B, C, D, E v02
and the C–E link (read-only), drawn the way Godot would draw the intended v02 (proposed PD-030): decals and bases first
(z < 0, by z then y), then every z = 0 item by its ground y - the café's upper cut into 16 px screen columns, each at the
front-most ground point of the footprint in its column; tables, chairs, poles, planters, counter, board, pots; the
generated trees; the neighbours' parts; the mannequins - then the umbrellas, the tarp and the C–E roof (z 1).
Mannequins (16x24): A at the entrance (loc_cafe_voi), B between the tables, C under an umbrella, D on the pavement in
front, E behind the back annex (hidden), F under the tarp at the north-east end.
Outputs: ../review/cafe_voi_v01_1x.png (neighbourhood), cafe_voi_v01_4x.png (Café Vối), cafe_voi_door_v01_4x.png,
cafe_voi_v01_faded_1x.png (umbrellas and tarp at 35 %).
Run from this folder after building_cafe_voi_v01.py and surroundings_cafe_voi_v01.py:  python review_cafe_voi_v01.py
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
from building_kit.upl_pixel import P, ROOT, hash01, RGB                    # noqa: E402
import review_c_v01 as R1                                                  # noqa: E402
import building_cafe_voi_v01 as B                                          # noqa: E402

OUT, REV = SRC / "export_draft", SRC / "review"
CSRC = ART / "uit_building_c_v01" / "export_draft"
DSRC = ART / "uit_building_d_v01" / "export_draft"
LSRC = ART / "uit_link_c_e_v01" / "export_draft"
MANNEQUIN = ROOT / "game/assets/campus/gate_demo/uit_scale_test_16x24.png"
STRIP = 16
BOX = (-900, -2760, -60, -1880)
NEAR = (-760, -2600, -300, -2180)


def strips(upper, tl, poly):
    out = []
    for c0 in range(0, upper.shape[1], STRIP):
        a = upper[:, c0:c0 + STRIP]
        if not a.any():
            continue
        x0, x1 = tl[0] + c0, tl[0] + c0 + a.shape[1]
        ys = []
        for i in range(len(poly)):
            p, q = np.array(poly[i]), np.array(poly[(i + 1) % len(poly)])
            for k in range(41):
                g = p + (q - p) * k / 40
                if x0 <= g[0] < x1:
                    ys.append(g[1])
        sy = int(np.floor(max(ys))) if ys else int(tl[1] + upper.shape[0])
        out.append((sy, a, (x0, tl[1])))
    return out


def main():
    items, top = [], []

    def add(z, y, arr, tl):
        items.append((z, y, len(items), arr, (int(round(tl[0])), int(round(tl[1])))))

    for src, a, p, s in ((R1.BSRC, "uit_building_b_v02.atlas.json", "uit_building_b_props_v02.atlas.json",
                          "uit_building_b_surroundings_v02.json"),
                         (CSRC, "uit_building_c_v02.atlas.json", "uit_building_c_props_v02.atlas.json",
                          "uit_building_c_surroundings_v02.json"),
                         (R1.ESRC, "uit_building_e_v02.atlas.json", "uit_building_e_props_v02.atlas.json",
                          "uit_building_e_surroundings_v02.json"),
                         (DSRC, "uit_building_d_v02.atlas.json", "uit_building_d_props_v02.atlas.json",
                          "uit_building_d_surroundings_v02.json")):
        for z, sy, arr, tl in R1.godot_items(src, a, p, s):
            add(z, sy, arr, tl)
    lay = json.loads((LSRC / "c_e_link_layout_v01.json").read_text(encoding="utf-8"))
    meta = json.loads((LSRC / "c_e_link_props_v01.atlas.json").read_text(encoding="utf-8"))
    add(lay["terrace"]["z_index"], 0, R1.load(LSRC / lay["terrace"]["texture"]), lay["terrace"]["node_pos_game_px"])
    latlas = R1.load(LSRC / meta["texture"])
    for r in meta["regions"].values():
        if r["region"] is None:
            continue
        x, y, w, h = r["region"]; node = r["node_pos_game_px"]
        add(0, node[1], latlas[y:y + h, x:x + w], (node[0] + r["offset"][0], node[1] + r["offset"][1]))
    top.append((R1.load(LSRC / lay["roof"]["texture"]), lay["roof"]["node_pos_game_px"], 1.0))
    for scene, pos in R1.campus_trees(BOX):
        arr, off = R1.scene_sprite(scene)
        add(0, pos[1], arr, (pos[0] + off[0], pos[1] + off[1]))

    place = json.loads((OUT / "uit_cafe_voi_surroundings_v01.json").read_text(encoding="utf-8"))
    dec = place["decals"][0]
    add(dec["z_index"], 0, R1.load(OUT / dec["texture"]), dec["node_pos_game_px"])
    fp = json.loads((OUT / "uit_cafe_voi_footprint_v01.json").read_text(encoding="utf-8"))
    tl = [int(v) for v in fp["sprite_top_left_game_px"]]
    add(-2, B.PIVOT[1], R1.load(OUT / "uit_cafe_voi_base_v01.png"), tl)
    upper = R1.load(OUT / "uit_cafe_voi_upper_v01.png")
    poly = B.footprint_game()
    cols = strips(upper, tl, poly)
    for sy, a, t in cols:
        add(0, sy, a, t)
    od = json.loads((OUT / "uit_cafe_voi_outdoor_v01.json").read_text(encoding="utf-8"))
    oat = R1.load(OUT / od["texture"])
    for r in od["parts"].values():
        if "region" not in r:
            continue
        x, y, w, h = r["region"]; node = r["node_pos_game_px"]
        add(0, node[1], oat[y:y + h, x:x + w], (node[0] + r["offset"][0], node[1] + r["offset"][1]))
    canopies = []
    for r in od["canopies"].values():
        x, y, w, h = r["region"]
        canopies.append((oat[y:y + h, x:x + w], r["node_pos_game_px"]))

    man = R1.load(MANNEQUIN)
    men = {"A entrance": np.array(place["locations"]["loc_cafe_voi"], float),
           "B between tables": np.array(B.uw(1380, B.TABLE_W)),
           "C under umbrella": np.array(B.uw(B.UMBRELLAS_U[2], B.UMB_W)),
           "D pavement": np.array(B.uw(1250, B.PL["w"][1] + 18)),
           "E behind": np.array(B.uw(1330, B.AN["w"][0] - 14)),
           "F under tarp": np.array(B.uw(B.U1 + 15, (B.TARP["w"][0] + B.TARP["w"][1]) / 2))}
    for g in men.values():
        add(0, int(round(g[1])), man, (g[0] - 8, g[1] - 23))

    def render(box, canopy_alpha=1.0):
        X0, Y0, X1, Y1 = box
        W, H = X1 - X0, Y1 - Y0
        yy, xx = np.mgrid[0:H, 0:W]
        n = hash01(xx + X0, yy + Y0, 3)
        sheet = np.where(n < 0.06, P["veg3"], np.where(n > 0.95, P["veg1"], P["veg2"])).astype(np.uint8)

        def blit(arr, t, dst):
            x, y = t[0] - X0, t[1] - Y0
            h, w = arr.shape
            xa, ya, xb, yb = max(x, 0), max(y, 0), min(x + w, W), min(y + h, H)
            if xa >= xb or ya >= yb:
                return
            src = arr[ya - y:yb - y, xa - x:xb - x]
            d = dst[ya:yb, xa:xb]
            d[src > 0] = src[src > 0]

        for z, sy, o, arr, t in sorted(items, key=lambda q: (q[0], q[1], q[2])):
            blit(arr, t, sheet)
        rgb = np.array(RGB, np.uint8)[sheet].astype(float)
        for arr, t, alpha in top + [(a, t, canopy_alpha) for a, t in canopies]:
            layer = np.zeros_like(sheet)
            blit(arr, t, layer)
            m = layer > 0
            rgb[m] = rgb[m] * (1 - alpha) + np.array(RGB, np.uint8)[layer[m]] * alpha
        return Image.fromarray(rgb.round().astype(np.uint8))

    render(BOX).save(REV / "cafe_voi_v01_1x.png")
    near = render(NEAR)
    near.resize((near.width * 4, near.height * 4), Image.NEAREST).save(REV / "cafe_voi_v01_4x.png", optimize=True)
    render(NEAR, canopy_alpha=0.35).save(REV / "cafe_voi_v01_faded_1x.png")
    g = men["A entrance"]
    cx, cy = int(g[0]) - NEAR[0], int(g[1]) - NEAR[1]
    c = near.crop((cx - 90, cy - 110, cx + 90, cy + 40))
    c.resize((c.width * 4, c.height * 4), Image.NEAREST).save(REV / "cafe_voi_door_v01_4x.png")
    print("strips", len(cols), "mannequins", {k: [round(float(v[0])), round(float(v[1]))] for k, v in men.items()})


if __name__ == "__main__":
    main()
