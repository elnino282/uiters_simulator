"""Code-drawn draft of the Tòa C - Tòa E link (v01): the blue canopy walkway and the stone terrace with its steps.

Geometry: ../blender/link_c_e_geometry_v01.json and link_c_e_plan_v01.png (measured from NewMap.glb), in Tòa C's facade
axes (u along C, v out of C's north face). The game ground is flat (owner, 2026-11-08): the terrace, its paths and the
two 5-step flights are a ground decal under the player; the raised parts stand on that flat ground.
- Canopy: a blue roof slab (41-45 px) on 2 x 11 thin posts at the model's 51 px pitch. The roof layer is drawn above
  the player (z_index 1, PD-027) and fades when the player is under it; every roof pixel that Tòa C or Tòa E hides from
  the camera is left out (both buildings are in the z-buffer as occluders), so the roof never covers them.
- Raised beds with collision: four low planters on the walkway, the bed on top of the retaining wall, the plaza
  planters; a thin wall edge between the canopy stair and that bed; six blue umbrellas (360 'Sân trước tòa C', owner
  2026-11-08) at the model's positions.
Colours: the 360 views 'Sân trước tòa C' (grey paving, stone benches, blue umbrellas) and the model's blue canopy.
Outputs (../export_draft/): c_e_link_roof_v01.png, c_e_link_props_v01.png + .atlas.json, c_e_link_terrace_v01.png,
c_e_link_layout_v01.json. Run from this folder:  python link_c_e_v01.py
"""
import json, math, sys
from pathlib import Path
import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
SRC = HERE.parent
ART = SRC.parent
sys.path.insert(0, str(ART / "_building_kit" / "codeart"))
from building_kit.upl_pixel import P, save, outline, hash01                # noqa: E402
from building_kit.projection import ZBuffer                                # noqa: E402
from building_kit.facade import extrude_polygon, LIGHT                     # noqa: E402
from building_kit.ramps import paint, register                             # noqa: E402
from building_kit.solids import cylinder, ccw, edge_distance               # noqa: E402
from building_kit.helpers import tones, pack, rdp                          # noqa: E402
from building_kit import canopy, terrace                                    # noqa: E402

OUT = SRC / "export_draft"
G = json.loads((SRC / "blender/link_c_e_geometry_v01.json").read_text(encoding="utf-8"))
CG = json.loads((ART / "uit_building_c_v01/blender/building_c_geometry_v01.json").read_text(encoding="utf-8"))
EG = json.loads((ART / "uit_building_e_v01/blender/building_e_geometry_v01.json").read_text(encoding="utf-8"))
EU = np.array(G["axes"]["long_axis_u"]); NV = np.array(G["axes"]["front_normal_v"])
PLAN = np.array(Image.open(SRC / "blender" / G["plan"]["file"]))
PU0, PV0 = G["plan"]["origin_uv"]
CL = {n: i for i, n in enumerate(G["plan"]["classes"])}
CAN = G["canopy"]
ROOF_Z0, ROOF_Z1 = CAN["underside_z_px"], CAN["top_z_px"]           # 41, 45.3
C_FACE_V = G["edges"]["toa_c_north_face_v"]
U_MIN = CAN["u"][0]                                                  # nothing of the link west of the canopy (Tòa E)
V_MAX = CAN["v"][1]                                                  # the canopy's north end at the campus road
BED_H, PLANTER_H, WALL_H = 6.0, 5.0, 4.0
UMB_POLE_H, UMB_Z0, UMB_Z1 = 24.0, 24.0, 28.0

register({
    "l_canopy":        {"L": "cool2", "M": "cool2", "S": "cool1"},
    "l_canopy_rib":    {"L": "cool1", "M": "cool1", "S": "ink2"},
    "l_canopy_fascia": {"L": "cool3", "M": "cool3", "S": "cool2"},
    "l_canopy_edge":   {"L": "cool3", "M": "cool2", "S": "cool1"},
    "l_post":          {"L": "n4", "M": "n3", "S": "n2"},
    "l_tread":         {"L": "n3", "M": "n3", "S": "n3"},
    "l_nosing":        {"L": "n4", "M": "n4", "S": "n4"},
    "l_shadow":        {"L": "n1", "M": "n1", "S": "n1"},
    "l_rim":           {"L": "n3", "M": "n2", "S": "n1"},
    "l_rim_top":       {"L": "n4", "M": "n4", "S": "n3"},
    "l_soil":          {"L": "earth1", "M": "earth1", "S": "earth1"},
    "l_umbrella":      {"L": "cool3", "M": "cool2", "S": "cool1"},
    "l_umbrella_pole": {"L": "n4", "M": "n3", "S": "n2"},
})


def uv(u, v):
    return tuple(EU * u + NV * v)


def poly_game(uv_pts):
    return ccw([uv(u, v) for u, v in uv_pts])


def rect_uv(u0, u1, v0, v1):
    return poly_game([(u0, v1), (u1, v1), (u1, v0), (u0, v0)])


# ---- parts --------------------------------------------------------------------------------------------------------
ROOF = rect_uv(CAN["u"][0], CAN["u"][1], C_FACE_V, CAN["v"][1])
POST_ROWS = CAN["bays"]["rows_u"]
POSTS = [uv(p["uv"][0], p["uv"][1]) for p in CAN["posts"]]


def beds():
    """(name, polygon game px, height, kind) for every raised bed / planter / wall edge."""
    out = []
    for k, p in enumerate(q for q in G["planter_boxes"] if q["area_px"] >= 500):
        out.append((f"planter_{k}", poly_game(p["uv"]), PLANTER_H))
    keep = [q for q in G["wall_bed"] if q["area_px"] >= 300 and min(u for u, _ in q["uv"]) >= U_MIN]
    for k, p in enumerate(sorted(keep, key=lambda q: -q["area_px"])):
        out.append((f"bed_{k}", poly_game(p["uv"]), BED_H))
    s0 = max(s["u"][1] for s in G["steps"] if s["u"][0] < U_MIN + 10)              # canopy stair's east end
    b0 = min(u for u, _ in max(keep, key=lambda q: q["area_px"])["uv"])            # the long bed's west end
    out.append(("wall_edge", rect_uv(s0, b0, -1064.0, -1060.0), WALL_H))
    return out


BEDS = beds()
UMBRELLAS = [(f"umbrella_{k}", uv(*u["uv"]), u["radius_px"]) for k, u in enumerate(G["umbrellas"])]


def occluders(zb):
    """Tòa C and Tòa E masses (from their measured geometry) as z-buffer occluders: pixels they win are not link art."""
    c = {"part": -9}
    for key, top in (("wings", None), ("lobby_block", None), ("west_block", None), ("stair_towers", None)):
        for r in CG[key]:
            extrude_polygon(zb, poly_game([(r["u"][0], r["v"][1]), (r["u"][1], r["v"][1]), (r["u"][1], r["v"][0]),
                                           (r["u"][0], r["v"][0])]), r.get("roof_z") or 99.0, c, kind="occ", top_kind="occ")
    extrude_polygon(zb, ccw([tuple(p) for p in EG["sections"]["podium"]["polygon"]]), EG["floor_module"]["podium_top_px"],
                    c, kind="occ", top_kind="occ")
    extrude_polygon(zb, ccw([tuple(p) for p in EG["sections"]["tower"]["polygon"]]), EG["floor_module"]["roof_px"], c,
                    z0=EG["floor_module"]["podium_top_px"], kind="occ", top_kind="occ")


def new_zb(extra=()):
    pts = np.array([p for poly in [ROOF] + [b[1] for b in BEDS] for p in poly] + [u[1] for u in UMBRELLAS] + list(extra))
    x0, y0 = math.floor(pts[:, 0].min()) - 24, math.floor(pts[:, 1].min()) - 70
    w, h = math.ceil(pts[:, 0].max()) - x0 + 24, math.ceil(pts[:, 1].max()) - y0 + 24
    return ZBuffer(w, h, x0, y0)


def render_roof():
    zb = new_zb()
    occluders(zb)
    canopy.roof_slab(zb, ROOF, ROOF_Z0, ROOF_Z1, {"part": 1}, kind="l_edge", top_kind="l_roof")
    out = np.zeros(zb.sid.shape, np.uint8)
    nx, ny = zb.field("nx", 0.0), zb.field("ny", 0.0)
    tone = tones(nx, ny)
    v = zb.wx * NV[0] + zb.wy * NV[1]
    u = zb.wx * EU[0] + zb.wy * EU[1]
    top = zb.kind_mask("l_roof")
    s = CAN["v"][1] - v                                                # distance along the walkway from its north end
    p0 = CAN["v"][1] - CAN["posts"][0]["uv"][1]
    canopy.paint_roof(out, top, s, tone, CAN["bays"]["pitch_px"], offset=p0, prefix="l_canopy")
    # Crisp architectural standing seam & lit panel highlight along long u center ridge
    mid_u = (CAN["u"][0] + CAN["u"][1]) / 2.0
    ridge = top & (np.abs(u - mid_u) < 1.2)
    out[ridge] = P["cool3"]
    # Subtle longitudinal panel seam lines every ~14 px across width
    seam_u = top & (np.mod(np.floor(u - CAN["u"][0]), 14) == 0) & ~ridge
    out[seam_u] = P["cool1"]
    edge = zb.kind_mask("l_edge")
    paint(out, edge, "l_canopy_edge", tone)
    paint(out, edge & (zb.wz < ROOF_Z0 + 1.5), "l_canopy_rib", tone)
    # 1 px overhang shadow lip right under canopy fascia top
    paint(out, edge & (zb.wz >= ROOF_Z1 - 1.2), "l_canopy_fascia", tone)
    d = edge_distance(zb.wx, zb.wy, ROOF)
    out[top & (d < 1.2)] = P["cool3"]                                  # lit rim along the roof edges
    out[top & (d >= 1.2) & (d < 2.2) & ((nx * LIGHT[0] + ny * LIGHT[1]) < 0)] = P["cool1"]
    e = zb.depth_edges(3.0, group=zb.field("part", -1).astype(int))
    out[e & (top | edge)] = P["ink2"]
    return zb, out


def render_props():
    """Posts, beds and umbrellas, each its own part id; returns zb, image and part -> name."""
    zb = new_zb()
    occluders(zb)
    names = {}
    pid = 100
    for k, p in enumerate(POSTS):
        canopy.posts(zb, [p], 2.0, 0.0, ROOF_Z0, {"part": pid}, kind="l_post")
        names[pid] = f"post_{k:02d}"; pid += 1
    for name, poly, h in BEDS:
        terrace.raised_bed(zb, poly, h, {"part": pid}, kind="l_bed", top_kind="l_bed_top")
        names[pid] = name; pid += 1
    for name, c, r in UMBRELLAS:
        cylinder(zb, c, 1.0, 0.0, UMB_POLE_H, "l_pole", {"part": pid}, sides=8)
        cylinder(zb, c, r, UMB_Z0, UMB_Z1, "l_umb", {"part": pid}, sides=24, top_kind="l_umb_top")
        names[pid] = name; pid += 1
    out = np.zeros(zb.sid.shape, np.uint8)
    nx, ny = zb.field("nx", 0.0), zb.field("ny", 0.0)
    tone = tones(nx, ny)
    paint(out, zb.kind_mask("l_post"), "l_post", tone)
    out[zb.kind_mask("l_post_top")] = P["n4"]
    bed_top = zb.kind_mask("l_bed_top")
    dist = np.full(out.shape, np.inf)
    for _, poly, _ in BEDS:
        dist = np.minimum(dist, edge_distance(zb.wx, zb.wy, poly))
    # Calm noisy 45% single-pixel planter soil static into soft clustered 2 px foliage tufts
    terrace.paint_bed(out, zb.kind_mask("l_bed"), bed_top, dist, tone, rim=1.5, prefix="l", plants=None)
    soil = bed_top & (dist >= 1.5)
    tuft2 = hash01(np.floor(zb.wx / 2), np.floor(zb.wy / 2), 3) < 0.34
    tuft3 = hash01(np.floor(zb.wx / 3), np.floor(zb.wy / 3), 8) < 0.14
    out[soil & tuft2] = P["veg2"]
    out[soil & tuft3] = P["veg3"]
    # Inner curb crease shadow along planter soil rim
    out[soil & (dist < 2.5)] = P["veg1"]
    paint(out, zb.kind_mask("l_pole"), "l_umbrella_pole", tone)
    umb = zb.kind_mask("l_umb")
    paint(out, umb, "l_umbrella", tone)
    top = zb.kind_mask("l_umb_top")
    ang = np.zeros(out.shape)
    for _, c, r in UMBRELLAS:
        dx, dy = zb.wx - c[0], zb.wy - c[1]
        rr = np.hypot(dx, dy)
        ang = np.where(rr <= r + 1, np.degrees(np.arctan2(dy, dx)), ang)
        lit = (dx * LIGHT[0] + dy * LIGHT[1]) / max(r, 1)
        in_u = top & (rr <= r + 1)
        out[in_u] = np.where(lit[in_u] > 0.20, P["cool3"], np.where(lit[in_u] > -0.35, P["cool2"], P["cool1"]))
        out[in_u & (rr < 1.6)] = P["n4"]                             # umbrella center finial cap
    out[top & (np.mod(np.floor(ang / 45.0), 2) == 0) & (out == P["cool2"])] = P["cool1"]      # canopy panels
    e = zb.depth_edges(3.0, group=zb.field("part", -1).astype(int))
    out[e & (zb.field("part", -1) >= 100)] = P["ink2"]
    out[zb.field("part", -1) < 100] = 0                                 # occluders are not art
    return zb, out, names


def terrace_decal():
    """Ground decal in game px (z = 0): walkway, verge, steps, paths, lawn, plaza, curbs, bed soil."""
    corners = []
    ys, xs = np.nonzero(PLAN)
    for x, y in ((xs.min(), ys.min()), (xs.max(), ys.min()), (xs.min(), ys.max()), (xs.max(), ys.max())):
        corners.append(uv(x + PU0, y + PV0))
    corners = np.array(corners)
    x0, y0 = math.floor(corners[:, 0].min()) - 2, math.floor(corners[:, 1].min()) - 2
    W, H = math.ceil(corners[:, 0].max()) - x0 + 3, math.ceil(corners[:, 1].max()) - y0 + 3
    yy, xx = np.mgrid[0:H, 0:W]
    gx, gy = xx + x0 + 0.5, yy + y0 + 0.5
    u, v = gx * EU[0] + gy * EU[1], gx * NV[0] + gy * NV[1]
    iu, iv = np.floor(u - PU0).astype(int), np.floor(v - PV0).astype(int)
    ok = (iu >= 0) & (iu < PLAN.shape[1]) & (iv >= 0) & (iv < PLAN.shape[0])
    lab = np.zeros(u.shape, np.uint8)
    lab[ok] = PLAN[iv[ok], iu[ok]]
    lab[(u < U_MIN) | (v > V_MAX) | (v < C_FACE_V)] = 0
    a = np.zeros(u.shape, np.uint8)
    M = lambda *names: np.isin(lab, [CL[n] for n in names])
    terrace.paint_pavers(a, M("walkway"), u, v, 8, "n3", "n2", seed=5)
    a[M("verge", "lawn", "bed", "planter_soil")] = P["veg2"]
    tuft_l = hash01(np.floor(gx / 2), np.floor(gy / 2), 6) < 0.055
    a[M("verge", "lawn") & tuft_l & (np.mod(np.floor(gx + gy), 2) == 0)] = P["veg3"]
    terrace.paint_pavers(a, M("path"), u, v, 6, "n3", "n2", stagger=True, seed=7)
    terrace.paint_pavers(a, M("plaza"), u, v, 12, "n4", "n3", seed=9)
    a[M("curb", "planter_curb")] = P["n4"]
    st = M("steps")
    edges = sorted({t["v"][0] for s in G["steps"] for t in s["treads"]} | {s["v"][1] for s in G["steps"]})
    tone = np.full(u.shape, "M")
    terrace.paint_treads(a, st, v, edges, tone, prefix="l")
    # edges between ground classes: a 1 px ink2 line where paving meets lawn, so the shapes read
    solid = lab > 0
    diff = np.zeros(lab.shape, bool)
    diff[1:] |= (lab[1:] != lab[:-1]) & solid[1:] & solid[:-1]
    diff[:, 1:] |= (lab[:, 1:] != lab[:, :-1]) & solid[:, 1:] & solid[:, :-1]
    a[diff & ~st & M("plaza", "path", "walkway")] = P["n1"]
    return a, (x0, y0)


def crop(img, zb_or_origin, mask=None):
    m = img > 0 if mask is None else mask
    ys, xs = np.nonzero(m)
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    a = np.where(m, img, 0)[y0:y1, x0:x1].astype(np.uint8)
    ox, oy = zb_or_origin
    return a, (int(ox + x0), int(oy + y0))


def front_most(poly):
    p = max(poly, key=lambda q: q[1])
    return [int(round(p[0])), int(round(p[1]))]


def main():
    layout = {"asset": "c_e_link_layout_v01", "frame": "game px (gate_demo_conversion)", "decision": "PD-027",
              "geometry": "../blender/link_c_e_geometry_v01.json", "nodes": []}

    # roof
    zb, img = render_roof()
    roof, tl = crop(outline(img), (zb.x0, zb.y0), mask=outline(img) > 0)
    save(roof, OUT / "c_e_link_roof_v01.png")
    layout["roof"] = {"texture": "c_e_link_roof_v01.png", "node_pos_game_px": list(tl), "z_index": 1,
                      "fade_area_game_px": [[round(x, 1), round(y, 1)] for x, y in ROOF],
                      "faded_alpha": 0.35, "fade_seconds": 0.2,
                      "note": "roof slab 41-45 px over the walkway; pixels hidden by Tòa C / Tòa E are left out"}

    # props atlas: one region per post / bed / umbrella, each at its front-most ground point
    zb, img, names = render_props()
    full = outline(img)
    part = zb.field("part", -1).astype(int)
    lab = np.where(img > 0, part, -1)
    ring = (full > 0) & (img == 0)
    for dx, dy in ((-1, 0), (1, 0), (0, 1), (0, -1)):                   # outline pixels join their neighbour's part
        nb = np.roll(np.roll(lab, dy, 0), dx, 1)
        take = ring & (lab < 0) & (nb >= 100)
        lab[take] = nb[take]
    regions, nodes = {}, {}
    polys = {f"post_{k:02d}": [(p[0] - 2, p[1] - 2), (p[0] + 2, p[1] - 2), (p[0] + 2, p[1] + 2), (p[0] - 2, p[1] + 2)]
             for k, p in enumerate(POSTS)}
    polys.update({n: poly for n, poly, _ in BEDS})
    for n, c, r in UMBRELLAS:
        polys[n] = [(c[0] - 2, c[1] - 2), (c[0] + 2, c[1] - 2), (c[0] + 2, c[1] + 2), (c[0] - 2, c[1] + 2)]
    hidden = []
    for pid, n in names.items():
        pivot = front_most(polys[n]) if not n.startswith(("post", "umbrella")) else \
            [int(round(polys[n][2][0] - 2)), int(round(polys[n][2][1]))]
        part_img = np.where(lab == pid, full, 0)
        if not part_img.any():                       # wholly behind Tòa E's tower: collision only, no sprite
            hidden.append(n)
            nodes[n] = (pivot, None)
            continue
        a, (ax, ay) = crop(part_img, (zb.x0, zb.y0))
        regions[n] = a
        nodes[n] = (pivot, (ax, ay))
    # Preserve exact c_e_link_props_v01.atlas.json region coordinates & dimensions
    approved = json.loads((OUT / "c_e_link_props_v01.atlas.json").read_text(encoding="utf-8"))
    old_regions = {n: r["region"] for n, r in approved["regions"].items()}
    atlas = np.zeros((approved["size"][1], approved["size"][0]), np.uint8)
    rects = {}
    for n, patch in regions.items():
        rx, ry, rw, rh = old_regions[n]
        assert patch.shape[1] == rw and patch.shape[0] == rh, f"LinkCE prop {n} shape changed {patch.shape[::-1]} != {(rw, rh)}"
        atlas[ry:ry + rh, rx:rx + rw] = patch
        rects[n] = [rx, ry, rw, rh]
    size = save(atlas, OUT / "c_e_link_props_v01.png")
    pub_dir = ART.parent / "assets/campus/c_e_link"
    save(roof, pub_dir / "c_e_link_roof_v01.png")
    save(atlas, pub_dir / "c_e_link_props_v01.png")
    meta = {"asset": "c_e_link_props_v01", "texture": "c_e_link_props_v01.png", "size": list(size), "regions": {}}
    for n in sorted(nodes):
        pivot, tl_ = nodes[n]
        col = [[round(x - pivot[0], 1), round(y - pivot[1], 1)] for x, y in polys[n]]
        entry = {"region": rects.get(n), "node_pos_game_px": pivot, "z_index": 0, "collision_polygon_local": col}
        if tl_ is None:
            entry["hidden_by"] = "Tòa E (the tower stands between this part and the camera)"
        else:
            entry["offset"] = [tl_[0] - pivot[0], tl_[1] - pivot[1]]
        meta["regions"][n] = entry
    meta["hidden"] = hidden
    (OUT / "c_e_link_props_v01.atlas.json").write_text(json.dumps(meta, indent=2, ensure_ascii=False), encoding="utf-8")

    # terrace decal
    dec, tl = terrace_decal()
    a, tl = crop(dec, tl)
    save(a, OUT / "c_e_link_terrace_v01.png")
    save(a, ART.parent / "assets/campus/c_e_link/c_e_link_terrace_v01.png")
    layout["terrace"] = {"texture": "c_e_link_terrace_v01.png", "node_pos_game_px": list(tl), "z_index": -4,
                         "note": "flat ground decal (walkable, nothing blocks); under the C and E aprons (z -3)"}
    layout["steps"] = G["steps"]
    layout["edges"] = G["edges"]
    (OUT / "c_e_link_layout_v01.json").write_text(json.dumps(layout, indent=2, ensure_ascii=False), encoding="utf-8")
    print("roof", roof.shape[::-1], "props atlas", size, len(regions), "terrace", a.shape[::-1])


if __name__ == "__main__":
    main()
