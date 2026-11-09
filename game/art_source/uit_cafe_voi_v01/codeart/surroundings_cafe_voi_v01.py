"""Café Vối v01 surroundings: the ground decal (apron) and the placement layout.

The game ground is flat. The model's ground round the café (../blender/ref_cafe_voi_context.json) is drawn as one decal
under the building (z -3), within 50 px of the footprint: the front strip and the paths at terrace level (light grey
tiles), the pavements lower down (grey pavers) and a step line where the strip meets the pavement. Lawn and roads are
left transparent (the campus tiles show through). Nothing is added under the north-east tarp beyond the model's paving.
The trees in front are the generated campus trees (World/Trees), so no tree scene is placed here.
Outputs: ../export_draft/uit_cafe_voi_apron_v01.png, uit_cafe_voi_surroundings_v01.json.
Run from this folder after building_cafe_voi_v01.py and ../blender/build_cafe_voi_proj.py:  python surroundings_cafe_voi_v01.py
"""
import json, math
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

import building_cafe_voi_v01 as B
from building_kit.upl_pixel import P, save                              # noqa: E402
from building_kit.solids import edge_distance, inside                   # noqa: E402
from building_kit import terrace                                        # noqa: E402

HERE = Path(__file__).resolve().parent
OUT = HERE.parent / "export_draft"
CTX = HERE.parent / "blender" / "ref_cafe_voi_context.json"
Z_MODEL = -0.05025 * 256
REACH = 50.0
CLASSES = ["none", "strip", "pavement", "lawn"]


def label_image(x0, y0, w, h):
    faces = []
    for f in json.loads(CTX.read_text(encoding="utf-8"))["faces"]:
        if f["n"][2] < 0.7:
            continue
        z = float(np.mean([v[2] for v in f["v"]])) * 256 - Z_MODEL - B.G["terrace_z_above_model_px"]
        if f["m"] == "UIT_Wall_White_PBR":
            c = "strip" if z > -2.0 else "pavement"
        elif f["m"].startswith("UIT_Grass"):
            c = "lawn"
        else:
            continue
        faces.append((z, CLASSES.index(c), [(v[0] * 256 - x0, -v[1] * 256 - y0) for v in f["v"]]))
    im = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(im)
    for z, c, pts in sorted(faces, key=lambda t: t[0]):
        d.polygon([(x - 0.5, y - 0.5) for x, y in pts], fill=c)
    return np.array(im)


def main():
    fp = B.footprint_game()
    outer = B.rect(B.U0 - 20, B.U1 + B.TARP["depth"] + 10, B.AN["w"][0] - 10, B.PL["w"][1] + 20)
    pts = np.array(outer)
    x0, y0 = math.floor(pts[:, 0].min() - REACH), math.floor(pts[:, 1].min() - REACH)
    w, h = math.ceil(pts[:, 0].max() + REACH) - x0, math.ceil(pts[:, 1].max() + REACH) - y0
    lab = label_image(x0, y0, w, h)
    yy, xx = np.mgrid[0:h, 0:w]
    gx, gy = xx + x0 + 0.5, yy + y0 + 0.5
    near = edge_distance(gx, gy, fp) < REACH
    lab[~near] = 0
    # the front strip (wall to planters, both ends to the planters' ends) lies inside the layout footprint
    strip = inside(gx, gy, B.rect(B.PL["u"][0], B.PL["u"][1], B.W1, B.PL["w"][0]))
    lab[strip] = CLASSES.index("strip")
    for poly in (B.HALL, B.ANNEX, B.WEST):
        lab[inside(gx, gy, poly)] = 0
    M = lambda *n: np.isin(lab, [CLASSES.index(k) for k in n])
    u = gx * B.EU[0] + gy * B.EU[1]
    v = gx * B.NV[0] + gy * B.NV[1]
    a = np.zeros((h, w), np.uint8)
    terrace.paint_pavers(a, M("strip"), u, v, 6, "n4", "n3", seed=51, speckle="n3")
    terrace.paint_pavers(a, M("pavement"), u, v, 8, "n3", "n2", stagger=True, seed=52, speckle="n4")
    solid = (lab > 0) & ~M("lawn")
    diff = np.zeros(lab.shape, bool)
    diff[1:] |= (lab[1:] != lab[:-1]) & solid[1:] & solid[:-1]
    diff[:, 1:] |= (lab[:, 1:] != lab[:, :-1]) & solid[:, 1:] & solid[:, :-1]
    a[diff & (a > 0)] = P["n1"]                                     # step line where the strip meets the pavement
    a[M("lawn")] = 0
    ys, xs = np.nonzero(a)
    crop = a[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    tl = [int(x0 + xs.min()), int(y0 + ys.min())]
    size = save(crop, OUT / "uit_cafe_voi_apron_v01.png")
    lm = {x["id"]: x for x in json.loads((OUT / "uit_cafe_voi_landmarks_v01.json").read_text(encoding="utf-8"))["landmarks"]}
    ip = lambda p: [int(round(p[0])), int(round(p[1]))]
    place = {"asset": "uit_cafe_voi_surroundings_v01", "frame": "game px",
             "decals": [{"name": "Apron", "texture": "uit_cafe_voi_apron_v01.png", "node_pos_game_px": tl, "z_index": -3}],
             "reused": [],
             "locations": {"loc_cafe_voi": ip(lm["visited_trigger"]["game_px"])},
             "interactables": {
                 "counter_cafe_voi": {"game_px": ip(lm["counter"]["game_px"]), "dialogue_id": "cafe_voi_counter_preparing",
                                      "prompt": "Gọi món", "lines": ["Đang chuẩn bị"]},
                 "board_cafe_voi": {"game_px": ip(lm["info_board"]["game_px"]), "dialogue_id": "cafe_voi_board",
                                    "prompt": "Đọc bảng",
                                    "lines": ["Không gian thư giãn, gặp gỡ và nghỉ ngơi quen thuộc của sinh viên UIT.",
                                              "Có phục vụ nhiều loại đồ ăn nhẹ và thức uống dành cho sinh viên.",
                                              "Không gian có chỗ ngồi thoáng mát, phù hợp để nghỉ ngơi, trò chuyện hoặc "
                                              "ngồi học giữa các buổi."],
                                    "source": "public text of cs.uitmap.site (source-data.ts, building_03)"}},
             "trees": "generated campus trees (World/Trees in CampusPixelArt.tscn) stand in front; none added"}
    (OUT / "uit_cafe_voi_surroundings_v01.json").write_text(json.dumps(place, indent=2, ensure_ascii=False), encoding="utf-8")
    print("apron", size, "at", tl, "locations", place["locations"])


if __name__ == "__main__":
    main()
