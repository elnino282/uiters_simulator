"""Measure Nhà ăn from ref_canteen_faces.json / ref_canteen_links.json (written by build_canteen_proj.py)
-> canteen_geometry_v01.json.

Nhà ăn (building_05) is a two-storey block: a large drum (south-east), a small drum (south-west) joined to it by a
V notch, a straight north-west wall and a rectangular back block (north). A covered walkway (arched roof on posts)
runs along the north-east wall of the large drum and out to the south-east, towards the 360 point "Trước nhà phục vụ
sinh viên". Everything is in game px (gate_demo_conversion frame); z = px above Nhà ăn's ground (model y 0.03471).
Run:  python measure_canteen.py      (plain Python + numpy; no Blender needed)
"""
import json, math
from collections import defaultdict
from pathlib import Path
import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
FRAME = json.loads((HERE / "render_frame_v01.json").read_text(encoding="utf-8"))
ROT = math.radians(-136.33982379904756)
Z0 = 0.03471 * 256
SCENE_24 = (1.398664046259431, 2.7703388545099004)          # tourspots.json dataPosition x, z of scene 24


def conv(x, z):
    c, s = math.cos(ROT), math.sin(ROT)
    px, pz = (x + 7.53) * 256, (z + 0.41) * 256
    return np.array([px * c - pz * s, px * s + pz * c])


def load(name):
    out = []
    for f in json.loads((HERE / name).read_text(encoding="utf-8"))["faces"]:
        V = np.array([(v[0] * 256, -v[1] * 256, v[2] * 256 - Z0) for v in f["v"]])
        n = f.get("n", [0, 0, 0])
        out.append(dict(m=f["m"], n=np.array([n[0], -n[1], n[2]]), V=V, a=f.get("a", 0) * 65536))
    return out


def fit_circle(P):
    A = np.c_[2 * P, np.ones(len(P))]
    b = (P ** 2).sum(1)
    cx, cy, k = np.linalg.lstsq(A, b, rcond=None)[0]
    r = math.sqrt(k + cx * cx + cy * cy)
    return [round(float(cx), 1), round(float(cy), 1)], round(r, 1), round(float(np.abs(np.hypot(*(P - [cx, cy]).T) - r).max()), 1)


def heights(fs, mat, vertical=True):
    c = defaultdict(int)
    for f in fs:
        if f["m"] == mat and (abs(f["n"][2]) < 0.3) == vertical:
            c[(round(float(f["V"][:, 2].min()), 1), round(float(f["V"][:, 2].max()), 1))] += 1
    return [list(k) for k, v in sorted(c.items(), key=lambda t: -t[1]) if v >= 6]


def main():
    lay = json.loads((ROOT / "game/data/campus_3d/campus_layout.json").read_text(encoding="utf-8"))
    rec = next(x for x in lay["records"] if x["id"] == "building_05")
    fp = np.array([conv(x, z) for x, z in rec["footprint"]["polygons"][0]["outer"]])
    FG, LK = load("ref_canteen_faces.json"), load("ref_canteen_links.json")

    # drums: footprint points on the two south arcs
    big = fp[(fp[:, 0] > -1455) & (fp[:, 1] > -2300) & ~((fp[:, 0] < -1440) & (fp[:, 1] > -2110))]
    small = fp[(fp[:, 0] < -1560) & (fp[:, 1] > -2200)]
    walls = sorted({(round(float(f["V"][:, 2].min()), 1), round(float(f["V"][:, 2].max()), 1))
                    for f in FG if abs(f["n"][2]) < 0.3 and "SupportBlue" in f["m"]})

    # covered walkway: the Azure arched roof plus its blue posts (MainBlue, 0..26 px)
    wk = np.concatenate([f["V"] for f in LK if f["m"] == "UIT_Wall_Azure_PBR"
                         and f["V"][:, 0].mean() < -1050 and f["V"][:, 1].mean() < -2150])
    m = wk[:, :2].mean(0)
    ax = np.linalg.svd(wk[:, :2] - m)[2][0]
    if ax[0] < 0:
        ax = -ax                                            # from the building out to the south-east
    nv = np.array([-ax[1], ax[0]])
    pu, pw = (wk[:, :2] - m) @ ax, (wk[:, :2] - m) @ nv
    low = wk[:, 2] < wk[:, 2].min() + 3
    ribs = sorted({round(float(u) / 2) * 2 for u in pu[low]})
    posts = sorted({tuple(np.round(f["V"][:, :2].mean(0)).astype(int).tolist()) for f in FG
                    if f["m"] == "UIT_Wall_MainBlue_PBR" and f["V"][:, 2].max() < 27})
    inner, outer = m + ax * pu.min(), m + ax * pu.max()

    # glass bands: plan segment and height of every glass face (vertical quads)
    glass = []
    for f in FG:
        if f["m"] == "UIT_window_glass" and abs(f["n"][2]) < 0.3:
            V = f["V"]
            i, j = max(((i, j) for i in range(len(V)) for j in range(len(V))),
                       key=lambda ij: float(np.hypot(*(V[ij[0], :2] - V[ij[1], :2]))))
            glass.append([round(float(V[i, 0]), 1), round(float(V[i, 1]), 1), round(float(V[j, 0]), 1),
                          round(float(V[j, 1]), 1), round(float(V[:, 2].min()), 1), round(float(V[:, 2].max()), 1)])
    glass = [list(g) for g in sorted({tuple(g) for g in glass})]

    # what the game camera sees: walls with a +y (towards the camera) normal component
    seen = defaultdict(float)
    for f in FG:
        if abs(f["n"][2]) < 0.3 and f["n"][1] > 0.2:
            seen[f["m"]] += f["a"]

    fx, fy = fp[:, 0], fp[:, 1]
    geo = {
        "asset": "canteen_geometry_v01",
        "source": "ref_canteen_faces.json and ref_canteen_links.json from NewMap.glb (sha256 adf68211...), building_05, "
                  "build_canteen_proj.py",
        "frame": "game px of gate_demo_conversion; z = px above Nhà ăn's ground (model y 0.03471)",
        "footprint_layout_bbox_px": [round(float(fx.min()), 1), round(float(fy.min()), 1), round(float(fx.max()), 1),
                                     round(float(fy.max()), 1)],
        "pivot_px": [round(float((fx.min() + fx.max()) / 2)), round(float(fy.max()))],
        "pivot_rule": "x = footprint bbox centre, y = footprint point nearest the camera (same rule as building_sprites.json)",
        "drums": {"large": dict(zip(("centre", "radius", "max_error"), fit_circle(big))),
                  "small": dict(zip(("centre", "radius", "max_error"), fit_circle(small)))},
        "storeys": {
            "plinth_top_z": 6.5,
            "ground_floor_glass_z": [14, 31], "first_ledge_z": [38, 42.7],
            "upper_floor_glass_z": [49, 65], "second_ledge_z": [73, 77.4],
            "roof_z": 88.3, "parapet_top_z": 91.0,
            "wall_bands_supportblue": [w for w in walls if w[1] - w[0] > 4],
            "white_bands": heights(FG, "UIT_Wall_White_PBR"),
            "glass_bands": heights(FG, "UIT_window_glass"),
            "note": "two storeys, each a glass band between blue spandrels, a white ledge at each floor and a white "
                    "parapet; the real photos show the ledges as white horizontal louvre fins round the drums",
        },
        "covered_walkway": {
            "axis_out": [round(float(ax[0]), 5), round(float(ax[1]), 5)],
            "inner_end_px": [round(float(inner[0]), 1), round(float(inner[1]), 1)],
            "outer_end_px": [round(float(outer[0]), 1), round(float(outer[1]), 1)],
            "length_px": round(float(pu.max() - pu.min()), 1), "width_px": round(float(pw.max() - pw.min()), 1),
            "roof_z": [round(float(wk[:, 2].min()), 1), round(float(wk[:, 2].max()), 1)],
            "rib_u_px": ribs, "posts_px": [list(p) for p in posts],
            "note": "model: a shallow arched roof (edge 25.7 px, crown 29.7 px) on posts; the 360 photo shows round red "
                    "steel arches with white sheets, steps at the outer end down to the brick pavement",
        },
        "glass_segments": {"items": glass, "format": "[x0, y0, x1, y1, z0, z1] game px; one per model glass face"},
        "ground": {"plateau_z": 6.5, "road_z": -8.8,
                   "note": "the lawn and the paved ring round the building lie 6.5 px above the model ground; the roads "
                           "and pavements east and south lie at -8.8 px, so the plateau falls ~15 px (~1.4 m) to them "
                           "(the 360 photo: a turf-block slope, and steps at the walkway's outer end). The game ground "
                           "is flat: all of it is drawn as a ground decal."},
        "camera_visible_wall_area_px2": {k: round(v) for k, v in seen.items()},
        "scene_24_px": [round(float(v)) for v in conv(*SCENE_24)],
        "render_frame_px": FRAME["canvas_px"],
    }
    (HERE / "canteen_geometry_v01.json").write_text(json.dumps(geo, indent=2, ensure_ascii=False), encoding="utf-8")
    print(json.dumps({k: geo[k] for k in ("footprint_layout_bbox_px", "pivot_px", "drums", "covered_walkway",
                                         "scene_24_px")}, ensure_ascii=False))


if __name__ == "__main__":
    main()
