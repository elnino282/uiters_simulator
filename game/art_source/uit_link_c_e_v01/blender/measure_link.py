"""Measure the C-E link from ref_link_faces.json (written by build_link_proj.py) -> link_c_e_geometry_v01.json and
link_c_e_plan_v01.png.

Works in Tòa C's facade axes (u along C's long axis, v out of C's north face towards Tòa E; game point =
u * long_axis_u + v * front_normal_v), heights in px above Tòa C's ground (model y -0.05025), like measure_c.py.
- The ground plan is a label raster in (u, v) at 1 px (link_c_e_plan_v01.png, palette-index PNG): every pixel gets the
  class of the top-most up-facing ground face below 36 px (walkway, lawn, path, plaza, steps, curb, planter bed...).
  The game ground is flat, so the codeart draws these as a decal at z 0 (owner, 2026-11-08: steps on the ground).
- Raised parts that stand on the flat ground: the canopy (roof slab, posts), low planter boxes, the planter bed on top
  of the retaining wall, the plaza planters and the five umbrellas.
Run:  python measure_link.py      (plain Python + numpy + Pillow; no Blender needed)
"""
import json, math
from collections import defaultdict
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
ROT = math.radians(-136.33982379904756)
EU = np.array([math.cos(ROT), math.sin(ROT)])
NV = np.array([math.sin(ROT), -math.cos(ROT)])
Z0 = -0.05025 * 256
U0, V0, W, H = 880, -1250, 660, 570                    # plan raster window in (u, v), 1 px
C_FACE_V = -1224.0                                     # Tòa C north wing face (building_c_geometry_v01.json)

CLASSES = ["none", "walkway", "planter_curb", "planter_soil", "steps", "path", "lawn", "plaza", "curb", "bed",
           "verge"]
CID = {n: i for i, n in enumerate(CLASSES)}


def load():
    out = []
    for f in json.loads((HERE / "ref_link_faces.json").read_text(encoding="utf-8"))["faces"]:
        V = np.array([(v[0] * 256, -v[1] * 256, v[2] * 256 - Z0) for v in f["v"]])
        out.append(dict(m=f["m"], n=np.array(f["n"]), u=V[:, :2] @ EU, v=V[:, :2] @ NV, z=V[:, 2]))
    return out


FG = load()


def classify(m, z, vmean):
    """Ground class of an up-facing face from its material and height (px above C's ground)."""
    if "C08" in m or "E08" in m or m.startswith("Material") or "Azure" in m or "Ruby" in m or "Lemon" in m \
            or "Apricot" in m or "glass" in m.lower():
        return None                                     # tree canopies, trunks, canopy roof, umbrellas, kiosk
    if z < 6.5:
        if 4.0 < z and -1082 < vmean < -1058 and "White" in m:
            return "steps"                              # lowest tread of a flight
        return "walkway" if "White" in m or "Road" in m else "verge"
    if z < 14.5:
        if -1082 < vmean < -1058 and "White" in m:
            return "steps"
        if "Road" in m:
            return "planter_curb"
        if "Grass" in m:
            return "planter_soil" if vmean < -1090 else "verge"
        return "steps" if "White" in m else "verge"
    if z < 19.0:
        return "path"
    if z < 24.5:
        if "Roof_Metal" in m:
            return "plaza"
        if "Grass" in m:
            return "lawn"
        return "path"
    if z < 36:
        return "bed" if "Grass" in m else "curb"
    return None


def plan():
    """Label raster (top-most ground face wins) and the matching height raster."""
    lab = np.zeros((H, W), np.uint8)
    hz = np.zeros((H, W), np.float32)
    faces = [f for f in FG if f["n"][2] > 0.7 and f["z"].mean() < 36]
    faces.sort(key=lambda f: f["z"].mean())
    for f in faces:
        c = classify(f["m"], float(f["z"].mean()), float(f["v"].mean()))
        if c is None:
            continue
        x0, y0 = max(int(f["u"].min() - U0) - 1, 0), max(int(f["v"].min() - V0) - 1, 0)
        x1, y1 = min(int(f["u"].max() - U0) + 2, W), min(int(f["v"].max() - V0) + 2, H)
        if x1 <= x0 or y1 <= y0:
            continue
        im = Image.new("1", (x1 - x0, y1 - y0), 0)
        ImageDraw.Draw(im).polygon([(u - U0 - x0, v - V0 - y0) for u, v in zip(f["u"], f["v"])], fill=1, outline=1)
        m = np.array(im, bool)
        lab[y0:y1, x0:x1][m] = CID[c]
        hz[y0:y1, x0:x1][m] = f["z"].mean()
    # the decal stops at Tòa C's north face (C's own apron is there)
    vv = np.arange(H)[:, None] + V0 + 0.5
    lab[np.broadcast_to(vv < C_FACE_V, lab.shape)] = 0
    return lab, hz


def components(mask):
    lab = np.zeros(mask.shape, np.int32); n = 0
    for y, x in zip(*np.nonzero(mask)):
        if lab[y, x]:
            continue
        n += 1; stack = [(y, x)]; lab[y, x] = n
        while stack:
            cy, cx = stack.pop()
            for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                ny, nx = cy + dy, cx + dx
                if 0 <= ny < mask.shape[0] and 0 <= nx < mask.shape[1] and mask[ny, nx] and not lab[ny, nx]:
                    lab[ny, nx] = n; stack.append((ny, nx))
    return lab, n


def trace(mask):
    """Outer boundary (Moore neighbour tracing) of one component, raster coords."""
    ys, xs = np.nonzero(mask)
    i = np.lexsort((xs, ys))[0]
    start = (int(xs[i]), int(ys[i]))
    dirs = [(1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1), (0, -1), (1, -1)]
    pts = [start]; cur = start; back = 4
    for _ in range(mask.size):
        for k in range(8):
            d = (back + 1 + k) % 8
            nx, ny = cur[0] + dirs[d][0], cur[1] + dirs[d][1]
            if 0 <= ny < mask.shape[0] and 0 <= nx < mask.shape[1] and mask[ny, nx]:
                back = (d + 4) % 8; cur = (nx, ny); break
        else:
            break
        if cur == start:
            break
        pts.append(cur)
    return pts


def rdp(pts, eps):
    if len(pts) < 3:
        return pts
    a, b = np.array(pts[0], float), np.array(pts[-1], float)
    ab = b - a; L = np.hypot(*ab) or 1e-9
    d = [abs(ab[0] * (p[1] - a[1]) - ab[1] * (p[0] - a[0])) / L for p in pts[1:-1]]
    i = int(np.argmax(d)) + 1
    if d[i - 1] > eps:
        return rdp(pts[:i + 1], eps)[:-1] + rdp(pts[i:], eps)
    return [pts[0], pts[-1]]


def polygons(mask, min_area=20, eps=1.0):
    """Simplified outer polygons (u, v) of the components of `mask`."""
    lab, n = components(mask)
    out = []
    for k in range(1, n + 1):
        m = lab == k
        if m.sum() < min_area:
            continue
        pts = trace(m)
        half = len(pts) // 2
        poly = rdp(pts[:half + 1], eps)[:-1] + rdp(pts[half:] + [pts[0]], eps)[:-1]
        out.append({"uv": [[round(x + U0 + 0.5, 1), round(y + V0 + 0.5, 1)] for x, y in poly],
                    "area_px": int(m.sum())})
    return sorted(out, key=lambda p: (p["uv"][0][1], p["uv"][0][0]))


def posts():
    cl = defaultdict(list)
    for f in FG:
        if "MainBlue" in f["m"] and abs(f["n"][2]) < 0.3:
            cl[(round(f["u"].mean() / 6), round(f["v"].mean() / 6))].append(f)
    out = []
    for fs in cl.values():
        P = np.concatenate([np.c_[f["u"], f["v"], f["z"]] for f in fs])
        if not (1030 < P[:, 0].mean() < 1100):
            continue                                    # the canopy's two rows only
        out.append({"uv": [round(float(P[:, 0].mean()), 1), round(float(P[:, 1].mean()), 1)],
                    "z_px": [round(float(P[:, 2].min()), 1), round(float(P[:, 2].max()), 1)]})
    return sorted(out, key=lambda p: (-p["uv"][1], p["uv"][0]))


def canopy():
    fs = [f for f in FG if "Azure" in f["m"] and f["n"][2] > 0.7 and f["z"].mean() < 46 and f["u"].mean() < 1100]
    U = np.concatenate([f["u"] for f in fs]); V = np.concatenate([f["v"] for f in fs]); Z = np.concatenate([f["z"] for f in fs])
    under = [f for f in FG if "White" in f["m"] and f["n"][2] > 0.7 and 38 < f["z"].mean() < 42]
    return {"u": [round(float(U.min()), 1), round(float(U.max()), 1)], "v": [round(float(V.min()), 1), round(float(V.max()), 1)],
            "top_z_px": round(float(Z.max()), 1), "edge_z_px": round(float(Z.min()), 1),
            "underside_z_px": round(float(np.median([f["z"].mean() for f in under])), 1) if under else None,
            "material": "UIT_Wall_Azure_PBR (blue)"}


def umbrellas():
    fs_all = [f for f in FG if any(k in f["m"] for k in ("Ruby", "Lemon", "Azure")) and f["n"][2] > 0.7
              and f["z"].mean() > 45 and f["u"].mean() > 1100]
    groups = []                                        # single-link clustering, 6 px between face centres (two umbrellas touch at v -769)
    for f in fs_all:
        c = np.array([f["u"].mean(), f["v"].mean()])
        hit = [i for i, g in enumerate(groups)
               if min(float(np.hypot(*(c - np.array([h["u"].mean(), h["v"].mean()])))) for h in g) < 6]
        merged = [f] + [h for i in hit for h in groups[i]]
        groups = [g for i, g in enumerate(groups) if i not in hit] + [merged]
    # two umbrellas side by side share edges and come out as one long group: split it across its long side
    split = []
    for fs in groups:
        U = np.concatenate([f["u"] for f in fs]); V = np.concatenate([f["v"] for f in fs])
        if np.ptp(U) > 1.5 * np.ptp(V):
            mid = (U.min() + U.max()) / 2
            split += [[f for f in fs if f["u"].mean() < mid], [f for f in fs if f["u"].mean() >= mid]]
        else:
            split.append(fs)
    out = []
    for fs in split:
        U = np.concatenate([f["u"] for f in fs]); V = np.concatenate([f["v"] for f in fs])
        Z = np.concatenate([f["z"] for f in fs])
        out.append({"uv": [round(float((U.min() + U.max()) / 2), 1), round(float((V.min() + V.max()) / 2), 1)],
                    "radius_px": round(float((np.ptp(U) + np.ptp(V)) / 4), 1),
                    "top_z_px": round(float(Z.max()), 1), "model_material": fs[0]["m"]})
    # the same umbrella can fall in two neighbouring cells: merge centres closer than 10 px
    merged = []
    for u in sorted(out, key=lambda x: -x["radius_px"]):
        if all(math.hypot(u["uv"][0] - m["uv"][0], u["uv"][1] - m["uv"][1]) > 10 for m in merged):
            merged.append(u)
    return sorted(merged, key=lambda x: (x["uv"][1], x["uv"][0]))


def steps(lab, hz):
    """Stair flights: runs of 'steps' pixels, with the tread heights (the raster keeps each tread's height)."""
    out = []
    lb, n = components(lab == CID["steps"])
    for k in range(1, n + 1):
        m = lb == k
        if m.sum() < 60:
            continue
        ys, xs = np.nonzero(m)
        treads = sorted({round(float(hz[y, x]), 1) for y, x in zip(ys, xs)})
        rows = {}
        for t in treads:
            tv = ys[np.isclose(hz[ys, xs], t, atol=0.2)]
            rows[t] = [round(float(tv.min() + V0), 1), round(float(tv.max() + 1 + V0), 1)]
        out.append({"u": [int(xs.min() + U0), int(xs.max() + 1 + U0)], "v": [int(ys.min() + V0), int(ys.max() + 1 + V0)],
                    "treads": [{"z_px": t, "v": rows[t]} for t in treads],
                    "bottom_z_px": 2.6, "top_z_px": 15.4,
                    "steps": len(treads) + 1, "rises_towards": "+v (north, towards Tòa E and the camera)",
                    "note": "risers face Tòa C (away from the camera); from the game camera only the treads show"})
    return sorted(out, key=lambda s: s["u"][0])


def main():
    lab, hz = plan()
    pal = Image.fromarray(lab, "P")
    colours = [(0, 0, 0), (200, 200, 200), (180, 60, 180), (90, 60, 40), (255, 255, 255), (90, 90, 120),
               (70, 140, 70), (150, 150, 170), (220, 120, 220), (40, 110, 40), (110, 160, 90)]
    pal.putpalette([c for rgb in colours for c in rgb] + [0] * (768 - 3 * len(colours)))
    pal.save(HERE / "link_c_e_plan_v01.png")

    lay = json.loads((ROOT / "game/data/campus_3d/campus_layout.json").read_text(encoding="utf-8"))
    rec = next(x for x in lay["records"] if x["id"] == "building_04")
    c, s = math.cos(ROT), math.sin(ROT)
    conv = lambda x, z: np.array((((x + 7.53) * 256) * c - ((z + 0.41) * 256) * s, ((x + 7.53) * 256) * s + ((z + 0.41) * 256) * c))
    e_uv = np.array([[p @ EU, p @ NV] for p in (conv(x, z) for x, z in rec["footprint"]["polygons"][0]["outer"])])
    can = canopy()
    beside = e_uv[(e_uv[:, 1] >= can["v"][0]) & (e_uv[:, 1] <= can["v"][1])]
    geo = {
        "asset": "link_c_e_geometry_v01",
        "source": "ref_link_faces.json from NewMap.glb (sha256 adf68211...), build_link_proj.py",
        "frame": "Tòa C facade axes (building_c_geometry_v01.json): game point = u * long_axis_u + v * front_normal_v; "
                 "z = px above Tòa C's ground",
        "axes": {"long_axis_u": [round(float(EU[0]), 5), round(float(EU[1]), 5)],
                 "front_normal_v": [round(float(NV[0]), 5), round(float(NV[1]), 5)]},
        "plan": {"file": "link_c_e_plan_v01.png", "origin_uv": [U0, V0], "size": [W, H], "classes": CLASSES,
                 "note": "pixel (i, j) = (u, v) = (origin_u + i, origin_v + j); top-most ground face below 36 px"},
        "canopy": dict(can, posts=posts(), bays=None),
        "steps": steps(lab, hz),
        "planter_boxes": polygons((lab == CID["planter_curb"]) | (lab == CID["planter_soil"])),
        "wall_bed": polygons((lab == CID["bed"]) | (lab == CID["curb"]), min_area=40),
        "umbrellas": umbrellas(),
        "levels_px": {"walkway": 2.6, "steps_top": 15.4, "lawn": 20.5, "plaza": 21.8, "curb": 27.0,
                      "note": "model heights; the game ground is flat, so they become the decal's paving pattern"},
        "edges": {"toa_c_north_face_v": C_FACE_V,
                  "toa_e_east_face_u": round(float(beside[:, 0].max()), 1) if len(beside) else None,
                  "note": "the canopy's west edge (u ~1040) runs along Tòa E's east face; its south end meets Tòa C's "
                          "north wing face"},
    }
    p = geo["canopy"]["posts"]
    vs = sorted({q["uv"][1] for q in p})
    geo["canopy"]["bays"] = {"count": len(vs) - 1 if len(vs) > 1 else 0, "rows_u": sorted({q["uv"][0] for q in p}),
                             "pitch_px": round(float(np.median(np.diff(vs))), 2) if len(vs) > 1 else None}
    (HERE / "link_c_e_geometry_v01.json").write_text(json.dumps(geo, indent=2, ensure_ascii=False), encoding="utf-8")
    print("canopy", {k: geo["canopy"][k] for k in ("u", "v", "top_z_px", "edge_z_px", "underside_z_px", "bays")},
          "posts", len(p))
    print("steps", [(s_["u"], s_["v"], s_["steps"]) for s_ in geo["steps"]])
    print("planters", len(geo["planter_boxes"]), "wall_bed", len(geo["wall_bed"]), "umbrellas",
          [(u["uv"], u["radius_px"], u["top_z_px"]) for u in geo["umbrellas"]], "E edge", geo["edges"]["toa_e_east_face_u"])
    print("classes", {n: int((lab == i).sum()) for i, n in enumerate(CLASSES)})


if __name__ == "__main__":
    main()
