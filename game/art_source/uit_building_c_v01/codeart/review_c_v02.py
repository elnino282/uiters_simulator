"""Review sheet for Tòa C v02, drawn the way Godot will draw it (PD-026): decals and bases first (z < 0, by z then y),
then every z = 0 node sorted by its ground y. Tòa B v02 and Tòa E v02 (read-only) stand at their real positions, with
the generated campus trees (World/Trees) and the gate A v04 strip at the side for scale. 16x24 mannequins test the
sort: A at the main entrance (loc_toa_c_door), B in front of the north wing, C beside the west end, D behind the south
wing (hidden).
Run from this folder after building_c_v02.py and surroundings_c_v02.py:  python review_c_v02.py
"""
import json
from pathlib import Path
import numpy as np
from PIL import Image

import building_c_v01 as V1
import review_c_v01 as R1
from building_kit.upl_pixel import P, ROOT, to_rgba, hash01        # noqa: E402

HERE = Path(__file__).resolve().parent
OUT, REV = HERE.parent / "export_draft", HERE.parent / "review"


def main():
    items = []                                                        # (z, sort_y, order, array, top-left game px)
    groups = (
        (OUT, "uit_building_c_v02.atlas.json", "uit_building_c_props_v02.atlas.json", "uit_building_c_surroundings_v02.json"),
        (R1.ESRC, "uit_building_e_v02.atlas.json", "uit_building_e_props_v02.atlas.json", "uit_building_e_surroundings_v02.json"),
    )
    for src, a, p, s in groups:
        for z, sy, arr, tl in R1.godot_items(src, a, p, s):
            items.append((z, sy, len(items), arr, tl))
    # Tòa B v02: its props atlas carries the node positions; bikes and reused scenes live in the surroundings JSON
    bmeta = json.loads((R1.BSRC / "uit_building_b_v02.atlas.json").read_text(encoding="utf-8"))
    pmeta = json.loads((R1.BSRC / "uit_building_b_props_v02.atlas.json").read_text(encoding="utf-8"))
    bsur = json.loads((R1.BSRC / "uit_building_b_surroundings_v02.json").read_text(encoding="utf-8"))
    for meta in (bmeta, pmeta):
        atlas = R1.load(R1.BSRC / meta["texture"])
        for r in meta["regions"].values():
            x, y, w, h = r["region"]; node = r["node_pos_game_px"]
            items.append((r["z_index"], node[1], len(items), atlas[y:y + h, x:x + w],
                          (node[0] + r["offset"][0], node[1] + r["offset"][1])))
    bikes = R1.load(R1.BSRC / "uit_motorbike_v01.png")
    for bk in bsur["bikes"]:
        node, f = bk["node_pos_game_px"], bk["frame"]
        items.append((0, node[1], len(items), bikes[:, f * 20:(f + 1) * 20],
                      (node[0] + bk["offset"][0], node[1] + bk["offset"][1])))
    for r in bsur["reused"]:
        arr, off = R1.scene_sprite(r["scene"])
        node = r["node_pos_game_px"]
        items.append((0, node[1], len(items), arr, (node[0] + off[0], node[1] + off[1])))
    for scene, pos in R1.campus_trees((-1250, -2500, 620, -980)):
        arr, off = R1.scene_sprite(scene)
        items.append((0, pos[1], len(items), arr, (pos[0] + off[0], pos[1] + off[1])))

    place = json.loads((OUT / "uit_building_c_surroundings_v02.json").read_text(encoding="utf-8"))
    man = R1.load(R1.MANNEQUIN)
    v_n = max(r["v"][1] for r in V1.WINGS)
    men = {"A main entrance": np.array(place["locations"]["loc_toa_c_door"], float),
           "B north wing": np.array(V1.uv(1250, v_n + 10)),
           "C west end": np.array(V1.uv(V1.WEST["u"][0] - 10, (V1.WEST["v"][0] + V1.WEST["v"][1]) / 2)),
           "D behind": np.array(V1.uv(1200, min(r["v"][0] for r in V1.WINGS) - 10))}
    for g in men.values():
        items.append((0, int(round(g[1])), len(items), man, (int(round(g[0])) - 8, int(round(g[1])) - 23)))

    gate = R1.load(R1.GATE)[:90]
    bx = np.array([(t[0], t[1], t[0] + a.shape[1], t[1] + a.shape[0]) for _, _, _, a, t in items], float)
    X0, Y0 = int(bx[:, 0].min()) - 16, int(bx[:, 1].min()) - 16
    gate_x = int(bx[:, 2].max()) + 24
    W, H = gate_x + gate.shape[1] + 16 - X0, int(bx[:, 3].max()) + 16 - Y0
    yy, xx = np.mgrid[0:H, 0:W]
    n = hash01(xx, yy, 3)
    sheet = np.where(n < 0.06, P["veg3"], np.where(n > 0.95, P["veg1"], P["veg2"])).astype(np.uint8)
    sheet[:, gate_x - X0 - 8:] = P["ink"]
    for z, sy, o, arr, (tx, ty) in sorted(items, key=lambda t: (t[0], t[1], t[2])):
        x, y = int(round(tx)) - X0, int(round(ty)) - Y0
        h, w = arr.shape
        dst = sheet[y:y + h, x:x + w]
        src = arr[:dst.shape[0], :dst.shape[1]]
        dst[src > 0] = src[src > 0]
    gy0, gx0 = int(V1.PIVOT[1]) - 64 - Y0, gate_x - X0
    sub = sheet[gy0:gy0 + gate.shape[0], gx0:gx0 + gate.shape[1]]
    sub[gate > 0] = gate[gate > 0]

    img = to_rgba(sheet).convert("RGB")
    img.save(REV / "building_c_full_v02_1x.png")
    img.resize((W * 4, H * 4), Image.NEAREST).save(REV / "building_c_full_v02_4x.png", optimize=True)
    for name, key, half in (("door", "A main entrance", 110), ("west", "C west end", 90)):
        g = men[key]
        cx, cy = int(g[0]) - X0, int(g[1]) - Y0
        c = img.crop((cx - half, cy - int(half * 1.2), cx + half, cy + int(half * 0.8)))
        c.resize((c.width * 4, c.height * 4), Image.NEAREST).save(REV / f"building_c_{name}_v02_4x.png")
    print("sheet", (W, H), "mannequins", {k: [round(float(v[0])), round(float(v[1]))] for k, v in men.items()})


if __name__ == "__main__":
    main()
