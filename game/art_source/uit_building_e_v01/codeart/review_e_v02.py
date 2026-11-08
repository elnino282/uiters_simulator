"""Review sheet for Tòa E v02, drawn the way Godot will draw it (PD-025): decals and base first (z < 0, by z then y),
then every z = 0 node sorted by its ground y: the upper strips/rows/columns/spiral, the props, the reused prop scenes
and the generated campus trees around E (World/Trees). 16x24 mannequins test the sort: A at the stair foot, B in front
of the long face between the columns, C beside the south-east face, D behind the building.
Run from this folder after building_e_v02.py and surroundings_e_v02.py:  python review_e_v02.py
"""
import json, re
from pathlib import Path
import numpy as np
from PIL import Image

import building_e_v01 as V1
from building_kit.upl_pixel import P, ROOT, to_rgba, from_rgba, hash01        # noqa: E402

HERE = Path(__file__).resolve().parent
OUT, REV = HERE.parent / "export_draft", HERE.parent / "review"
MANNEQUIN = ROOT / "game/assets/campus/gate_demo/uit_scale_test_16x24.png"
CAMPUS = ROOT / "game/scenes/campus/CampusPixelArt.tscn"


def load(path):
    return from_rgba(Image.open(path))


def scene_sprite(res_path):
    text = (ROOT / "game" / res_path.replace("res://", "")).read_text(encoding="utf-8")
    tex = re.search(r'path="(res://[^"]+\.png)"', text).group(1)
    off = re.search(r"offset = Vector2\((-?[\d.]+), (-?[\d.]+)\)", text)
    return load(ROOT / "game" / tex.replace("res://", "")), (int(float(off.group(1))), int(float(off.group(2))))


def campus_trees(box):
    """Generated World/Trees instances inside box (x0, y0, x1, y1): (scene res path, position)."""
    txt = CAMPUS.read_text(encoding="utf-8")
    res = {i: p for p, i in re.findall(r'\[ext_resource [^\]]*path="([^"]+)" id="([^"]+)"\]', txt)}
    out = []
    for m in re.finditer(r'\[node name="[^"]+" parent="World/Trees"[^\]]*instance=ExtResource\("([^"]+)"\)\]\n'
                         r'position = Vector2\(([-\d.]+), ([-\d.]+)\)', txt):
        x, y = float(m.group(2)), float(m.group(3))
        if box[0] < x < box[2] and box[1] < y < box[3]:
            out.append((res[m.group(1)], (int(x), int(y))))
    return out


def main():
    bmeta = json.loads((OUT / "uit_building_e_v02.atlas.json").read_text(encoding="utf-8"))
    pmeta = json.loads((OUT / "uit_building_e_props_v02.atlas.json").read_text(encoding="utf-8"))
    place = json.loads((OUT / "uit_building_e_surroundings_v02.json").read_text(encoding="utf-8"))
    batlas, patlas = load(OUT / bmeta["texture"]), load(OUT / pmeta["texture"])
    man = load(MANNEQUIN)
    items = []                                                        # (z, sort_y, order, array, top-left game px)

    def reg(atlas, r):
        x, y, w, h = r
        return atlas[y:y + h, x:x + w]

    for n, r in bmeta["regions"].items():
        node = r["node_pos_game_px"]
        items.append((r["z_index"], node[1], len(items), reg(batlas, r["region"]),
                      (node[0] + r["offset"][0], node[1] + r["offset"][1])))
    for d in place["decals"] + place["props"]:
        node = d["node_pos_game_px"]
        items.append((d["z_index"], node[1], len(items), reg(patlas, pmeta["regions"][d["region"]]["region"]),
                      (node[0] + d["offset"][0], node[1] + d["offset"][1])))
    for r in place["reused"]:
        arr, off = scene_sprite(r["scene"])
        node = r["node_pos_game_px"]
        items.append((0, node[1], len(items), arr, (node[0] + off[0], node[1] + off[1])))
    for scene, pos in campus_trees((-330, -1500, 360, -960)):
        arr, off = scene_sprite(scene)
        items.append((0, pos[1], len(items), arr, (pos[0] + off[0], pos[1] + off[1])))
    tw = np.array(V1.poly("tower"))
    u_max, v_min = float((tw @ V1.EU).max()), float((tw @ V1.NV).min())
    mid_u = float((tw @ V1.EU).mean())
    men = {
        "A stair foot": V1.STAIR_TOP + V1.NV * 34,
        "B long face": V1.EU * (mid_u + 40) + V1.NV * (V1._VFRONT + 10),
        "C south-east face": V1.EU * (u_max + 8) + V1.NV * (v_min + 50),
        "D behind": V1.EU * (mid_u - 20) + V1.NV * (v_min - 12),
    }
    for g in men.values():
        items.append((0, int(round(g[1])), len(items), man, (int(round(g[0])) - 8, int(round(g[1])) - 23)))

    bx = np.array([(t[0], t[1], t[0] + a.shape[1], t[1] + a.shape[0]) for _, _, _, a, t in items])
    X0, Y0 = int(bx[:, 0].min()) - 16, int(bx[:, 1].min()) - 16
    W, H = int(bx[:, 2].max()) - X0 + 16, int(bx[:, 3].max()) - Y0 + 16
    yy, xx = np.mgrid[0:H, 0:W]
    n = hash01(xx, yy, 3)
    sheet = np.where(n < 0.06, P["veg3"], np.where(n > 0.95, P["veg1"], P["veg2"])).astype(np.uint8)
    for z, sy, o, arr, (tx, ty) in sorted(items, key=lambda t: (t[0], t[1], t[2])):
        x, y = tx - X0, ty - Y0
        h, w = arr.shape
        dst = sheet[y:y + h, x:x + w]
        dst[arr > 0] = arr[arr > 0]
    img = to_rgba(sheet).convert("RGB")
    img.save(REV / "building_e_full_v02_1x.png")
    img.resize((W * 4, H * 4), Image.NEAREST).save(REV / "building_e_full_v02_4x.png", optimize=True)
    for name, g, half in (("door", V1.STAIR_TOP, 110), ("southeast", V1.EU * (u_max + 8) + V1.NV * (v_min + 50), 80)):
        cx, cy = int(g[0]) - X0, int(g[1]) - Y0
        c = img.crop((cx - half, cy - int(half * 1.2), cx + half, cy + int(half * 0.8)))
        c.resize((c.width * 4, c.height * 4), Image.NEAREST).save(REV / f"building_e_{name}_v02_4x.png")
    print("sheet", (W, H), "mannequins", {k: [round(float(v[0])), round(float(v[1]))] for k, v in men.items()})


if __name__ == "__main__":
    main()
