"""Measure Tòa E from ref_toae_faces.json (written by build_e_proj.py) -> building_e_geometry_v01.json.

Tòa E is a straight slab, so instead of Tòa B's arc fit this takes horizontal sections of the model: the plan outline
of every wall that crosses a given height, filled and simplified to a polygon (game frame px). Sections:
  podium 15, lobby 50, tower 200, roof parapet 427, hall 441. Plus the up-facing levels (slabs, roofs), the round
columns (small closed rings in a section), the spiral stair cylinder at the south-east end and the external stair.
Run:  python measure_e.py      (plain Python + numpy + Pillow; no Blender needed)
"""
import json, math
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
F = json.loads((HERE / "ref_toae_faces.json").read_text(encoding="utf-8"))["faces"]
FRAME = json.loads((HERE / "render_frame_v01.json").read_text(encoding="utf-8"))
X0, Y0, W, H = -170, -1450, 400, 400          # plan raster window (game px), 1 px = 1 game px
K = 4                                          # raster supersampling


def game(v):
    return v[0] * 256.0, -v[1] * 256.0, v[2] * 256.0


FG = [dict(m=f["m"], n=f["n"], a=f["a"] * 65536, v=[game(v) for v in f["v"]]) for f in F]


def section_segments(zs):
    segs = []
    for f in FG:
        if abs(f["n"][2]) > 0.3:
            continue
        V = f["v"]; pts = []
        for a, b in zip(V, V[1:] + V[:1]):
            if (a[2] - zs) * (b[2] - zs) < 0:
                t = (zs - a[2]) / (b[2] - a[2])
                pts.append((a[0] + t * (b[0] - a[0]), a[1] + t * (b[1] - a[1])))
        if len(pts) >= 2:
            segs.append((pts[0], pts[1], f["m"]))
    return segs


def to_r(x, y):
    return (x - X0) * K, (y - Y0) * K


def filled_mask(segs, close_px=2.0):
    """Plan region enclosed by section segments: draw them `close_px` game px wide (closes the small gaps between
    model faces), flood the outside, invert, then erode by half the line width so edges sit on the wall planes."""
    im = Image.new("L", (W * K, H * K), 0)
    d = ImageDraw.Draw(im)
    lw = int(round(close_px * K)) | 1
    for a, b, _ in segs:
        d.line([to_r(*a), to_r(*b)], fill=255, width=lw)
    ImageDraw.floodfill(im, (0, 0), 128)
    m = np.array(im) != 128
    for _ in range(lw // 2):
        e = m.copy()
        e[1:] &= m[:-1]; e[:-1] &= m[1:]; e[:, 1:] &= m[:, :-1]; e[:, :-1] &= m[:, 1:]
        m = e
    return m


def level_mask(lo, hi, minus_disc=None, open_px=2):
    """Plan region covered by up-facing faces whose mean height is in [lo, hi] (union, so a deck hidden under a
    higher roof still counts). Holes are filled and 1 px gaps closed; optionally minus a disc (cx, cy, r)."""
    im = Image.new("L", (W * K, H * K), 0)
    d = ImageDraw.Draw(im)
    for f in FG:
        z = sum(v[2] for v in f["v"]) / len(f["v"])
        if f["n"][2] > 0.7 and lo <= z <= hi:
            d.polygon([to_r(v[0], v[1]) for v in f["v"]], fill=255, outline=255)
    m = np.array(im) > 0
    for _ in range(K):                                    # close: dilate then erode by 1 game px
        e = m.copy(); e[1:] |= m[:-1]; e[:-1] |= m[1:]; e[:, 1:] |= m[:, :-1]; e[:, :-1] |= m[:, 1:]; m = e
    for _ in range(K):
        e = m.copy(); e[1:] &= m[:-1]; e[:-1] &= m[1:]; e[:, 1:] &= m[:, :-1]; e[:, :-1] &= m[:, 1:]; m = e
    im = Image.fromarray(np.where(m, 255, 0).astype(np.uint8)).copy()     # fromarray may share a read-only buffer
    ImageDraw.floodfill(im, (0, 0), 128)
    m = np.array(im) != 128
    if minus_disc:
        cx, cy, r = minus_disc
        yy, xx = np.mgrid[0:H * K, 0:W * K]
        m &= np.hypot(xx / K + X0 - cx, yy / K + Y0 - cy) > r + 0.5
    for _ in range(open_px * K):                          # open: drop slivers thinner than 2 * open_px
        e = m.copy(); e[1:] &= m[:-1]; e[:-1] &= m[1:]; e[:, 1:] &= m[:, :-1]; e[:, :-1] &= m[:, 1:]; m = e
    for _ in range(open_px * K):
        e = m.copy(); e[1:] |= m[:-1]; e[:-1] |= m[1:]; e[:, 1:] |= m[:, :-1]; e[:, :-1] |= m[:, 1:]; m = e
    return m


def components(mask):
    """4-connected components (labels array, count) without scipy."""
    lab = np.zeros(mask.shape, np.int32); n = 0
    ys, xs = np.nonzero(mask)
    for y, x in zip(ys, xs):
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
    """Outer boundary of one component as a polygon (Moore neighbour tracing), raster coords."""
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


def polygon(mask, eps=1.5):
    """Simplified outer polygon of the largest component, game px, counter-clockwise on screen (y down)."""
    lab, n = components(mask)
    if n == 0:
        return []
    sizes = np.bincount(lab.ravel())[1:]
    m = lab == (int(np.argmax(sizes)) + 1)
    pts = trace(m)
    half = len(pts) // 2
    poly = rdp(pts[:half + 1], eps * K)[:-1] + rdp(pts[half:] + [pts[0]], eps * K)[:-1]
    g = [(round(x / K + X0, 1), round(y / K + Y0, 1)) for x, y in poly]
    area = sum(g[i][0] * g[i - 1][1] - g[i - 1][0] * g[i][1] for i in range(len(g))) / 2
    return g if area > 0 else g[::-1]


def rings(segs, rmax=6.0):
    """Round columns / posts in a section: clusters of section points that lie on a small circle (full or half
    ring, e.g. a column half set into the facade). Centres and radii in game px."""
    pts = np.array([p for a, b, _ in segs for p in (a, b)])
    out = []
    used = np.zeros(len(pts), bool)
    for i in range(len(pts)):
        if used[i]:
            continue
        near = (np.hypot(*(pts - pts[i]).T) < 2 * rmax) & ~used
        if near.sum() >= 6:
            cx, cy, r = fit_circle(pts[near])
            res = np.abs(np.hypot(pts[near, 0] - cx, pts[near, 1] - cy) - r)
            if 1.5 <= r < rmax and res.max() < 0.6:
                out.append((round(cx, 1), round(cy, 1), round(r, 1)))
                used |= np.hypot(pts[:, 0] - cx, pts[:, 1] - cy) < r + 0.8
                continue
        used[i] = True
    return out


def fit_circle(P):
    A = np.c_[2 * P[:, 0], 2 * P[:, 1], np.ones(len(P))]
    b = (P ** 2).sum(1)
    cx, cy, c = np.linalg.lstsq(A, b, rcond=None)[0]
    return float(cx), float(cy), float(math.sqrt(c + cx * cx + cy * cy))


def main():
    # long-face normal (front, towards the A-E courtyard) and long axis
    acc = np.zeros(2)
    for f in FG:
        n = f["n"]
        if abs(n[2]) < 0.1:
            a = math.degrees(math.atan2(-n[1], n[0])) % 360
            if abs(a - 135) < 3:
                acc += np.array([n[0], -n[1]]) * f["a"]
    nv = acc / np.linalg.norm(acc)
    eu = np.array([-nv[1], nv[0]]); eu = eu if eu[0] > 0 else -eu

    # up-facing levels by area
    lv = {}
    for f in FG:
        if f["n"][2] > 0.7:
            z = round(sum(v[2] for v in f["v"]) / len(f["v"]))
            lv[z] = lv.get(z, 0) + f["a"]
    slabs = sorted(z for z, a in lv.items() if a > 150)

    # spiral stair: curved wall faces near the south-east end of the slab (largest u)
    allv = np.array([v[:2] for f in FG for v in f["v"]])
    umax = float((allv @ eu).max())
    P = np.array([v[:2] for f in FG if abs(f["n"][2]) < 0.3 for v in f["v"]
                  if 150 < v[2] < 400 and np.array(v[:2]) @ eu > umax - 60])
    # deterministic RANSAC: the shaft is the circle (radius 15-35 px) with the most wall vertices within 1.5 px
    rng = np.random.default_rng(4)
    best = (0, None)
    for _ in range(3000):
        c = fit_circle(P[rng.choice(len(P), 3, replace=False)])
        if not 15 <= c[2] <= 35:
            continue
        inl = int((np.abs(np.hypot(P[:, 0] - c[0], P[:, 1] - c[1]) - c[2]) < 1.5).sum())
        if inl > best[0]:
            best = (inl, c)
    c = best[1]
    cx, cy, r = fit_circle(P[np.abs(np.hypot(P[:, 0] - c[0], P[:, 1] - c[1]) - c[2]) < 1.5])
    spiral_top = max(v[2] for f in FG for v in f["v"] if np.hypot(v[0] - cx, v[1] - cy) < r + 1)
    disc = (cx, cy, r)

    # plan polygons from up-facing levels (sections through the model leak through gaps between glass faces)
    secs = {
        "tower": dict(levels=[415, 460], note="slab, north-west core and roof: everything that reaches the roof (421)"),
        "hall_canopy": dict(levels=[430, 446], note="raised metal roof on posts above the roof, with the sign letters"),
        "podium": dict(levels=[26, 40], note="raised deck at the lobby floor (about 32 px) incl. the part under the tower"),
    }
    tower_mask = level_mask(415, 460, disc)
    for name, sd in secs.items():
        m = level_mask(*sd["levels"], disc)
        if name == "podium":
            m |= tower_mask
        sd["polygon"] = polygon(m)
    # round columns at the podium (pilotis) and posts under the canopy: small closed rings in a section
    # round columns (pilotis): curved, tall wall faces starting at the podium, clustered by plan position
    cl = {}
    for f in FG:
        n = f["n"]
        if abs(n[2]) > 0.3:
            continue
        a = math.degrees(math.atan2(-n[1], n[0])) % 360
        if min(abs(((a - b + 180) % 360) - 180) for b in (45, 135, 225, 315)) < 4:
            continue
        zs = [v[2] for v in f["v"]]
        cxy = np.mean([v[:2] for v in f["v"]], 0)
        if max(zs) - min(zs) < 25 or min(zs) > 40 or np.hypot(cxy[0] - cx, cxy[1] - cy) < r + 4:
            continue
        cl.setdefault((round(cxy[0] / 10), round(cxy[1] / 10)), []).append(f)
    cols = []
    for fs in cl.values():
        Pc = np.array([v[:2] for f in fs for v in f["v"]])
        if len(fs) < 4:
            continue
        c = fit_circle(Pc)
        if 3 <= c[2] <= 9:
            cols.append((c, min(v[2] for f in fs for v in f["v"]), max(v[2] for f in fs for v in f["v"]), len(fs)))
    merged = []
    for c, z0, z1, n in sorted(cols, key=lambda t: -t[3]):
        if all(np.hypot(c[0] - m["center_game_px"][0], c[1] - m["center_game_px"][1]) > 8 for m in merged):
            merged.append({"center_game_px": [round(c[0], 1), round(c[1], 1)], "radius_px": round(c[2], 1),
                           "z_px": [round(z0), round(z1)]})
    merged.sort(key=lambda m: float(np.array(m["center_game_px"]) @ eu))
    secs["pilotis"] = dict(columns=merged, note="Round columns, half set into the facade, from the podium to the "
                           "floor-2 slab (101). 360 'Lối vào tòa E': the stair rises between two such silver columns.")
    secs["canopy_posts"] = dict(z=427, rings=[c for c in rings(section_segments(427)) if np.hypot(c[0] - cx, c[1] - cy) > r + 3])

    # external stair: up-facing treads drawn with the road material, 4..33 px high (the only stair outside the shaft)
    T = []
    for f in FG:
        z = sum(v[2] for v in f["v"]) / len(f["v"])
        if f["n"][2] > 0.9 and 4 < z < 33 and "Road" in f["m"]:
            cxy = np.mean([v[:2] for v in f["v"]], 0)
            T.append((float(cxy[0]), float(cxy[1]), float(z)))
    T = np.array(sorted(T, key=lambda t: t[2]))
    stair = None
    if len(T):
        lo, hi = T[0], T[-1]
        tv = [v[:2] for f in FG if f["n"][2] > 0.9 and "Road" in f["m"] and 4 < f["v"][0][2] < 33 for v in f["v"]]
        tv = np.array(tv)
        run = np.array([hi[0] - lo[0], hi[1] - lo[1]]); run /= np.linalg.norm(run)
        side = np.array([-run[1], run[0]])
        width = float((tv @ side).max() - (tv @ side).min())
        stair = dict(bottom_game_px=[round(lo[0], 1), round(lo[1], 1)], top_game_px=[round(hi[0], 1), round(hi[1], 1)],
                     rise_px=[round(lo[2], 1), round(hi[2], 1)], treads=len(T), width_px=round(width, 1),
                     note="Treads use UIT_Road_Enhanced_Main in the model. Matches the UIT Tour 360 'Lối vào tòa E' "
                          "stair up to the raised lobby; its position along the facade is the model's.")

    # roof sign letters (model material L_UIT_Wall_Azure_PBR): one row on the front and one on the back canopy edge
    vmid = float(np.mean(allv @ nv))
    signs = {}
    for side, keep in (("front", lambda v: v > vmid), ("back", lambda v: v <= vmid)):
        Q = np.array([v for f in FG if f["m"].startswith("L_UIT_Wall_Azure") for v in f["v"] if keep(np.array(v[:2]) @ nv)])
        if len(Q):
            u = Q[:, :2] @ eu
            a, b = Q[np.argmin(u)], Q[np.argmax(u)]
            signs[side] = {"from_game_px": [round(a[0], 1), round(a[1], 1)], "to_game_px": [round(b[0], 1), round(b[1], 1)],
                           "z_px": [round(float(Q[:, 2].min()), 1), round(float(Q[:, 2].max()), 1)],
                           "text": "TRƯỜNG ĐẠI HỌC CÔNG NGHỆ THÔNG TIN",
                           "source": "letters modelled in NewMap.glb; not checked against a photo"}
    canopy = {"z_bottom_px": 432, "z_top_px": [439, 442], "posts_z_px": [421, 432],
              "note": "levels 432 (underside on the posts), 439 front strip and 442 back strip (levels_px)"}

    # pivot: footprint point nearest to the camera (largest game y) of the Phase 01 footprint, x = bbox centre
    lay = json.loads((ROOT / "game/data/campus_3d/campus_layout.json").read_text(encoding="utf-8"))
    rec = next(x for x in lay["records"] if x["id"] == "building_04")
    a = math.radians(-136.33982379904756); c, s = math.cos(a), math.sin(a)
    fp = [(((x + 7.53) * 256) * c - ((z + 0.41) * 256) * s, ((x + 7.53) * 256) * s + ((z + 0.41) * 256) * c)
          for x, z in rec["footprint"]["polygons"][0]["outer"]]
    fx = [p[0] for p in fp]; fy = [p[1] for p in fp]

    geo = {
        "asset": "building_e_geometry_v01",
        "source": "ref_toae_faces.json from NewMap.glb (sha256 adf68211...), building_04 footprint, build_e_proj.py",
        "frame": "game px of gate_demo_conversion (256 px/unit, origin gate A, y down); z = height px",
        "scale_note": "1 unit = 256 px. The model's storey module is 0.125 unit = 32 px, the same as Tòa B, so heights "
                      "are kept 1:1 (owner's choice 2026-11-08: 32 px per storey like Tòa B).",
        "axes": {"long_axis_u": [round(float(eu[0]), 5), round(float(eu[1]), 5)],
                 "front_normal_v": [round(float(nv[0]), 5), round(float(nv[1]), 5)],
                 "note": "u runs north-west -> south-east along the slab; v points out of the long face that faces the "
                         "A-E courtyard (towards Tòa A). Both are visible from the game camera."},
        "levels_px": slabs,
        "floor_module": {"podium_top_px": 32, "lobby_floor_px": [32, 69], "period_px": 32, "upper_floors": 11,
                         "roof_px": 421, "floors_total": 12,
                         "note": "Slab tops at 69, 101 ... 389 (32 px), roof 421: lobby (floor 1) from 32 to 69 above a "
                                 "32 px podium reached by the external stair, then floors 2-12. Matches '12 tầng' on the "
                                 "UIT 3D site; the hall (Hội trường E) block on the roof reaches about 442."},
        "sections": secs,
        "spiral_stair": {"center_game_px": [round(cx, 1), round(cy, 1)], "radius_px": round(r, 1),
                         "top_px": round(spiral_top, 1)},
        "external_stair": stair,
        "roof_canopy": canopy,
        "roof_signs": signs,
        "footprint_layout_bbox_px": [round(min(fx), 1), round(min(fy), 1), round(max(fx), 1), round(max(fy), 1)],
        "pivot_px": [round((min(fx) + max(fx)) / 2), round(max(fy))],
        "pivot_rule": "x = footprint bbox centre, y = footprint point nearest the camera (same rule as building_sprites.json)",
        "render_sprite_px": {"size": [FRAME["canvas_px"][0] - 16, FRAME["canvas_px"][1] - 16],
                             "note": "1:1 model render without the 8 px margins"},
    }
    (HERE / "building_e_geometry_v01.json").write_text(json.dumps(geo, indent=2, ensure_ascii=False), encoding="utf-8")
    print(json.dumps({k: geo[k] for k in ("levels_px", "spiral_stair", "external_stair", "pivot_px")}))
    for k, v in secs.items():
        print(k, len(v.get("polygon", [])), "pts", "rings", len(v.get("rings", v.get("columns", []))))


if __name__ == "__main__":
    main()
