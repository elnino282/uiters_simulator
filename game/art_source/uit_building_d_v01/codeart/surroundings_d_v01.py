"""Surroundings of Tòa D (v01): a paved apron (strip along the front long face, the porch forecourt) and reused campus
props. No new prop sprites. The campus already has generated trees round D (World/Trees), so none are added.
Photo images/locations/toad/1.webp and the 360 view 'Cổng B': a paved yard in front, low shrubs along the wall, a large
banner board beside the building (recorded in the landmarks, not drawn). Every position is an estimate.
Run after building_d_v01.py:  python surroundings_d_v01.py
"""
import json, math, sys
from pathlib import Path
import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
SRC = HERE.parent
sys.path.insert(0, str(SRC.parent / "_building_kit" / "codeart"))
from building_kit.upl_pixel import P, ROOT, save, from_rgba             # noqa: E402
from building_kit import terrace                                        # noqa: E402
import building_d_v01 as D                                              # noqa: E402

OUT = SRC / "export_draft"
PIV = D.PIVOT
EU, NV = D.EU, D.NV
STRIP = 14.0                                       # paved strip in front of the long face
YARD = 40.0                                        # porch forecourt depth


def apron():
    zones = [(D.U0, D.U1, D.W1, D.W1 + STRIP),
             (D.DOOR_U - D.PORCH_HALF - 14, D.DOOR_U + D.PORCH_HALF + 14, D.W1, D.W1 + YARD),
             (D.U0 - STRIP, D.U0, D.W0, D.W1 + STRIP)]                 # the visible short end
    corners = np.array([D.uw(u, w) for u0, u1, w0, w1 in zones for u in (u0, u1) for w in (w0, w1)])
    x0, y0 = math.floor(corners[:, 0].min()) - 2, math.floor(corners[:, 1].min()) - 2
    W, H = math.ceil(corners[:, 0].max()) - x0 + 3, math.ceil(corners[:, 1].max()) - y0 + 3
    yy, xx = np.mgrid[0:H, 0:W]
    gx, gy = xx + x0 + 0.5, yy + y0 + 0.5
    u, w = gx * EU[0] + gy * EU[1], gx * NV[0] + gy * NV[1]
    pav = np.zeros((H, W), bool); inner = np.zeros((H, W), bool)
    for u0, u1, w0, w1 in zones:
        pav |= (u >= u0) & (u <= u1) & (w >= w0) & (w <= w1)
        inner |= (u >= u0 + 1.5) & (u <= u1 - 1.5) & (w >= w0) & (w <= w1 - 1.5)
    a = np.zeros((H, W), np.uint8)
    terrace.paint_pavers(a, pav, u, w, 8, "n3", "n2", seed=5, speckle="n4")
    step = pav & (np.abs(u - D.DOOR_U) <= D.PORCH_HALF) & (w > D.W1 + D.PORCH_DEPTH - 1) & (w < D.W1 + D.PORCH_DEPTH + 3)
    a[step] = P["n4"]                                                    # porch step edge
    a[pav & ~inner] = P["n1"]
    return a, (x0, y0)


def main():
    sizes, layout = {}, []

    def put(name, tl, ground, reuse=None, note=""):
        layout.append({"sprite": name, "reuse": reuse,
                       "top_left_pivot_px": [round(float(tl[0]) - PIV[0], 1), round(float(tl[1]) - PIV[1], 1)],
                       "ground_pivot_px": [round(float(ground[0]) - PIV[0], 1), round(float(ground[1]) - PIV[1], 1)],
                       "ground_height_px": 0.0, "verified": False, "note": note})

    arr, tl = apron()
    sizes["uit_building_d_apron_v01"] = save(arr, OUT / "uit_building_d_apron_v01.png")
    put("uit_building_d_apron_v01", tl, tl, note="Ground decal: paved strip along the front face and the visible end, "
        "porch forecourt with its step edge. Widths are game choices.")
    REUSE = {"lamp": "game/assets/campus/gate_demo/uit_street_lamp_v01.png",
             "bench": "game/assets/campus/street/uit_bench_v01.png",
             "bin": "game/assets/campus/gate_demo/uit_bin_v01.png",
             "board": "game/assets/campus/street/uit_notice_board_v01.png",
             "shrub_bed": "game/assets/campus/gate_demo/uit_shrub_bed_v01.png"}
    shapes = {k: from_rgba(Image.open(ROOT / v)).shape for k, v in REUSE.items()}

    def reuse(key, u, w, note):
        g = D.uw(u, w)
        h, wd = shapes[key]
        ground = (round(g[0], 1), round(g[1], 1))
        put(Path(REUSE[key]).stem, (ground[0] - wd // 2, ground[1] - h + 1), ground, reuse=REUSE[key], note=note)

    lm = {x["id"]: x for x in json.loads((OUT / "uit_building_d_landmarks_v01.json").read_text(encoding="utf-8"))["landmarks"]}
    for u in (D.WINDOWS[0]["u"][0] - 6, D.WINDOWS[2]["u"][1] + 10):
        reuse("shrub_bed", u, D.W1 + STRIP + 4, "Low shrubs along the front wall (photo).")
    reuse("bench", D.DOOR_U + D.PORCH_HALF + 52, D.W1 + 26, "Bench on the paved strip; position unverified.")
    reuse("bin", D.DOOR_U - D.PORCH_HALF - 10, D.W1 + 26, "Bin beside the porch; position unverified.")
    reuse("lamp", D.U0 - 10, D.W1 + 30, "Lamp at the corner of the yard; position unverified.")
    b = lm["info_board"]["game_px"]
    reuse("board", float(np.array(b) @ EU), float(np.array(b) @ NV), "Info board marker from the landmarks JSON.")
    (OUT / "uit_building_d_surroundings_v01.json").write_text(json.dumps({
        "asset": "uit_building_d_surroundings_v01", "origin": "Tòa D pivot (game px)", "pivot_game_px": PIV,
        "draw_order": "apron, building base, props/players sorted by ground y, building upper before the props in front",
        "not_drawn": ["banner board beside the building (photo; model posts behind the far end)",
                      "trees: generated campus layer World/Trees"],
        "placements": layout}, indent=2, ensure_ascii=False), encoding="utf-8")
    print("sizes", sizes, "placements", len(layout))


if __name__ == "__main__":
    main()
