"""Measure Café Vối from ref_cafe_voi_{faces,context}.json (written by build_cafe_voi_proj.py) -> cafe_voi_geometry_v01.json.

Café Vối (building_03) in its own axes in the game frame: u along the long axis (towards the north-east end), w out of
the front long face (towards the road, south-east; the camera sees this face and the south-west end). The model sits
on a terrace 12.9 px above its lowest point; the game ground is flat, so every height here is measured from that
terrace (TERRACE_Z), the level of the front strip, the door sill and the brick planters' base.
Run:  python measure_cafe_voi.py      (plain Python + numpy; no Blender needed)
"""
import json, math
from pathlib import Path
import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
FRAME = json.loads((HERE / "render_frame_v01.json").read_text(encoding="utf-8"))
ROT = math.radians(-136.33982379904756)
Z_MODEL = -0.05025 * 256                       # lowest point of building_03 (worldBounds min y)
TERRACE_Z = 12.9                               # front strip, floor and door sill above Z_MODEL


def conv(x, z):
    c, s = math.cos(ROT), math.sin(ROT)
    px, pz = (x + 7.53) * 256, (z + 0.41) * 256
    return np.array([px * c - pz * s, px * s + pz * c])


def game_dir(dx, dz):
    c, s = math.cos(ROT), math.sin(ROT)
    return np.array([dx * c - dz * s, dx * s + dz * c])


LAY = json.loads((ROOT / "game/data/campus_3d/campus_layout.json").read_text(encoding="utf-8"))
REC = next(x for x in LAY["records"] if x["id"] == "building_03")
TH = REC["transform"]["rotationY"]
EU = game_dir(math.cos(TH), -math.sin(TH)); EU /= np.linalg.norm(EU)
NV = np.array([-EU[1], EU[0]])
if NV[1] < 0:
    NV = -NV


def load(name):
    out = []
    for f in json.loads((HERE / name).read_text(encoding="utf-8"))["faces"]:
        V = np.array([(v[0] * 256, -v[1] * 256, v[2] * 256 - Z_MODEL - TERRACE_Z) for v in f["v"]])
        n = f.get("n", [0, 0, 1])
        out.append(dict(m=f["m"], n=np.array([n[0], -n[1], n[2]]), u=V[:, :2] @ EU, w=V[:, :2] @ NV, z=V[:, 2]))
    return out


def r1(a):
    return round(float(a), 1)


def runs(items, gap=1.5):
    out = []
    for a, b in sorted(items):
        if out and a - out[-1][1] <= gap:
            out[-1][1] = max(out[-1][1], b)
        else:
            out.append([a, b])
    return [[r1(a), r1(b)] for a, b in out]


def main():
    FG, CX = load("ref_cafe_voi_faces.json"), load("ref_cafe_voi_context.json")
    roof = [f for f in FG if f["m"] == "UIT_Wall_Azure_PBR" and f["n"][2] > 0.7]
    main_roof = [f for f in roof if f["z"].max() > 60 - TERRACE_Z]
    ridge_z = max(f["z"].max() for f in main_roof)
    ridge_w = float(np.median([w for f in main_roof for w, z in zip(f["w"], f["z"]) if z > ridge_z - 0.2]))
    eave_z = min(f["z"].min() for f in main_roof)
    walls = [f for f in FG if abs(f["n"][2]) < 0.3 and "SupportBlue" in f["m"]]
    front_w = max(f["w"].max() for f in walls if f["n"][:2] @ NV > 0.9)
    main_u = [r1(min(f["u"].min() for f in main_roof) + 7), r1(max(f["u"].max() for f in main_roof) - 7)]
    windows = runs([(f["u"].min(), f["u"].max()) for f in FG if f["m"] == "UIT_WindowGlass_Reflective_Web"])
    win_z = [r1(min(f["z"].min() for f in FG if f["m"] == "UIT_WindowGlass_Reflective_Web")),
             r1(max(f["z"].max() for f in FG if f["m"] == "UIT_WindowGlass_Reflective_Web"))]
    door = [f for f in FG if f["m"] == "UIT_Road_Enhanced_Main" and abs(f["n"][2]) < 0.3]
    planters = [f for f in CX if f["m"].startswith("B03_Apricot")]
    main_u0 = min(f["u"].min() for f in main_roof) + 7
    main_u1 = max(f["u"].max() for f in main_roof) - 7
    west = [f for f in roof if f["u"].max() <= main_u0 + 1.0 and f["z"].max() < 40]
    lean = [f for f in roof if f["z"].max() < 60 - TERRACE_Z and f["u"].max() > main_u0 + 1.0 and f["u"].min() < main_u1 - 1.0]
    annex = {"u": [r1(min(f["u"].min() for f in lean)), r1(max(f["u"].max() for f in lean))],
             "w": [r1(min(f["w"].min() for f in lean)), r1(max(f["w"].max() for f in lean))],
             "roof_z": [r1(min(f["z"].min() for f in lean)), r1(max(f["z"].max() for f in lean))]}
    ne = [f for f in CX if f["m"] == "UIT_Wall_Azure_PBR"]
    fp = np.array([conv(x, z) for x, z in REC["footprint"]["polygons"][0]["outer"]])
    trees = []                                  # canopy clusters (>= 10 cells) within 120 px of the footprint
    cells = np.array(json.loads((HERE / "ref_cafe_voi_trees.json").read_text(encoding="utf-8"))["cells"], float)
    left = cells.copy()
    while len(left):
        top = left[np.argmax(left[:, 2])]
        near = np.hypot(left[:, 0] - top[0], left[:, 1] - top[1]) < 28
        g = left[near]
        if near.sum() < 10 or float(np.min(np.hypot(fp[:, 0] - top[0], fp[:, 1] - top[1]))) > 120:
            left = left[~near]
            continue
        trees.append({"game_px": [r1(g[:, 0].mean()), r1(g[:, 1].mean())], "top_z_px": r1(g[:, 2].max() - TERRACE_Z),
                      "cells": int(near.sum())})
        left = left[~near]
    fp = np.array([conv(x, z) for x, z in REC["footprint"]["polygons"][0]["outer"]])
    geo = {
        "asset": "cafe_voi_geometry_v01",
        "source": "ref_cafe_voi_faces.json / ref_cafe_voi_context.json / ref_cafe_voi_trees.json from NewMap.glb "
                  "(sha256 adf68211...), building_03, build_cafe_voi_proj.py",
        "frame": "game px of gate_demo_conversion; z = px above the café's terrace (model y -0.05025 + 12.9 px)",
        "axes": {"long_axis_u": [round(float(EU[0]), 5), round(float(EU[1]), 5)],
                 "front_normal_w": [round(float(NV[0]), 5), round(float(NV[1]), 5)],
                 "note": "game point = u * long_axis_u + w * front_normal_w. Visible from the game camera: the front "
                         "long face (largest w, south-east) and the south-west end (smallest u)."},
        "terrace_z_above_model_px": TERRACE_Z,
        "main_hall": {"u": main_u, "w": [r1(front_w - 64.0), r1(front_w)], "eave_z": r1(eave_z),
                      "ridge_z": r1(ridge_z), "ridge_w": r1(ridge_w), "eave_overhang_px": 13.0,
                      "gable_overhang_px": 7.0,
                      "note": "gable roof along u, eaves 13 px beyond the front and back walls, 7 px beyond the ends"},
        "back_annex": dict(annex, note="lean-to rooms behind the hall (hidden from the camera); a lower flat patch at "
                                       "u 1270-1328"),
        "west_lean_to": {"u": [r1(min(f["u"].min() for f in west)), r1(max(f["u"].max() for f in west))],
                         "w": [r1(min(f["w"].min() for f in west)), r1(max(f["w"].max() for f in west))],
                         "roof_z": [r1(min(f["z"].min() for f in west)), r1(max(f["z"].max() for f in west))]},
        "ne_end_canopy": {"u": [r1(min(f["u"].min() for f in ne)), r1(max(f["u"].max() for f in ne))],
                          "w": [r1(min(f["w"].min() for f in ne)), r1(max(f["w"].max() for f in ne))],
                          "z": [r1(min(f["z"].min() for f in ne)), r1(max(f["z"].max() for f in ne))],
                          "note": "small roof on the north-east end: the landing of the outdoor stair (owner, 2026-11-09)"},
        "front_face": {"w": r1(front_w), "windows_u": windows, "windows_z": win_z,
                       "door_u": [r1(min(f["u"].min() for f in door)), r1(max(f["u"].max() for f in door))],
                       "door_z": [0.0, r1(max(f["z"].max() for f in door))]},
        "planters": {"u": [r1(min(f["u"].min() for f in planters)), r1(max(f["u"].max() for f in planters))],
                     "w": [r1(min(f["w"].min() for f in planters)), r1(max(f["w"].max() for f in planters))],
                     "z": [0.0, r1(max(f["z"].max() for f in planters))],
                     "segments_u": runs([(f["u"].min(), f["u"].max()) for f in planters if f["n"][2] > 0.7], gap=0.5),
                     "note": "brick-red planter boxes along the front strip's outer edge (photo: red brick planters)"},
        "trees": trees,
        "footprint_layout_bbox_px": [r1(fp[:, 0].min()), r1(fp[:, 1].min()), r1(fp[:, 0].max()), r1(fp[:, 1].max())],
        "pivot_px": [round(float((fp[:, 0].min() + fp[:, 0].max()) / 2)), round(float(fp[:, 1].max()))],
        "pivot_rule": "x = footprint bbox centre, y = footprint point nearest the camera (same rule as building_sprites.json)",
        "render_frame_px": FRAME["canvas_px"],
    }
    (HERE / "cafe_voi_geometry_v01.json").write_text(json.dumps(geo, indent=2, ensure_ascii=False), encoding="utf-8")
    print(json.dumps({k: geo[k] for k in ("main_hall", "back_annex", "west_lean_to", "ne_end_canopy", "front_face",
                                         "planters", "pivot_px", "footprint_layout_bbox_px")}, ensure_ascii=False))
    print("trees", [(t["game_px"], t["top_z_px"], t["cells"]) for t in geo["trees"]])


if __name__ == "__main__":
    main()
