"""Measure Tòa D from ref_toad_faces.json / ref_toad_links.json (written by build_d_proj.py) -> building_d_geometry_v01.json.

Tòa D is one rectangular storey rotated 24.9 deg against Tòa C. Everything is measured in D's own axes in the game frame:
  u = along D's long axis (model +x of building_01, up-left on screen), w = out of D's front long face (towards the camera).
Heights in px above D's ground (model y -0.05007). Measured: the wall box, the eave ledge and fascia, the model's flat
roof and parapet (the owner chose a pitched roof after the real photo, 2026-11-08, so only the heights are used), the
openings of the front face, the model's porch at the far short end (recorded, not drawn: the owner put a two-post porch
in front of the front door after the photo) and the raised things around D (links).
Run:  python measure_d.py      (plain Python + numpy; no Blender needed)
"""
import json, math
from collections import defaultdict
from pathlib import Path
import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
FRAME = json.loads((HERE / "render_frame_v01.json").read_text(encoding="utf-8"))
ROT = math.radians(-136.33982379904756)
Z0 = -0.05007 * 256


def game_dir(dx, dz):
    c, s = math.cos(ROT), math.sin(ROT)
    return np.array([dx * c - dz * s, dx * s + dz * c])


LAY = json.loads((ROOT / "game/data/campus_3d/campus_layout.json").read_text(encoding="utf-8"))
REC = next(x for x in LAY["records"] if x["id"] == "building_01")
TH = REC["transform"]["rotationY"]
EU = game_dir(math.cos(TH), -math.sin(TH)); EU /= np.linalg.norm(EU)
NV = np.array([-EU[1], EU[0]])
if NV[1] < 0:
    NV = -NV                                            # the front face looks towards the camera (+game y)


def load(name):
    out = []
    for f in json.loads((HERE / name).read_text(encoding="utf-8"))["faces"]:
        V = np.array([(v[0] * 256, -v[1] * 256, v[2] * 256 - Z0) for v in f["v"]])
        n = f.get("n", [0, 0, 0])
        out.append(dict(m=f["m"], n=np.array([n[0], -n[1], n[2]]), u=V[:, :2] @ EU, w=V[:, :2] @ NV, z=V[:, 2],
                        a=f.get("a", 0) * 65536))
    return out


FG = load("ref_toad_faces.json")
LK = load("ref_toad_links.json")


def rng(fs, key):
    a = np.concatenate([f[key] for f in fs])
    return [round(float(a.min()), 1), round(float(a.max()), 1)]


def main():
    roof = [f for f in FG if "Roof_Metal" in f["m"] and f["n"][2] > 0.7 and f["z"].mean() > 35]
    box = {"u": rng(roof, "u"), "w": rng(roof, "w")}
    walls = [f for f in FG if abs(f["n"][2]) < 0.3 and "SupportBlue" in f["m"]]
    eave = [f for f in FG + LK if "Roof_Metal" in f["m"] and f["n"][2] > 0.7 and 25 < f["z"].mean() < 31]
    fascia = [f for f in FG + LK if "MainBlue" in f["m"] and abs(f["n"][2]) < 0.3]
    front = []
    for f in FG:
        if abs(f["n"][2]) < 0.3 and f["n"][:2] @ NV > 0.9 and "Glass" in f["m"]:
            front.append((round(float(f["u"].min()), 1), round(float(f["u"].max()), 1), round(float(f["z"].min()), 1),
                          round(float(f["z"].max()), 1)))
    front = sorted(set(front))
    doors = [o for o in front if o[2] < 1]
    windows = [o for o in front if o[2] >= 1]

    def merge(items):
        out = []
        for a, b, z0, z1 in items:
            if out and a - out[-1][1] < 2 and abs(out[-1][2] - z0) < 1:
                out[-1] = (out[-1][0], b, z0, z1)
            else:
                out.append((a, b, z0, z1))
        return [{"u": [a, b], "z": [z0, z1]} for a, b, z0, z1 in out]

    porch = [f for f in LK if box["u"][1] + 1 < f["u"].mean() < box["u"][1] + 40 and f["z"].max() < 31
             and "Nails" not in f["m"]]
    others = defaultdict(list)
    for f in LK:
        if box["u"][0] - 8 <= f["u"].mean() <= box["u"][1] + 32 and box["w"][0] - 8 <= f["w"].mean() <= box["w"][1] + 8:
            continue                                         # D's own eave, fascia and model porch
        others[(f["m"], round(f["u"].mean() / 30), round(f["w"].mean() / 30))].append(f)
    links = [{"material": k[0], "u": rng(fs, "u"), "w": rng(fs, "w"), "z": rng(fs, "z")} for k, fs in others.items()]

    c, s = math.cos(ROT), math.sin(ROT)
    conv = lambda x, z: (((x + 7.53) * 256) * c - ((z + 0.41) * 256) * s, ((x + 7.53) * 256) * s + ((z + 0.41) * 256) * c)
    fp = [conv(x, z) for x, z in REC["footprint"]["polygons"][0]["outer"]]
    fx = [p[0] for p in fp]; fy = [p[1] for p in fp]
    geo = {
        "asset": "building_d_geometry_v01",
        "source": "ref_toad_faces.json and ref_toad_links.json from NewMap.glb (sha256 adf68211...), building_01, build_d_proj.py",
        "frame": "game px of gate_demo_conversion; z = px above Tòa D's ground (model y -0.05007)",
        "axes": {"long_axis_u": [round(float(EU[0]), 5), round(float(EU[1]), 5)],
                 "front_normal_w": [round(float(NV[0]), 5), round(float(NV[1]), 5)],
                 "model_rotation_deg": round(math.degrees(TH), 2),
                 "note": "game point = u * long_axis_u + w * front_normal_w. Visible from the game camera: the front long "
                         "face (largest w) and the short end at the smallest u."},
        "box": dict(box, wall_top_px=round(float(np.median([f["z"].max() for f in walls if f["z"].max() < 31])), 1)
                    if walls else 28.0),
        "eave": {"z_px": round(float(np.median([f["z"].mean() for f in eave])), 1),
                 "overhang_px": round(float(box["w"][0] - min(f["w"].min() for f in eave)), 1)},
        "model_roof": {"flat_z_px": round(float(np.median([f["z"].mean() for f in roof])), 1),
                       "parapet_top_px": round(float(max(f["z"].max() for f in fascia)), 1),
                       "note": "the model has a flat roof behind a blue fascia; the owner chose a pitched (hipped) blue "
                               "roof after the real photo and the 360 'Cổng B' view (2026-11-08): eaves at the wall top, "
                               "ridge at the model's parapet top"},
        "front_face": {"w": box["w"][1], "doors": merge(doors), "windows": merge(windows)},
        "model_porch": {"u": rng(porch, "u") if porch else None, "w": rng(porch, "w") if porch else None,
                        "z": rng(porch, "z") if porch else None,
                        "note": "porch canopy at the far short end in the model; not drawn (owner, 2026-11-08: a two-post "
                                "porch in front of the front door, after the photo)"},
        "links": {"items": links,
                  "note": "raised non-tree structures around D outside its footprint. No canopy or covered walkway "
                          "connects D to Tòa C (the football field lies between them)."},
        "footprint_layout_bbox_px": [round(min(fx), 1), round(min(fy), 1), round(max(fx), 1), round(max(fy), 1)],
        "pivot_px": [round((min(fx) + max(fx)) / 2), round(max(fy))],
        "pivot_rule": "x = footprint bbox centre, y = footprint point nearest the camera (same rule as building_sprites.json)",
        "render_frame_px": FRAME["canvas_px"],
    }
    (HERE / "building_d_geometry_v01.json").write_text(json.dumps(geo, indent=2, ensure_ascii=False), encoding="utf-8")
    print(json.dumps({k: geo[k] for k in ("box", "eave", "model_roof", "front_face", "pivot_px")}))
    print("model porch", geo["model_porch"]["u"], geo["model_porch"]["w"], "links", [(l["material"], l["u"], l["w"], l["z"]) for l in links])


if __name__ == "__main__":
    main()
