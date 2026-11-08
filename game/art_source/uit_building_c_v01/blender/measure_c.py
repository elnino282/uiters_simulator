"""Measure Tòa C from ref_toac_faces.json / ref_toac_links.json (written by build_c_proj.py) -> building_c_geometry_v01.json.

Tòa C is rectilinear in the model (rotation 0), so everything is measured in two facade axes of the game frame:
  u = along the long axis (west -> east, up-left on screen), v = out of the north long face (towards the camera).
Up-facing faces are rasterised in (u, v) at 1 px per height band and split into connected parts; their bounding
rectangles are the blocks (wings, corridors, lobby, west block, stair towers). Pilotis are small closed rings in a
horizontal section through the ground floor. The north-face bay rhythm (pilasters, windows, sun hoods) is read from
the faces of the north wing. Raised blue canopy roofs around the building are reported as links to other buildings.
Heights are px above Tòa C's ground (model y = -0.05025 unit, worldBounds of building_02).
Run:  python measure_c.py      (plain Python + numpy; no Blender needed)
"""
import json, math
from collections import defaultdict
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
FRAME = json.loads((HERE / "render_frame_v01.json").read_text(encoding="utf-8"))
ROT = math.radians(-136.33982379904756)
EU = np.array([math.cos(ROT), math.sin(ROT)])       # model +x (east) in the game frame
NV = np.array([math.sin(ROT), -math.cos(ROT)])      # model -z (north) in the game frame: towards the camera
Z0 = -0.05025 * 256                                 # Tòa C ground, game px
U0, V0, W, H = 640, -1480, 1150, 360                # (u, v) raster window, 1 px


def load(name):
    out = []
    for f in json.loads((HERE / name).read_text(encoding="utf-8"))["faces"]:
        V = np.array([(v[0] * 256, -v[1] * 256, v[2] * 256 - Z0) for v in f["v"]])
        n = f.get("n", [0, 0, 0])
        out.append(dict(m=f["m"], n=np.array([n[0], -n[1], n[2]]), u=V[:, :2] @ EU, v=V[:, :2] @ NV, z=V[:, 2],
                        a=f.get("a", 0) * 65536))
    return out


FG = load("ref_toac_faces.json")


def band_mask(lo, hi, mat=None):
    im = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(im)
    for f in FG:
        if f["n"][2] > 0.7 and lo <= f["z"].mean() <= hi and (mat is None or mat in f["m"]):
            d.polygon([(u - U0, v - V0) for u, v in zip(f["u"], f["v"])], fill=255, outline=255)
    return np.array(im) > 0


def top_height():
    """Height of the top-most up-facing face per (u, v) pixel (-inf where there is none)."""
    top = np.full((H, W), -np.inf)
    for f in sorted((f for f in FG if f["n"][2] > 0.7), key=lambda f: f["z"].mean()):
        x0, y0 = max(int(f["u"].min() - U0) - 1, 0), max(int(f["v"].min() - V0) - 1, 0)
        x1, y1 = min(int(f["u"].max() - U0) + 2, W), min(int(f["v"].max() - V0) + 2, H)
        if x1 <= x0 or y1 <= y0:
            continue
        im = Image.new("1", (x1 - x0, y1 - y0), 0)
        ImageDraw.Draw(im).polygon([(u - U0 - x0, v - V0 - y0) for u, v in zip(f["u"], f["v"])], fill=1, outline=1)
        sub = top[y0:y1, x0:x1]
        sub[np.array(im, bool)] = f["z"].mean()
    return top


def parts(mask, min_area=150):
    """Connected parts (4-neighbour flood fill) -> list of bounding rectangles (u0, u1, v0, v1) and fill ratio."""
    lab = np.zeros(mask.shape, np.int32)
    out = []
    for y, x in zip(*np.nonzero(mask)):
        if lab[y, x]:
            continue
        stack, pts = [(y, x)], []
        lab[y, x] = 1
        while stack:
            cy, cx = stack.pop(); pts.append((cy, cx))
            for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                ny, nx = cy + dy, cx + dx
                if 0 <= ny < H and 0 <= nx < W and mask[ny, nx] and not lab[ny, nx]:
                    lab[ny, nx] = 1; stack.append((ny, nx))
        if len(pts) < min_area:
            continue
        P = np.array(pts)
        u0, u1, v0, v1 = P[:, 1].min() + U0, P[:, 1].max() + 1 + U0, P[:, 0].min() + V0, P[:, 0].max() + 1 + V0
        out.append(dict(u=[int(u0), int(u1)], v=[int(v0), int(v1)],
                        fill=round(len(pts) / ((u1 - u0) * (v1 - v0)), 3)))
    return sorted(out, key=lambda r: (r["u"][0], -r["v"][1]))


def top_of(rect, lo, hi):
    zs = [f["z"].mean() for f in FG if f["n"][2] > 0.7 and lo <= f["z"].mean() <= hi
          and rect["u"][0] - 1 <= f["u"].mean() <= rect["u"][1] + 1 and rect["v"][0] - 1 <= f["v"].mean() <= rect["v"][1] + 1]
    return round(float(np.median(zs)), 1)


def section_rings(zs, max_size=9.0):
    """Small closed outlines in a horizontal section at height zs: square/round columns. Centres and sizes in (u, v)."""
    pts = []
    for f in FG:
        if abs(f["n"][2]) > 0.3:
            continue
        P = list(zip(f["u"], f["v"], f["z"]))
        for a, b in zip(P, P[1:] + P[:1]):
            if (a[2] - zs) * (b[2] - zs) < 0:
                t = (zs - a[2]) / (b[2] - a[2])
                pts.append((a[0] + t * (b[0] - a[0]), a[1] + t * (b[1] - a[1])))
    pts = np.array(pts)
    used = np.zeros(len(pts), bool)
    rings = []
    for i in range(len(pts)):
        if used[i]:
            continue
        near = np.abs(pts - pts[i]).max(1) < max_size
        grp = pts[near & ~used]
        su, sv = np.ptp(grp[:, 0]), np.ptp(grp[:, 1])
        if len(grp) >= 6 and 2.5 <= su <= max_size - 1 and 2.5 <= sv <= max_size - 1:
            c = grp.mean(0)
            # isolated: nothing else within 3 px around the ring
            ring = np.abs(pts - c).max(1) < max(su, sv) / 2 + 3
            if (ring & ~near).sum() == 0:
                rings.append(dict(center_uv=[round(float(c[0]), 1), round(float(c[1]), 1)],
                                  size_uv=[round(float(su), 1), round(float(sv), 1)]))
                used |= ring
                continue
        used[i] = True
    return sorted(rings, key=lambda r: (r["center_uv"][0], r["center_uv"][1]))


def uv_to_game(u, v):
    p = EU * u + NV * v
    return [round(float(p[0]), 2), round(float(p[1]), 2)]


def rect_poly(r):
    """Rectangle (u, v) -> game-px polygon, counter-clockwise on screen (y down)."""
    (u0, u1), (v0, v1) = r["u"], r["v"]
    pts = [uv_to_game(u0, v1), uv_to_game(u1, v1), uv_to_game(u1, v0), uv_to_game(u0, v0)]
    a = sum(pts[i][0] * pts[i - 1][1] - pts[i - 1][0] * pts[i][1] for i in range(4))
    return pts if a > 0 else pts[::-1]


def north_bays():
    """Bay rhythm of the north wing's outer face: full-height pilasters, two windows per bay per storey, sun hoods."""
    face = [f for f in FG if abs(f["n"][2]) < 0.3 and f["n"][:2] @ NV > 0.9]
    v_face = float(np.median([f["v"].mean() for f in face if "WindowGlass" in f["m"]]))
    # pilasters: narrow SupportBlue strips, 1 px proud of the face, that run from the ground storey to the parapet
    strips = defaultdict(list)
    for f in face:
        if "SupportBlue" in f["m"] and 0.3 < f["v"].mean() - v_face < 2 and np.ptp(f["u"]) < 3:
            strips[round(float(f["u"].mean()))].append(f)
    pil = sorted(u for u, fs in strips.items()
                 if min(f["z"].min() for f in fs) < 4 and max(f["z"].max() for f in fs) > 100)
    merged = []
    for u in pil:
        if merged and u - merged[-1][-1] < 4:
            merged[-1].append(u)
        else:
            merged.append([u])
    pilasters = [round(float(np.mean(g)), 1) for g in merged]
    pitch = float(np.median(np.diff(pilasters)))
    glass = [f for f in face if "WindowGlass" in f["m"] and abs(f["v"].mean() - v_face) < 2]
    rel = defaultdict(list)
    for f in glass:
        k = max(p for p in pilasters if p <= f["u"].min() + 0.5) if any(p <= f["u"].min() + 0.5 for p in pilasters) else None
        if k is None:
            continue
        rel[(round(float(f["u"].min() - k)), round(float(f["u"].max() - k)))].append((float(f["z"].min()), float(f["z"].max())))
    wins = sorted(rel, key=lambda k: -len(rel[k]))[:2]
    windows = []
    for k in sorted(wins):
        zz = sorted({(round(a, 1), round(b, 1)) for a, b in rel[k]})
        windows.append({"u_in_bay": list(k), "z_ranges": [list(z) for z in zz]})
    hood = [f for f in face if "MainBlue" in f["m"] and f["v"].mean() > v_face + 2]
    hood_v = round(float(np.median([f["v"].mean() for f in hood])) - v_face, 1)
    hz = sorted({(round(float(f["z"].min()), 1), round(float(f["z"].max()), 1)) for f in hood if np.ptp(f["u"]) > 20})
    return {"face_v": round(v_face, 1), "pilasters_u": pilasters, "pitch_px": round(pitch, 2), "windows": windows,
            "hood": {"proud_px": hood_v, "band_z": [list(z) for z in hz],
                     "note": "MainBlue frame proud of the face: a horizontal hood band under each floor slab with short "
                             "side fins down to the window head (360 'Sân trước tòa C': box sun shades)."}}


def links():
    """Raised blue canopy roofs near Tòa C, grouped into straight runs (u, v rectangles) with their roof height."""
    L = load("ref_toac_links.json")
    m = np.zeros((1400, 1500), bool)                  # wider (u, v) raster for the links: u 500..2000, v -1500..-100
    im = Image.new("L", (1500, 1400), 0); d = ImageDraw.Draw(im)
    for f in L:
        d.polygon([(u - 500, v + 1500) for u, v in zip(f["u"], f["v"])], fill=255, outline=255)
    m = np.array(im) > 0
    global U0, V0, W, H
    keep = (U0, V0, W, H)
    U0, V0, W, H = 500, -1500, 1500, 1400
    runs = parts(m, min_area=200)
    U0, V0, W, H = keep
    for r in runs:
        zs = [float(f["z"].max()) for f in L if r["u"][0] - 1 <= f["u"].mean() <= r["u"][1] + 1
              and r["v"][0] - 1 <= f["v"].mean() <= r["v"][1] + 1]
        r["roof_z"] = round(float(np.median(zs)), 1)
        end = [f for f in L if r["u"][0] - 1 <= f["u"].mean() <= r["u"][1] + 1 and f["v"].mean() < r["v"][0] + 40]
        r["south_end_u"] = [round(float(min(f["u"].min() for f in end)), 1), round(float(max(f["u"].max() for f in end)), 1)]
    return runs


def main():
    lv = defaultdict(float)
    for f in FG:
        if f["n"][2] > 0.7:
            lv[round(f["z"].mean())] += f["a"]
    levels = sorted(z for z, a in lv.items() if a > 2000)

    wings = parts(band_mask(100, 108, "Mint"))
    lobby = parts(band_mask(110, 118, "Apricot"))
    west = parts(band_mask(98, 106, "Apricot"))
    towers = parts(band_mask(120, 130))
    top = top_height()
    span_u = (min(r["u"][0] for r in wings), max(r["u"][1] for r in wings))
    span_v = (min(r["v"][0] for r in wings), max(r["v"][1] for r in wings))
    uu, vv = np.meshgrid(np.arange(W) + U0 + 0.5, np.arange(H) + V0 + 0.5)
    inner = (uu > span_u[0]) & (uu < span_u[1]) & (vv > span_v[0]) & (vv < span_v[1])
    corr = parts(inner & (top >= 94) & (top <= 101), min_area=400)          # open galleries: roofed at 99, no mint
    for r in wings:
        r["roof_z"] = top_of(r, 100, 108)
    for r in lobby:
        r["roof_z"] = top_of(r, 110, 118)
    for r in west:
        r["roof_z"] = top_of(r, 98, 106)
    for r in towers:
        r["roof_z"] = top_of(r, 120, 130)

    # courtyards: inside the wings' span, the top-most up-facing face is the ground (< 5 px)
    yard = parts(inner & (top < 5), min_area=800)

    pil = section_rings(18.0)
    lb = lobby[0] if lobby else None
    wb = west[0] if west else None
    in_rect = lambda c, r: r and r["u"][0] - 2 <= c[0] <= r["u"][1] + 2 and r["v"][0] - 2 <= c[1] <= r["v"][1] + 2
    pilotis = {"lobby": [p for p in pil if in_rect(p["center_uv"], lb)],
               "west": [p for p in pil if in_rect(p["center_uv"], wb)]}

    bays = north_bays()
    lk = links()
    v_north = max(r["v"][1] for r in wings)
    for r in lk:
        r["touches_north_face"] = bool(r["v"][0] <= v_north + 2 and min(w["u"][0] for w in wings) <= r["south_end_u"][0]
                                       and r["south_end_u"][1] <= max(w["u"][1] for w in wings))

    # pivot: same rule as building_sprites.json (footprint bbox centre x, front-most y)
    lay = json.loads((ROOT / "game/data/campus_3d/campus_layout.json").read_text(encoding="utf-8"))
    rec = next(x for x in lay["records"] if x["id"] == "building_02")
    c, s = math.cos(ROT), math.sin(ROT)
    conv = lambda x, z: (((x + 7.53) * 256) * c - ((z + 0.41) * 256) * s, ((x + 7.53) * 256) * s + ((z + 0.41) * 256) * c)
    fp = [conv(x, z) for x, z in rec["footprint"]["polygons"][0]["outer"]]
    fx = [p[0] for p in fp]; fy = [p[1] for p in fp]

    for group in (wings, lobby, west, towers, corr, yard, lk):
        for r in group:
            r["polygon_game_px"] = rect_poly(r)

    geo = {
        "asset": "building_c_geometry_v01",
        "source": "ref_toac_faces.json and ref_toac_links.json from NewMap.glb (sha256 adf68211...), building_02 "
                  "footprint, build_c_proj.py",
        "frame": "game px of gate_demo_conversion (256 px/unit, origin gate A, y down); z = height px above Tòa C's "
                 "ground (model y -0.05025)",
        "axes": {"long_axis_u": [round(float(EU[0]), 5), round(float(EU[1]), 5)],
                 "front_normal_v": [round(float(NV[0]), 5), round(float(NV[1]), 5)],
                 "note": "u runs west -> east along the long axis (up-left on screen); v points out of the north long "
                         "face (towards Tòa E and the camera). Game point = u * long_axis_u + v * front_normal_v. "
                         "Visible from the game camera: the north faces and the west ends."},
        "levels_px": levels,
        "floor_module": {"ground_floor_px": [0, 35], "period_px": 32, "slabs_px": [35, 67, 99], "floors_total": 3,
                         "note": "Ground floor 35 px, then two 32 px storeys; wing roof slab 99, parapet to about 105. "
                                 "Three storeys everywhere (model), as '3 tầng' on the UIT 3D site. The real photo "
                                 "(images/locations/toac/1.webp, south side) seems to show four levels on one block: "
                                 "not followed (owner's choice 2026-11-08: heights from the model)."},
        "wings": wings, "corridors": corr, "courtyards": yard, "lobby_block": lobby, "west_block": west,
        "stair_towers": towers, "pilotis": pilotis, "north_bays": bays,
        "links": {"canopies": lk,
                  "note": "Blue canopy roofs on posts (material UIT_Wall_Azure_PBR). A run touching the north face is a "
                          "covered walkway from Tòa C; it is shared with the building it leads to and is not drawn "
                          "with Tòa C."},
        "footprint_layout_bbox_px": [round(min(fx), 1), round(min(fy), 1), round(max(fx), 1), round(max(fy), 1)],
        "pivot_px": [round((min(fx) + max(fx)) / 2), round(max(fy))],
        "pivot_rule": "x = footprint bbox centre, y = footprint point nearest the camera (same rule as building_sprites.json)",
        "render_sprite_px": {"size": [FRAME["canvas_px"][0] - 16, FRAME["canvas_px"][1] - 16],
                             "note": "1:1 model render without the 8 px margins"},
    }
    (HERE / "building_c_geometry_v01.json").write_text(json.dumps(geo, indent=2, ensure_ascii=False), encoding="utf-8")
    for k in ("wings", "corridors", "courtyards", "lobby_block", "west_block", "stair_towers"):
        print(k, [(r["u"], r["v"], r.get("roof_z"), r["fill"]) for r in geo[k]])
    print("pilotis", {k: len(v) for k, v in pilotis.items()}, "bays", bays["pitch_px"], len(bays["pilasters_u"]),
          bays["windows"], bays["hood"]["band_z"][:4], "links", [(r["u"], r["v"], r["roof_z"]) for r in lk])
    print("pivot", geo["pivot_px"], "sprite", geo["render_sprite_px"]["size"], "levels", levels)


if __name__ == "__main__":
    main()
