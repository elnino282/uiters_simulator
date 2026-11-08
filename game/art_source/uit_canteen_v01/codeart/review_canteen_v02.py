"""Review sheet for Nhà ăn v02, drawn from the v02 atlases exactly as main.tscn places them (PD-029): decals and bases
first (z < 0, by z then y), then every z = 0 node by its ground y (the 16 px upper columns at their node positions, the
arch legs, the easel, the step cheeks, the trees, Tòa B's parts, the Café Vối draft, the mannequins), then the walkway
roof (z 1). Tòa B v02 is read-only.
Mannequins (16x24): A at the entrance (loc_nha_an_door), B under the walkway roof, C in front of the large drum,
D beside the small drum, E behind the back block (hidden), F in the walkway's inner part (hidden by the large drum).
Outputs: ../review/canteen_v02_1x.png (neighbourhood), canteen_v02_4x.png (Nhà ăn), canteen_door_v02_4x.png,
canteen_v02_faded_1x.png (walkway roof at 35 %, as when the player is under it).
Run from this folder after building_canteen_v02.py and surroundings_canteen_v02.py:  python review_canteen_v02.py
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
from building_kit.upl_pixel import P, ROOT, to_rgba, hash01, RGB            # noqa: E402
import review_c_v01 as R1                                                  # noqa: E402
import building_canteen_v01 as B                                           # noqa: E402 (geometry only)

OUT, REV = SRC / "export_draft", SRC / "review"
MANNEQUIN = ROOT / "game/assets/campus/gate_demo/uit_scale_test_16x24.png"
SPRITES = ROOT / "game/data/campus_3d/building_sprites.json"
BOX = (-1800, -2700, -380, -1700)                    # neighbourhood sheet (game px)
NEAR = (-1760, -2700, -1040, -2020)                  # Nhà ăn crop for the 4x sheet


def main():
    items, top = [], []

    def add(z, y, arr, tl):
        items.append((z, y, len(items), arr, (int(round(tl[0])), int(round(tl[1])))))

    # Tòa B v02 (read-only) and the Café Vối draft
    for z, sy, arr, tl in R1.godot_items(R1.BSRC, "uit_building_b_v02.atlas.json", "uit_building_b_props_v02.atlas.json",
                                         "uit_building_b_surroundings_v02.json"):
        add(z, sy, arr, tl)
    sp = next(b for b in json.loads(SPRITES.read_text(encoding="utf-8"))["buildings"] if b["id"] == "building_03")
    cafe = R1.load(ROOT / "game" / sp["texture"].replace("res://", ""))
    add(0, sp["pivot"][1], cafe, (sp["pivot"][0] + sp["offset"][0], sp["pivot"][1] + sp["offset"][1]))
    for scene, pos in R1.campus_trees(BOX):
        arr, off = R1.scene_sprite(scene)
        add(0, pos[1], arr, (pos[0] + off[0], pos[1] + off[1]))

    # Nhà ăn v02
    place = json.loads((OUT / "uit_canteen_surroundings_v02.json").read_text(encoding="utf-8"))
    for src_json in ("uit_canteen_v02.atlas.json", "uit_canteen_props_v02.atlas.json"):
        meta = json.loads((OUT / src_json).read_text(encoding="utf-8"))
        atlas = R1.load(OUT / meta["texture"])
        for n, r in meta["regions"].items():
            node = r.get("node_pos_game_px")
            if node is None:
                continue
            x, y, w, h = r["region"]
            add(r["z_index"], node[1], atlas[y:y + h, x:x + w], (node[0] + r["offset"][0], node[1] + r["offset"][1]))
    pmeta = json.loads((OUT / "uit_canteen_props_v02.atlas.json").read_text(encoding="utf-8"))
    patlas = R1.load(OUT / pmeta["texture"])
    reg = lambda n: (lambda r: patlas[r[1]:r[1] + r[3], r[0]:r[0] + r[2]])(pmeta["regions"][n]["region"])
    for d in place["decals"] + place["props"]:
        node = d["node_pos_game_px"]
        add(d["z_index"], node[1], reg(d["region"]), (node[0] + d["offset"][0], node[1] + d["offset"][1]))
    for r in place["reused"]:
        arr, off = R1.scene_sprite(r["scene"])
        node = r["node_pos_game_px"]
        add(0, node[1], arr, (node[0] + off[0], node[1] + off[1]))
    roof = (reg("walkway_roof"), place["walkway_roof"]["node_pos_game_px"])
    cols = [r for r in json.loads((OUT / "uit_canteen_v02.atlas.json").read_text(encoding="utf-8"))["regions"]
            if r.startswith("upper_c")]

    man = R1.load(MANNEQUIN)
    men = {"A entrance": np.array(place["locations"]["loc_nha_an_door"], float),
           "B under the roof": np.array(B.wk(B.LEN - 40, 0.1)),
           "C front of drum": np.array(B.DRUMS["large"][0]) + np.array([20.0, B.DRUMS["large"][1] + B.RING_W + 14]),
           "D beside small drum": np.array(B.DRUMS["small"][0]) + np.array([-B.DRUMS["small"][1] - 20, 30.0]),
           "E behind": np.array([-1430.0, -2570.0]),
           "F inner walkway": np.array(B.wk(30, 0.0))}
    for g in men.values():
        add(0, int(round(g[1])), man, (g[0] - 8, g[1] - 23))

    def render(box, roof_alpha=1.0):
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
                return None
            src = arr[ya - y:yb - y, xa - x:xb - x]
            d = dst[ya:yb, xa:xb]
            d[src > 0] = src[src > 0]
            return (xa, ya, xb, yb, src > 0)

        for z, sy, o, arr, t in sorted(items, key=lambda q: (q[0], q[1], q[2])):
            blit(arr, t, sheet)
        rgb = np.array(RGB, np.uint8)[sheet].astype(float)
        layer = np.zeros_like(sheet)
        hit = blit(roof[0], roof[1], layer)
        if hit:
            m = layer > 0
            rgb[m] = rgb[m] * (1 - roof_alpha) + np.array(RGB, np.uint8)[layer[m]] * roof_alpha
        return Image.fromarray(rgb.round().astype(np.uint8))

    big = render(BOX)
    big.save(REV / "canteen_v02_1x.png")
    near = render(NEAR)
    near.resize((near.width * 4, near.height * 4), Image.NEAREST).save(REV / "canteen_v02_4x.png", optimize=True)
    render(NEAR, roof_alpha=0.35).save(REV / "canteen_v02_faded_1x.png")
    g = men["A entrance"]
    cx, cy = int(g[0]) - NEAR[0], int(g[1]) - NEAR[1]
    c = near.crop((cx - 120, cy - 110, cx + 60, cy + 40))
    c.resize((c.width * 4, c.height * 4), Image.NEAREST).save(REV / "canteen_door_v02_4x.png")
    print("strips", len(cols), "mannequins", {k: [round(float(v[0])), round(float(v[1]))] for k, v in men.items()})


if __name__ == "__main__":
    main()
