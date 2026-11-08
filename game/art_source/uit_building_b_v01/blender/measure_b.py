"""Measure Tòa B from ref_toab_faces.json (written by build_b_proj.py) -> building_b_geometry_v01.json.

Plain Python 3 + numpy + Pillow. Run from this folder: python measure_b.py
All lengths in game pixels of the gate_demo_conversion frame (256 px/unit, x right, y down); heights in px above
ground (1 model unit = 256 px, the same scale as the ground plan). Real metres per unit are UNVERIFIED (20-30 m;
the project uses ≈23 m/unit -> ≈11 px/m).
"""
import json, math
from pathlib import Path
import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
PPU = 256.0
faces = json.loads((HERE / "ref_toab_faces.json").read_text(encoding="utf-8"))["faces"]
frame = json.loads((HERE / "render_frame_v01.json").read_text(encoding="utf-8"))

def gxy(v):                      # face vertex -> game px (x, y)
    return v[0] * PPU, -v[1] * PPU

def fit_circle(P):
    A = np.c_[2 * P[:, 0], 2 * P[:, 1], np.ones(len(P))]
    cx, cy, c0 = np.linalg.lstsq(A, (P ** 2).sum(1), rcond=None)[0]
    return cx, cy, math.sqrt(c0 + cx * cx + cy * cy)

# --- arc: iterate a circle fit on the outer wall --------------------------------------------------------------
walls = [f for f in faces if abs(f["n"][2]) < 0.3 and max(v[2] for v in f["v"]) > 0.1]
WV = np.array([gxy(v) for f in walls for v in f["v"]])
cx, cy, R = fit_circle(WV)
cx, cy, R = cx + 90, cy - 80, R + 120          # coarse start near the outer ring (all-wall fit is pulled inward)
for _ in range(8):
    r = np.hypot(WV[:, 0] - cx, WV[:, 1] - cy)
    cx, cy, R = fit_circle(WV[(r > R - 8) & (r < R + 8)])
r = np.hypot(WV[:, 0] - cx, WV[:, 1] - cy)
inner = np.median(r[(r > 165) & (r < 200)])
ang = np.degrees(np.arctan2(WV[:, 1] - cy, WV[:, 0] - cx)) % 360

def polar(v):
    x, y = gxy(v)
    return math.degrees(math.atan2(y - cy, x - cx)) % 360, math.hypot(x - cx, y - cy)

# --- blocks: constant roof height between the inner and mid radius -------------------------------------------
# Parapet top of the OUTER wall per 0.5° bin (walls are dense; roof slabs are a few large faces).
outer_walls = []
for f in walls:
    A = [polar(v) for v in f["v"]]
    if min(p[1] for p in A) < R - 8: continue
    angs = [p[0] for p in A]
    outer_walls.append((min(angs), max(angs), max(v[2] for v in f["v"])))
prof = []
for a0 in np.arange(math.floor(ang.min()), math.ceil(ang.max()), 0.5):
    m = a0 + 0.25
    zs = [z for lo, hi, z in outer_walls if lo <= m <= hi]
    prof.append((a0, round(max(zs), 3) if zs else None))
blocks, cur = [], None
for a0, z in prof:
    if z is None or z < 0.3:
        cur = None; continue
    if cur and abs(cur["parapet_units"] - z) < 0.01:
        cur["a1"] = a0 + 0.5
    else:
        cur = {"a0": a0, "a1": a0 + 0.5, "parapet_units": z}; blocks.append(cur)
blocks = [b for b in blocks if b["a1"] - b["a0"] >= 6]

# --- floor module on the outer wall of the tallest block ------------------------------------------------------
GF_TOP, PERIOD = 0.105, 0.125               # measured: plinth/ground floor 0.01-0.105, then a 0.125 repeat
band = {"spandrel_mainblue": [0.0, 0.03], "window_glass": [0.031, 0.094], "sill_white": [0.095, 0.125]}

PARAPET = 0.06                              # parapet above the last floor band

def floors_above(z_parapet):
    return int(round((z_parapet - PARAPET - GF_TOP) / PERIOD))

# pergolas: horizontal faces above the block roof (outer half of the roof)
for b in blocks:
    hz = [v[2] for f in faces if f["n"][2] > 0.7 for v in f["v"]
          if b["a0"] + 1 <= polar(v)[0] < b["a1"] - 1 and v[2] > b["parapet_units"] + 0.005]
    b["pergola_top_units"] = round(max(hz), 3) if hz else None
    b["upper_floors"] = floors_above(b["parapet_units"])
    b["floors_total_estimated"] = b["upper_floors"] + 1
    b["parapet_px"] = round(b["parapet_units"] * PPU)
    b["pergola_top_px"] = round(b["pergola_top_units"] * PPU) if b["pergola_top_units"] else None
    b["a0"], b["a1"] = round(b["a0"], 1), round(b["a1"], 1)

# Pergola height is the same above every lower block; a few samples catch the next block's step wall, so use the median.
offs = sorted(round(b["pergola_top_units"] - b["parapet_units"], 3) for b in blocks if b["pergola_top_units"])
PERGOLA = offs[len(offs) // 2] if offs else None
for b in blocks:
    if b["pergola_top_units"]:
        b["pergola_top_units"] = round(b["parapet_units"] + PERGOLA, 3)
        b["pergola_top_px"] = round(b["pergola_top_units"] * PPU)

# --- glass panes on the outer wall (bay rhythm) -----------------------------------------------------------------
panes = []
for f in walls:
    if "lass" not in f["m"]: continue
    z0, z1 = min(v[2] for v in f["v"]), max(v[2] for v in f["v"])
    if abs(z0 - 0.136) > 0.003 or abs(z1 - 0.199) > 0.003: continue
    A = [polar(v) for v in f["v"]]
    if min(p[1] for p in A) < R - 10: continue
    panes.append(round(min(p[0] for p in A), 2))
panes = sorted(set(panes))

# --- footprint (layout) and sprite bbox from the 1x render ------------------------------------------------------
lay = json.loads((ROOT / "game/data/campus_3d/campus_layout.json").read_text(encoding="utf-8"))
rec = next(x for x in lay["records"] if x["id"] == "building_06")
a = math.radians(-136.33982379904756); c, s = math.cos(a), math.sin(a)
FP = [[((x + 7.53) * PPU) * c - ((z + 0.41) * PPU) * s, ((x + 7.53) * PPU) * s + ((z + 0.41) * PPU) * c]
      for x, z in rec["footprint"]["polygons"][0]["outer"]]
fx, fy = [p[0] for p in FP], [p[1] for p in FP]
pivot = [round((min(fx) + max(fx)) / 2), round(max(fy))]
wall_bbox = [float(WV[:, 0].min()), float(WV[:, 1].min()), float(WV[:, 0].max()), float(WV[:, 1].max())]
im = np.array(Image.open(HERE.parent / "render_1x/building_b_raw.png"))
ys, xs = np.nonzero(im[:, :, 3] > 0)
ox, ou = frame["origin_px"]; H = frame["canvas_px"][1]
spr = {"x0": ox + xs.min(), "x1": ox + xs.max() + 1, "up0": ou + (H - 1 - ys.max()), "up1": ou + (H - ys.min())}

geo = {
    "asset": "uit_building_b_v01", "source": "NewMap.glb building_06 (Tòa B); see ref_toab_faces.json",
    "frame": "gate_demo_conversion.tres: 256 px/unit, origin gate A, rotation -136.3398 deg; x right, y down (px)",
    "scale_note": "1 model unit = 256 px horizontally and vertically. Metres per unit UNVERIFIED (≈23 assumed -> ≈11.1 px/m).",
    "arc": {"center_px": [round(cx, 2), round(cy, 2)], "outer_radius_px": round(R, 2), "inner_radius_px": round(float(inner), 2),
            "angle_deg": [round(float(ang.min()), 1), round(float(ang.max()), 1)],
            "angle_note": "screen angles, 0 = +x (right), 90 = +y (down, towards the camera)"},
    "floor_module": {"ground_floor_px": [0, round(GF_TOP * PPU)], "period_px": round(PERIOD * PPU),
                     "bands_px_from_floor_base": {k: [round(v[0] * PPU), round(v[1] * PPU)] for k, v in band.items()},
                     "parapet_px": round(PARAPET * PPU)},
    "blocks": blocks,
    "outer_panes_deg": panes,
    "footprint_layout_bbox_px": [round(min(fx), 2), round(min(fy), 2), round(max(fx), 2), round(max(fy), 2)],
    "wall_bbox_px": [round(v, 2) for v in wall_bbox],
    "pivot_px": pivot, "pivot_rule": "bbox centre x, front-most y of the layout footprint (same as building_sprites.json)",
    "render_sprite_px": {"size": [int(spr["x1"] - spr["x0"]), int(spr["up1"] - spr["up0"])],
                         "top_left_game_px": [round(spr["x0"], 1), round(-spr["up1"], 1)]},
    "floors_basis": "estimated_from_model: ground floor + bands of 0.125 unit; not a verified floor count",
}
(HERE / "building_b_geometry_v01.json").write_text(json.dumps(geo, indent=2, ensure_ascii=False), encoding="utf-8")
print(json.dumps({k: geo[k] for k in ("arc", "render_sprite_px", "pivot_px", "footprint_layout_bbox_px", "wall_bbox_px")}, ensure_ascii=False))
for b in blocks: print(b)
print("panes", len(panes))
