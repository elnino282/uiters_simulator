"""Code-drawn draft of Nhà ăn (v01): building base + upper, the covered walkway (roof, arch legs), the entrance easel,
footprint and landmarks.

Geometry: ../blender/canteen_geometry_v01.json (measured from NewMap.glb in uit_canteen_v01.blend), game px.
- Building: the Phase 01 footprint of building_05 with its two drum arcs replaced by the fitted circles (large r 128.7,
  small r 78.9). Two storeys: plinth 0-7 px, ground-floor glass 14-31, floor ledge 38-41, upper glass 49-65, ledge
  73-76, parapet to 91, flat roof. Glass bands where the model has glass (plan distance < 1.6 px). The ledges are
  drawn as 2 px white louvre fins (photo), the parapet as a third fin band.
- Covered walkway (owner, 2026-11-09): the model's plan and height (264 x 52.5 px, crown 29.7 px, arches at the model's
  rib lines) with the 360 photo's form: round red arches whose legs reach the ground, white sheets from 10 px up.
  The entrance point is at its outer (south-east) end, by the steps; the real door at the inner end is hidden from the
  game camera by the large drum (owner, 2026-11-09).
- Railing: white, 7 px, along the outer edge of the paved ring in front of the drums (photo); in the base layer.
Colours: 360 'Trước nhà phục vụ sinh viên' (light-blue walls, white fins and railing, glass with white blinds, red
arches, white sheets) and the model's apricot roof.
Run from this folder:  python building_canteen_v01.py   -> ../export_draft/, ../review/ (layers sheet)
"""
import json, math, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
SRC = HERE.parent
sys.path.insert(0, str(SRC.parent / "_building_kit" / "codeart"))
from building_kit.upl_pixel import P, ROOT, save, to_rgba, hash01, outline   # noqa: E402
from building_kit.projection import ZBuffer                                # noqa: E402
from building_kit.facade import extrude_polygon, arc_points, facade_s, LIGHT  # noqa: E402
from building_kit.ramps import paint, register                             # noqa: E402
from building_kit.solids import box, ccw, edge_distance                    # noqa: E402
from building_kit.helpers import tones, split, rdp, pack                   # noqa: E402
from building_kit.louver import paint_louvers                              # noqa: E402
from building_kit import awning, easel                                     # noqa: E402

OUT, REV = SRC / "export_draft", SRC / "review"
G = json.loads((SRC / "blender/canteen_geometry_v01.json").read_text(encoding="utf-8"))
PIVOT = G["pivot_px"]
DRUMS = {k: (np.array(v["centre"]), v["radius"]) for k, v in G["drums"].items()}
ST = G["storeys"]
PLINTH, GLASS1, LEDGE1, GLASS2, LEDGE2, ROOF_Z = 7.0, (14, 31), (38.0, 41.5), (49, 65), (73.0, 76.5), 91.0
PARAPET = (88.0, 91.0)
FIN_OUT = 2.0
BASE_TOP = 12.0
RING_W = 20.0                       # paved ring round the building (model context: ~20 px), railing on its outer edge
RAIL_H = 7.0
WK = G["covered_walkway"]
A = np.array(WK["inner_end_px"]); AX = np.array(WK["axis_out"]); AX /= np.linalg.norm(AX)
NV = np.array([-AX[1], AX[0]])
LEN, WID, CROWN = WK["length_px"], WK["width_px"], WK["roof_z"][1]
Z_EDGE = 10.0                       # the sheets start 10 px up (photo); below, the arches stand open
STEP_RUN, STEP_N = 12.0, 3          # steps beyond the outer end, down to the pavement (photo: three granite steps)
SATELLITE_NOTE = ("Esri satellite view (viewed only, 2026-11-09): the drum-shaped roof and the long covered walkway "
                  "on the north-east side agree with the Phase 01 footprint and the model. The footprint is the Phase 01 "
                  "layout's (building_05); the drum arcs are fitted circles (max error 1.1 px).")

register({
    "c_wall":       {"L": "cool3", "M": "cool3", "S": "cool2"},
    "c_plinth":     {"L": "n3", "M": "n3", "S": "n2"},
    "c_glass":      {"L": "cool1", "M": "cool1", "S": "ink2"},
    "c_glass_hi":   {"L": "cool2", "M": "cool2", "S": "cool1"},
    "c_frame":      {"L": "n4", "M": "n4", "S": "n3"},
    "c_blind":      {"L": "n4", "M": "n4", "S": "n3"},
    "c_blind_gap":  {"L": "n3", "M": "n3", "S": "n2"},
    "c_fin":        {"L": "n4", "M": "n4", "S": "n3"},
    "c_fin_gap":    {"L": "n3", "M": "n2", "S": "n2"},
    "c_fin_frame":  {"L": "n4", "M": "n4", "S": "n3"},
    "c_awning":     {"L": "n4", "M": "n4", "S": "n3"},
    "c_awning_under": {"L": "n3", "M": "n2", "S": "n2"},
    "c_awning_arch": {"L": "warm2", "M": "warm2", "S": "warm1"},
    "c_awning_purlin": {"L": "warm2", "M": "warm2", "S": "warm1"},
    "c_cheek":      {"L": "n3", "M": "n2", "S": "n1"},
    "c_easel":      {"L": "n4", "M": "n4", "S": "n3"},
    "c_easel_leg":  {"L": "earth2", "M": "earth2", "S": "earth1"},
})


# ---- plan ---------------------------------------------------------------------------------------------------------
def footprint_game():
    lay = json.loads((ROOT / "game/data/campus_3d/campus_layout.json").read_text(encoding="utf-8"))
    rec = next(x for x in lay["records"] if x["id"] == "building_05")
    a = math.radians(-136.33982379904756); c, s_ = math.cos(a), math.sin(a)
    return [(((x + 7.53) * 256) * c - ((z + 0.41) * 256) * s_, ((x + 7.53) * 256) * s_ + ((z + 0.41) * 256) * c)
            for x, z in rec["footprint"]["polygons"][0]["outer"]]


def walls_polygon():
    """Footprint with each drum run (>= 4 vertices within 2.5 px of a fitted circle) replaced by the circle's arc."""
    fp = footprint_game()
    lab = []
    for p in fp:
        hit = None
        for k, (c, r) in DRUMS.items():
            if abs(math.hypot(p[0] - c[0], p[1] - c[1]) - r) < 2.5:
                hit = k
        lab.append(hit)
    n = len(fp)
    start = next(i for i in range(n) if lab[i] != lab[i - 1])           # begin at a run boundary
    runs, cur = [], [start]
    for k in range(1, n):
        i = (start + k) % n
        if lab[i] == lab[cur[-1]]:
            cur.append(i)
        else:
            runs.append(cur); cur = [i]
    runs.append(cur)
    out = []
    for run in runs:
        key = lab[run[0]]
        pts = [fp[i] for i in run]
        if key is not None and len(run) >= 4:
            c, r = DRUMS[key]
            ang = np.unwrap([math.atan2(p[1] - c[1], p[0] - c[0]) for p in pts])
            out += arc_points(c, r, math.degrees(ang[0]), math.degrees(ang[-1]), step=3.0)
        else:
            out += rdp(pts, 2.0) if len(pts) > 2 else pts
    clean = [out[0]]
    for p in out[1:]:
        if math.hypot(p[0] - clean[-1][0], p[1] - clean[-1][1]) > 0.6:
            clean.append(p)
    return ccw(clean)


def offset_polygon(pts, d):
    """Miter offset of a counter-clockwise (screen) polygon by d px outwards (outward = right of each edge)."""
    out = []
    m = len(pts)
    for i in range(m):
        p0, p1, p2 = np.array(pts[i - 1]), np.array(pts[i]), np.array(pts[(i + 1) % m])
        n1 = np.array([-(p1 - p0)[1], (p1 - p0)[0]]); n1 /= np.linalg.norm(n1)
        n2 = np.array([-(p2 - p1)[1], (p2 - p1)[0]]); n2 /= np.linalg.norm(n2)
        k = 1.0 + float(n1 @ n2)
        v = (n1 + n2) / max(k, 0.3)
        out.append(tuple(p1 + v * d))
    return out


WALLS = walls_polygon()
RING = offset_polygon(WALLS, RING_W)


def wk(s, t):
    """Walkway point at distance s from the inner end, cross position t (-1 .. 1, +1 = south-west side)."""
    return tuple(A + AX * s + NV * t * WID / 2)


RIBS = []                           # model rib lines; of two closer than 20 px the one nearer the end is kept
for u in WK["rib_u_px"]:
    s = round(min(max(u + LEN / 2, 1.0), LEN - 1.0), 1)
    if RIBS and s - RIBS[-1] < 20:
        RIBS[-1] = s if s > LEN / 2 else RIBS[-1]
    else:
        RIBS.append(s)
WALKWAY = ccw([wk(0, -1), wk(LEN, -1), wk(LEN, 1), wk(0, 1)])
EASEL = {"s": LEN - 5.0, "t": -0.62, "w": 9.0, "h": 7.0, "top": 17.0}
CHEEKS = [ccw([wk(LEN, t0), wk(LEN + STEP_RUN, t0), wk(LEN + STEP_RUN, t1), wk(LEN, t1)])
          for t0, t1 in ((-1.0 - 6 / WID * 2, -1.0), (1.0, 1.0 + 6 / WID * 2))]
CHEEK_H = 5.0


def building_occluder(zb):
    extrude_polygon(zb, WALLS, ROOF_Z, {"part": -9}, kind="occ", top_kind="occ")


def canvas_for(pts, up=ROOF_Z, pad=14):
    pts = np.array(pts)
    x0 = math.floor(pts[:, 0].min()) - pad
    y0 = math.floor(pts[:, 1].min() - up) - pad
    return ZBuffer(math.ceil(pts[:, 0].max()) - x0 + pad, math.ceil(pts[:, 1].max()) - y0 + pad, x0, y0)


# ---- building -----------------------------------------------------------------------------------------------------
def build():
    zb = canvas_for(RING)
    extrude_polygon(zb, WALLS, ROOF_Z, {"part": 0}, kind="wall", top_kind="roof")
    fins = offset_polygon(WALLS, FIN_OUT)
    for k, (z0, z1) in enumerate((LEDGE1, LEDGE2, PARAPET)):
        extrude_polygon(zb, fins, z1, {"part": 1 + k}, z0=z0, kind="fin", top_kind="fin_top")
    return zb


def glass_mask(zb, wall):
    gx, gy, z = zb.wx[wall], zb.wy[wall], zb.wz[wall]
    hit = np.zeros(gx.shape, bool)
    for x0, y0, x1, y1, z0, z1 in G["glass_segments"]["items"]:
        dx, dy = x1 - x0, y1 - y0
        L2 = dx * dx + dy * dy or 1e-9
        t = np.clip(((gx - x0) * dx + (gy - y0) * dy) / L2, 0, 1)
        d = np.hypot(gx - (x0 + t * dx), gy - (y0 + t * dy))
        hit |= (d < 1.6) & (z >= math.floor(z0)) & (z < math.ceil(z1))
    out = np.zeros(wall.shape, bool)
    out[wall] = hit
    return out


def _smooth_glass_s(zb, wall, fallback_s):
    """Smooth arc-length coordinate on curved drums so window mullions stay uniform around bends."""
    gx, gy = zb.wx[wall], zb.wy[wall]
    out = fallback_s[wall].copy()
    for name, off in (("large", 0.0), ("small", 500.0)):
        c, r = DRUMS[name]
        dist = np.hypot(gx - c[0], gy - c[1])
        m = np.abs(dist - r) < 4.5
        if m.any():
            ang = np.arctan2(gy[m] - c[1], gx[m] - c[0])
            out[m] = off + r * ang
    res = np.zeros_like(fallback_s)
    res[wall] = out
    return res


def shade(zb: ZBuffer) -> np.ndarray:
    from building_kit.solids import inside
    out = np.zeros(zb.sid.shape, np.uint8)
    z = zb.wz
    zf = np.floor(z)
    nx, ny = zb.field("nx", 0.0), zb.field("ny", 0.0)
    tone = tones(nx, ny)
    s = facade_s(zb)

    wall = zb.kind_mask("wall")
    paint(out, wall, "c_wall", tone)
    paint(out, wall & (z < PLINTH), "c_plinth", tone)
    out[wall & (zf == PLINTH - 1)] = P["n4"]                                    # plinth cap
    # Cast 1 px overhang shadows beneath LEDGE1 and LEDGE2 (architectural depth separation)
    for z0, _ in (LEDGE1, LEDGE2):
        under_ledge = wall & (zf == math.floor(z0) - 1)
        out[under_ledge & (tone != "S")] = P["cool2"]
        out[under_ledge & (tone == "S")] = P["cool1"]

    glass = glass_mask(zb, wall)
    gs = _smooth_glass_s(zb, wall, s)
    # Clean uniform 8 px bay grid along smoothed arc coordinate
    bay_u = np.mod(gs, 8.0)
    for (g0, g1), blind_h in ((GLASS1, 6), (GLASS2, 5)):
        band = glass & (z >= g0) & (z < g1)
        # Deep glass base + upper-left specular glint cluster per pane
        out[band & (tone != "S")] = P["cool1"]
        out[band & (tone == "S")] = P["ink2"]
        glint = band & (zf >= g0 + 2) & (zf < g0 + blind_h - 1) & (
            ((bay_u >= 1.8) & (bay_u < 3.6) & (zf >= g0 + 4))
            | ((bay_u >= 3.0) & (bay_u < 4.5) & (zf == g0 + 3))
        )
        out[glint & (tone != "S")] = P["cool2"]
        out[glint & (tone == "S")] = P["cool1"]

        # Uniform architectural venetian blinds inside upper glass half (no noisy hash jumps)
        blind_top = g1 - 1
        blind_bot = g1 - blind_h
        blind = band & (zf >= blind_bot) & (zf < blind_top)
        paint(out, blind, "c_blind", tone)
        paint(out, blind & (np.mod(zf, 2) == 1), "c_blind_gap", tone)
        # 1 px cast recess shadow immediately beneath the blinds onto the dark lower glass
        recess = band & (zf == blind_bot - 1)
        out[recess] = P["ink2"]

        # Crisp connected transom header, sill, and full-height vertical mullions every 8 px
        mullion = band & ((bay_u < 1.1) | (bay_u >= 7.2))
        paint(out, mullion, "c_frame", tone)
        out[mullion & (tone == "S")] = P["n2"]
        # Continuous sill and transom bar
        top_bar = band & (zf == g1 - 1)
        bot_sill = band & (zf == g0)
        paint(out, top_bar, "c_frame", tone)
        paint(out, bot_sill, "c_frame", tone)
        out[bot_sill & (tone != "S")] = P["n4"]
        out[top_bar & (tone == "S")] = P["n3"]

    # Smooth unbroken architectural floor fascia ledges & parapet (eliminates dotted pitch=2 louvre noise)
    fin = zb.kind_mask("fin")
    for z0, z1 in (LEDGE1, LEDGE2, PARAPET):
        band = fin & (z >= z0) & (z < z1)
        upper_lip = band & (z >= z0 + 1.5)
        lower_lip = band & ~upper_lip
        out[upper_lip & (tone != "S")] = P["n4"]
        out[upper_lip & (tone == "S")] = P["n3"]
        out[lower_lip & (tone != "S")] = P["n3"]
        out[lower_lip & (tone == "S")] = P["n2"]
    ft = zb.kind_mask("fin_top")
    out[ft & (tone != "S")] = P["n4"]
    out[ft & (tone == "S")] = P["n3"]

    # Flat roof deck: remove dotted grid and speckles; keep clean warm roof field with restrained NW inner shadow & coping
    roof = zb.kind_mask("roof")
    d = edge_distance(zb.wx, zb.wy, WALLS)
    gx, gy = zb.wx, zb.wy
    out[roof] = P["earth4"]

    # Ray-tested inner parapet shadow from upper-left sunlight (-0.62, -0.78)
    parapet_crevice = np.zeros(roof.shape, bool)
    if roof.any():
        ry, rx = np.nonzero(roof)
        rwx, rwy = gx[ry, rx], gy[ry, rx]
        # Pixels whose step toward upper-left exits WALLS lie under inner NW parapet shadow
        in_lit_outer = inside(rwx + 5.5 * LIGHT[0], rwy + 5.5 * LIGHT[1], WALLS)
        in_close = inside(rwx + 3.2 * LIGHT[0], rwy + 3.2 * LIGHT[1], WALLS)
        parapet_crevice[ry, rx] = ~in_lit_outer
        deep_sh = roof.copy(); deep_sh[:] = False
        deep_sh[ry, rx] = ~in_close
        out[roof & parapet_crevice & (d >= 2.0)] = P["earth3"]
        out[roof & deep_sh & (d >= 2.0) & (d < 3.6)] = P["earth2"]
    # Restrained architectural inset roof-membrane reveal following the organic drum & wing contour (no dotted grid)
    out[roof & (d >= 3.6) & (d < 4.8) & ~parapet_crevice] = P["earth3"]
    out[roof & (d >= 22.0) & (d < 23.0)] = P["earth3"]
    out[roof & (d >= 64.0) & (d < 65.0)] = P["earth3"]

    # 2 px clean parapet coping (light cream with subtle stone coping joints every 16 px)
    coping = roof & (d < 2.0)
    out[coping] = P["n4"]
    coping_shade = coping & ~parapet_crevice
    out[coping_shade & ((np.mod(np.floor(gx + gy), 16) == 0))] = P["n3"]
    # Subtle 1 px SE coping edge contrast where roof slab drops inside coping
    out[roof & (d >= 2.0) & (d < 2.8) & ~parapet_crevice] = P["earth3"]

    # Fill strictly interior ZBuffer gaps inside fins/ledges only (where all 4 neighbors are already painted),
    # without adding stray opaque pixels along curved exterior parapet boundaries.
    empty = (out == 0) & (zb.sid < 0)
    solid_n4 = (out == P["n4"]) | (out == P["n3"])
    up_n = np.roll(solid_n4, 1, 0) & np.roll(solid_n4, -1, 0) & (np.roll(out, 1, 1) > 0) & (np.roll(out, -1, 1) > 0)
    out[empty & up_n] = P["n3"]

    # Keep structural depth corners and original exterior fin silhouette edges (so upper_c10/c28 outer rims stay intact)
    part = zb.field("part", -1).astype(int)
    e = zb.depth_edges(3.0, group=part)
    structural = (wall & (z < ROOF_Z - 3.5)) | ((zb.kind_mask("fin") | zb.kind_mask("fin_top")) & (zb.field("part", -1) >= 1))
    # Inside horizontal front ledges, suppress noisy dark fin depth marks where fin already transitions cleanly to n4/n3
    fin_interior = (zb.kind_mask("fin") | zb.kind_mask("fin_top")) & (np.roll(out, 1, 1) > 0) & (np.roll(out, -1, 1) > 0)
    out[e & structural & ~fin_interior] = P["ink2"]
    return out


def railing(zb, img):
    """Smooth white railing along the paved ring, keeping exact pre-1C picket coordinates/silhouette (0 alpha diff)."""
    front_y = min(c[1] for c, _ in DRUMS.values()) - 10
    walk = Image.new("1", (zb.w, zb.h), 0)
    ImageDraw.Draw(walk).polygon([(x - zb.x0, y - zb.y0) for x, y in offset_polygon(WALKWAY, 6)], fill=1)
    walk = np.array(walk, bool)
    m = len(RING)
    drawn = 0
    for i in range(m):
        p, q = np.array(RING[i]), np.array(RING[(i + 1) % m])
        L = float(np.hypot(*(q - p)))
        n = np.array([-(q - p)[1], (q - p)[0]]) / max(L, 1e-9)
        if n[1] < 0.15 or min(p[1], q[1]) < front_y:
            continue
        t_mode = tones(np.array(n[0]), np.array(n[1]))
        rail_hi = P["n4"] if t_mode != "S" else P["n3"]
        picket_col = P["n4"] if t_mode == "L" else P["n3"]
        for k in range(int(L * 2) + 1):
            g = p + (q - p) * k / max(L * 2, 1)
            x, y = int(math.floor(g[0] - zb.x0)), int(math.floor(g[1] - zb.y0))
            if not (0 <= x < zb.w and 0 <= y - RAIL_H < zb.h) or walk[y, x]:
                continue
            col = int(math.floor(g[0]))
            img[y - int(RAIL_H), x] = rail_hi
            img[y - int(RAIL_H) + 1, x] = P["n2"]
            img[y - 3, x] = rail_hi if img[y - 3, x] != P["ink2"] else img[y - 3, x]
            if col % 3 == 0:
                for yy in range(y - int(RAIL_H) + 2, y + 1):
                    if yy != y - int(RAIL_H) + 1 and yy != y - 3:
                        img[yy, x] = picket_col
            drawn += 1
    return drawn


def render():
    zb = build()
    img = shade(zb)
    full, base, upper = split(zb, img, BASE_TOP, upper_kinds=("roof", "fin", "fin_top"))
    rail = np.zeros_like(img)
    railing(zb, rail)                                     # the railing stands in front of the walls it overlaps
    ring = (outline(rail) > 0) & (rail == 0) & (full == 0)  # its outline only where nothing else is drawn
    base = np.where((rail > 0) & (upper == 0), rail, base)
    base = np.where(ring, P["ink2"], base).astype(np.uint8)
    full = np.where(upper > 0, upper, base)
    ys, xs = np.nonzero(full)
    cx0, cy0, cx1, cy1 = xs.min(), ys.min(), xs.max(), ys.max()
    crop = lambda a: a[cy0:cy1 + 1, cx0:cx1 + 1].copy()
    return zb, crop(full), crop(base), crop(upper), (int(cx0), int(cy0))


# ---- walkway ------------------------------------------------------------------------------------------------------
def render_walkway_roof():
    zb = canvas_for(WALKWAY + [wk(LEN + STEP_RUN, 0)], up=CROWN + 4)
    building_occluder(zb)
    awning.sheet(zb, A, AX, LEN, WID, CROWN, Z_EDGE, {"part": 1}, kind="sheet", under_kind="sheet_under")
    awning.arches(zb, A, AX, RIBS, WID, CROWN, {"part": 10}, tube=1.5, kind="arch")
    out = np.zeros(zb.sid.shape, np.uint8)
    tone = tones(zb.field("nx", 0.0), zb.field("ny", 0.0))
    s, t = awning.coords(zb, A, AX, WID)
    arch = zb.kind_mask("arch")
    sheet_m = zb.kind_mask("sheet")
    awning.paint_awning(out, sheet_m, zb.kind_mask("sheet_under"), arch & (zb.wz >= Z_EDGE - 0.5), s, t,
                        tone, prefix="c_awning")
    # Crisp 1.5 px rib cast shadow onto white sheet panels toward (+AX) + clean arch highlights
    for rs in RIBS:
        rib_sh = sheet_m & (s > rs + 0.8) & (s <= rs + 2.4)
        out[rib_sh & (tone != "S")] = P["n3"]
        out[rib_sh & (tone == "S")] = P["n2"]
    out[arch & (zb.wz >= CROWN - 0.2) & (zb.wz >= Z_EDGE - 0.5) & (tone == "L")] = P["warm3"]
    out[sheet_m & (zb.wz < Z_EDGE + 1.2)] = P["n3"]               # sheet edge
    e = zb.depth_edges(2.8, group=zb.field("part", -1).astype(int))
    out[e & (out > 0)] = P["ink2"]
    out[zb.field("part", -1) < 0] = 0                                           # the building is only an occluder
    return zb, outline(out)


def render_legs_and_easel():
    """Arch legs below the sheet edge (one part per leg) and the easel; building as occluder. -> zb, img, part names."""
    zb = canvas_for(WALKWAY + [wk(LEN + STEP_RUN, 0)], up=CROWN + 4)
    building_occluder(zb)
    awning.arches(zb, A, AX, RIBS, WID, CROWN, {"part": 100}, tube=1.5, kind="arch")
    easel.easel_board(zb, wk(EASEL["s"], EASEL["t"]), tuple(AX), EASEL["w"], EASEL["h"], EASEL["top"], {"part": 300})
    for k, c in enumerate(CHEEKS):
        extrude_polygon(zb, c, CHEEK_H, {"part": 400 + k}, kind="cheek", top_kind="cheek_top")
    tone = tones(zb.field("nx", 0.0), zb.field("ny", 0.0))
    s, t = awning.coords(zb, A, AX, WID)
    out = np.zeros(zb.sid.shape, np.uint8)
    leg = zb.kind_mask("arch") & (zb.wz < Z_EDGE - 0.5)
    paint(out, leg, "c_awning_arch", tone)
    paint(out, zb.kind_mask("easel_front"), "c_easel", tone)
    out[zb.kind_mask("easel_front") & (np.floor(zb.wz) == EASEL["top"] - 1)] = P["n2"]      # board frame
    paint(out, zb.kind_mask("easel_back"), "c_easel_leg", tone)
    paint(out, zb.kind_mask("easel_leg") | zb.kind_mask("easel_leg_top"), "c_easel_leg", tone)
    paint(out, zb.kind_mask("cheek"), "c_cheek", tone)
    out[zb.kind_mask("cheek_top")] = P["n3"]
    part = zb.field("part", -1).astype(int)
    out[zb.depth_edges(3.0, group=part) & (part >= 400)] = P["ink2"]
    names = {}
    lab = np.full(part.shape, -1)
    for k, rs in enumerate(RIBS):
        for side, sgn in (("ne", -1), ("sw", 1)):
            pid = 1000 + k * 2 + (side == "sw")
            names[pid] = f"leg_{k:02d}_{side}"
            lab[leg & (part == 100 + k) & (np.sign(t) == sgn)] = pid
    names[300] = "easel"
    lab[(part == 300) & (out > 0)] = 300
    for k in range(len(CHEEKS)):
        names[400 + k] = ("cheek_ne", "cheek_sw")[k]
        lab[(part == 400 + k) & (out > 0)] = 400 + k
    out[lab < 0] = 0
    return zb, out, lab, names


# ---- outputs ------------------------------------------------------------------------------------------------------
def main():
    zb, full, base, upper, (cx0, cy0) = render()
    H, W = full.shape
    ox, oy = float(zb.x0 + cx0), float(zb.y0 + cy0)
    pivot_local = [PIVOT[0] - ox, PIVOT[1] - oy]
    sizes = {"base": save(base, OUT / "uit_canteen_base_v01.png"), "upper": save(upper, OUT / "uit_canteen_upper_v01.png")}

    fp = footprint_game()
    loc = [(x - ox, y - oy) for x, y in fp]
    mask = Image.new("1", (W, H), 0)
    ImageDraw.Draw(mask).polygon([(x - 0.5, y - 0.5) for x, y in loc], fill=1)
    fpa = np.where(np.array(mask, bool), P["warm2"], 0).astype(np.uint8)
    sizes["footprint"] = save(fpa, OUT / "uit_canteen_footprint_v01.png")
    simple = rdp(loc + [loc[0]], 1.5)[:-1]
    off = max(float(edge_distance(np.array([x]), np.array([y]), fp)[0]) for x, y in WALLS)
    (OUT / "uit_canteen_footprint_v01.json").write_text(json.dumps({
        "asset": "uit_canteen_footprint_v01", "canvas": [W, H], "units": "px, 1 texel = 1 game px",
        "sprite_top_left_game_px": [round(ox, 2), round(oy, 2)], "pivot_sprite_px": [round(p, 2) for p in pivot_local],
        "polygon_sprite_px": [[round(x, 1), round(y, 1)] for x, y in simple],
        "polygon_pivot_px": [[round(x - pivot_local[0], 1), round(y - pivot_local[1], 1)] for x, y in simple],
        "simplification": "Ramer-Douglas-Peucker 1.5 px of the Phase 01 footprint (campus_layout.json building_05)",
        "model_walls_max_offset_px": round(off, 1), "satellite_check": SATELLITE_NOTE}, indent=2, ensure_ascii=False),
        encoding="utf-8")

    # walkway roof (own sprite, z_index 1, fades) and the props (legs, easel)
    rzb, roof = render_walkway_roof()
    ys, xs = np.nonzero(roof)
    rtl = (int(rzb.x0 + xs.min()), int(rzb.y0 + ys.min()))
    sizes["walkway_roof"] = save(roof[ys.min():ys.max() + 1, xs.min():xs.max() + 1], OUT / "uit_canteen_walkway_roof_v01.png")
    pzb, pimg, lab, names = render_legs_and_easel()
    full_p = outline(pimg)
    ring = (full_p > 0) & (pimg == 0)
    for dx, dy in ((-1, 0), (1, 0), (0, 1), (0, -1)):
        nb = np.roll(np.roll(lab, dy, 0), dx, 1)
        take = ring & (lab < 0) & (nb >= 0)
        lab[take] = nb[take]
    regions, props = {}, {}
    for pid, n in names.items():
        a = np.where(lab == pid, full_p, 0)
        if not a.any():
            props[n] = {"hidden_by": "the large drum"}
            continue
        ys, xs = np.nonzero(a)
        regions[n] = a[ys.min():ys.max() + 1, xs.min():xs.max() + 1].astype(np.uint8)
        tl = (int(pzb.x0 + xs.min()), int(pzb.y0 + ys.min()))
        if n == "easel":
            g = wk(EASEL["s"], EASEL["t"])
        elif n.startswith("cheek"):
            g = max(CHEEKS[0 if n == "cheek_ne" else 1], key=lambda q: q[1])       # front-most ground point
        else:
            k, side = int(n[4:6]), n[7:]
            g = wk(RIBS[k], -1.0 if side == "ne" else 1.0)
        pivot = [int(round(g[0])), int(round(g[1]))]
        props[n] = {"node_pos_game_px": pivot, "offset": [tl[0] - pivot[0], tl[1] - pivot[1]], "z_index": 0}
    atlas, rects = pack(regions, min_width=128)
    sizes["walkway_props"] = save(atlas, OUT / "uit_canteen_walkway_props_v01.png")
    for n, r in rects.items():
        props[n]["region"] = r

    def point(gxy, tag, z=0.0, **kw):
        gx, gy = gxy
        return dict(id=tag, game_px=[round(gx, 1), round(gy, 1)], height_px=round(z, 1),
                    sprite_px=[round(gx - ox, 1), round(gy - z - oy, 1)],
                    pivot_px=[round(gx - PIVOT[0], 1), round(gy - PIVOT[1], 1)], **kw)
    facing = round(math.degrees(math.atan2(AX[1], AX[0])) % 360, 1)
    entrance = wk(LEN + STEP_RUN + 10, 0.0)
    lm = {
        "asset": "uit_canteen_landmarks_v01", "frame": G["frame"],
        "pivot": {"game_px": PIVOT, "sprite_px": [round(p, 2) for p in pivot_local], "rule": G["pivot_rule"]},
        "base_upper_split": {"height_px": BASE_TOP, "rule": "wall pixels below 12 px (plinth, lower ground-floor wall), "
                             "and the railing go to base; the rest of the walls, the fins and the roof "
                             "go to upper. One canvas."},
        "y_sort_note": "Proposed PD-029: at integration the upper is cut into 16 px strips, each sorted at its front-most "
                       "ground point (as PD-026/PD-028). The walkway roof is its own sprite at z_index 1 and fades when "
                       "the player is under it (PD-027); the arch legs and the easel are Y-sorted props.",
        "landmarks": [
            point(entrance, "main_entrance", kind="entrance", facing_deg=facing, verified=False,
                  source="Owner (2026-11-09): the entrance point is the walkway's outer end by the steps, where the 360 "
                         "'Trước nhà phục vụ sinh viên' stands; ground point in front of the steps."),
            point(entrance, "visited_trigger", kind="trigger", radius_px=32, verified=False,
                  source="Centre of the loc_nha_an_door LocationTrigger (circle r 32, as the other doors)."),
            point(wk(EASEL["s"], EASEL["t"]), "info_board", z=EASEL["top"], kind="info_board", facing_deg=facing,
                  verified=False, source="360 photo: a white board on an easel at the walkway's mouth, right-hand side "
                                         "looking in."),
            point(wk(LEN + STEP_RUN + 8, 0.95), "canteen_staff_spot", kind="npc_spot", facing_deg=facing, verified=False,
                  source="Game choice: beside the steps on the south-west side, in front of the walkway roof, so the NPC "
                         "is never under the fading roof. Not a campus claim."),
            point(wk(4, 0.0), "real_door", kind="door_hidden", verified=False,
                  source="The walkway's inner end at the building (model). Hidden from the game camera by the large "
                         "drum; not interactive (owner, 2026-11-09)."),
        ],
        "walkway": {"inner_end_px": [round(v, 1) for v in A], "outer_end_px": [round(v, 1) for v in wk(LEN, 0)],
                    "width_px": WID, "crown_px": CROWN, "sheet_from_z_px": Z_EDGE, "ribs_s_px": RIBS,
                    "fade_area_game_px": [[round(x, 1), round(y, 1)] for x, y in
                                          ccw([wk(0, -1), wk(LEN + 4, -1), wk(LEN + 4, 1 + 24 / WID), wk(0, 1 + 24 / WID)])],
                    "note": "model plan and height, photo form (owner, 2026-11-09). The fade area is the walkway plus "
                            "12 px on the camera side, where the sheet edge would otherwise cover a player's head."},
        "steps": {"run_px": STEP_RUN, "count": STEP_N, "from_s_px": LEN,
                  "note": "drawn flat on the ground decal (surroundings), with low granite cheeks as Y-sorted props (cheek_ne, cheek_sw)"},
        "floors": {"total": 2, "plinth_px": PLINTH, "glass_px": [GLASS1, GLASS2], "ledges_px": [LEDGE1, LEDGE2],
                   "parapet_px": PARAPET, "basis": "model storey bands (canteen_geometry_v01.json storeys)"},
        "not_drawn": ["The sign over the real door (hidden).", "Potted plants inside the walkway mouth (360 photo).",
                      "Floodlight on the parapet (360 photo)."],
    }
    (OUT / "uit_canteen_landmarks_v01.json").write_text(json.dumps(lm, indent=2, ensure_ascii=False), encoding="utf-8")
    (OUT / "uit_canteen_walkway_v01.json").write_text(json.dumps({
        "asset": "uit_canteen_walkway_v01", "frame": "game px",
        "roof": {"texture": "uit_canteen_walkway_roof_v01.png", "node_pos_game_px": list(rtl), "z_index": 1,
                 "fade_area_game_px": lm["walkway"]["fade_area_game_px"], "faded_alpha": 0.35, "fade_seconds": 0.2},
        "props_atlas": "uit_canteen_walkway_props_v01.png", "props": props}, indent=2, ensure_ascii=False), encoding="utf-8")

    gap = 8
    sheet = np.full((H + 2 * gap, 3 * W + 4 * gap), P["ink2"], np.uint8)
    sheet[gap:gap + H, gap:gap + W] = np.where(full > 0, full, P["n1"])
    sheet[gap:gap + H, 2 * gap + W:2 * gap + 2 * W] = np.where(base > 0, base, P["n1"])
    sheet[gap:gap + H, 3 * gap + 2 * W:3 * gap + 3 * W] = np.where(upper > 0, upper, np.where(fpa > 0, P["warm1"], P["n1"]))
    to_rgba(sheet).save(REV / "canteen_layers_v01_1x.png")
    assert ((base > 0) & (upper > 0)).sum() == 0
    print("sizes", sizes, "pivot", pivot_local, "top-left", (ox, oy), "walls vs layout max px", round(off, 1),
          "ribs", RIBS, "walls", len(WALLS))


if __name__ == "__main__":
    main()
