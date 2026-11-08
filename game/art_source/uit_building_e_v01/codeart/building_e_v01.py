"""Code-drawn draft of Tòa E (v01): base + upper sprites, footprint and landmarks.

Geometry: ../blender/building_e_geometry_v01.json (measured from NewMap.glb in uit_building_e_v01.blend).
Heights 1:1 with the model, whose storey module is 32 px like Tòa B (owner's choice 2026-11-08: 32 px per storey).
Colours: the owner chose the local UIT 360 views ('Lối vào tòa E', 'Sân giữa tòa nhà A - E'): teal curtain glass with
silver horizontal ledges, a white-silver aluminium volume at the north-west end, grey stone at the podium, blue posters
at the lobby, silver round columns, a stair up to the raised lobby. The spiral stair, the roof canopy and its sign
letters come from the model only (no 360 view shows them).
Run from this folder:  python building_e_v01.py   -> ../export_draft/, ../review/ (debug sheet)
Shared modules: game/art_source/_building_kit/codeart/building_kit/.
"""
import json, math, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
SRC = HERE.parent
sys.path.insert(0, str(SRC.parent / "_building_kit" / "codeart"))
from building_kit.upl_pixel import P, ROOT, save, to_rgba, hash01          # noqa: E402
from building_kit.projection import ZBuffer                                # noqa: E402
from building_kit.facade import facade_s, LIGHT                            # noqa: E402
from building_kit.ramps import paint, register                             # noqa: E402
from building_kit.roof import paint_flat_roof                              # noqa: E402
from building_kit.solids import cylinder, box, ccw, edge_distance, inside  # noqa: E402
from building_kit.curtain_wall import CurtainStyle, paint_curtain          # noqa: E402
from building_kit.helpers import tones, split, rdp                         # noqa: E402
from building_kit import sign_font                                       # noqa: E402
from building_kit.facade import extrude_polygon                            # noqa: E402

OUT, REV = SRC / "export_draft", SRC / "review"
G = json.loads((SRC / "blender/building_e_geometry_v01.json").read_text(encoding="utf-8"))
SEC = G["sections"]
EU = np.array(G["axes"]["long_axis_u"]); NV = np.array(G["axes"]["front_normal_v"])
FM = G["floor_module"]
PODIUM = FM["podium_top_px"]                 # 32: deck / lobby floor
F2 = FM["lobby_floor_px"][1]                 # 69: floor 2 slab
PER = FM["period_px"]                        # 32
ROOF = FM["roof_px"]                         # 421
CAN = G["roof_canopy"]                       # canopy 432 -> 439/442 on posts
CAN_TOP = 440
COL_TOP = 101                                # columns reach the floor-3 slab
BASE_TOP = PODIUM + 1                        # base sprite = podium storey (stone) and the column feet
PIVOT = G["pivot_px"]
SP = G["spiral_stair"]
STAIR = G["external_stair"]
SIGN = G["roof_signs"]["front"]
# stair straight out of the long face (run along the front normal): landing at the model's top tread, foot one run out
STAIR_TOP = np.array(STAIR["top_game_px"])
STAIR_RUN = float((np.array(STAIR["bottom_game_px"]) - STAIR_TOP) @ NV)
STAIR_FOOT = STAIR_TOP + NV * STAIR_RUN

register({
    "e_glass":        {"L": "cool2", "M": "cool2", "S": "cool1"},
    "e_glass_hi":     {"L": "cool3", "M": "cool3", "S": "cool2"},
    "e_glass_lo":     {"L": "cool1", "M": "cool1", "S": "ink2"},
    "e_mullion":      {"L": "n3", "M": "n3", "S": "n1"},
    "e_ledge":        {"L": "n4", "M": "n4", "S": "n2"},
    "e_ledge_shadow": {"L": "n1", "M": "n1", "S": "ink2"},
    "e_spandrel":     {"L": "n3", "M": "n3", "S": "n1"},
    "e_alu":          {"L": "n4", "M": "n4", "S": "n3"},
    "e_alu_joint":    {"L": "n3", "M": "n3", "S": "n2"},
    "e_stone":        {"L": "n2", "M": "n2", "S": "n1"},
    "e_stone_dark":   {"L": "n1", "M": "n1", "S": "ink2"},
    "e_coping":       {"L": "n4", "M": "n3", "S": "n2"},
    "e_recess":       {"L": "ink2", "M": "ink2", "S": "ink"},
    "e_poster":       {"L": "cool1", "M": "cool1", "S": "ink2"},
    "e_poster_hi":    {"L": "cool3", "M": "cool2", "S": "cool1"},
    "e_rail":         {"L": "cool3", "M": "cool2", "S": "cool1"},
})
_COLS = [np.array(c["center_game_px"]) for c in SEC["pilotis"]["columns"]]
PLATE_U = float((_COLS[1] @ EU + _COLS[2] @ EU) / 2)        # between columns 2 and 3 of the long face
PLATE_HALF = 14.0                                             # half width along the facade (plan px)
PLATE_Z = (9, 21)
SATELLITE_NOTE = ("Compared by eye with the Google Maps satellite view (2026-11-08), viewed only: a long slab with a "
                  "low wing, a rounded end and a pale roof structure, as in the model. The tall building leans in the "
                  "imagery, so the outline could not be checked more closely. Not traced; no scale calibration.")
# dense grid glass with thin floor lines (real photo images/locations/toae/1.webp), not thick ledges
CURTAIN = CurtainStyle(period=PER, ledge=1, spandrel=1, mullion_pitch=4.0, head=1, transom=16)


def poly(name):
    return ccw([tuple(p) for p in SEC[name]["polygon"]])


def u_of(x, y):
    return x * EU[0] + y * EU[1]


# the aluminium core is the volume at the north-west end that stands proud of the slab's front plane: wall pixels
# north-west of its last protruding vertex (+ the 20 px return to the slab) are core, the rest is curtain wall
_TW = np.array(poly("tower")); _V = _TW @ NV
_VFRONT = float(np.median(_V[_V > _V.max() - 40]))           # slab front plane
U_CORE = float((_TW @ EU)[_V > _VFRONT + 3].max()) + 20


def build():
    tw, pd, cn = poly("tower"), poly("podium"), poly("hall_canopy")
    pts = np.array(pd + tw + cn)
    x0 = math.floor(pts[:, 0].min()) - 12
    y0 = math.floor(pts[:, 1].min() - SP["top_px"]) - 24
    w = math.ceil(pts[:, 0].max()) - x0 + 12
    h = math.ceil(max(PIVOT[1], pts[:, 1].max())) - y0 + 12
    zb = ZBuffer(w, h, x0, y0)
    extrude_polygon(zb, pd, PODIUM, {"part": 0}, kind="podium", top_kind="deck")
    extrude_polygon(zb, tw, ROOF, {"part": 1}, z0=PODIUM, kind="tower", top_kind="roof")
    for k, c in enumerate(SEC["pilotis"]["columns"]):
        cylinder(zb, c["center_game_px"], c["radius_px"], 0, COL_TOP, "column", {"part": 10 + k}, sides=20)
    cylinder(zb, SP["center_game_px"], SP["radius_px"], 0, SP["top_px"] - 6, "spiral", {"part": 3}, sides=40,
             top_kind="spiral_top")
    can_poly = poly("hall_canopy")
    posts = [(x, y, r) for x, y, r in SEC["canopy_posts"]["rings"]
             if inside(np.array([x]), np.array([y]), can_poly)[0] and edge_distance(np.array([x]), np.array([y]), can_poly)[0] > 2]
    for k, (x, y, r) in enumerate(posts):
        box(zb, (x, y), 2, 2, ROOF, CAN["z_bottom_px"], "post", {"part": 30 + k})
    extrude_polygon(zb, cn, CAN_TOP, {"part": 4}, z0=CAN["z_bottom_px"], kind="canopy_edge", top_kind="canopy")
    return zb


def shade(zb: ZBuffer) -> np.ndarray:
    out = np.zeros(zb.sid.shape, np.uint8)
    z, gx, gy = zb.wz, zb.wx, zb.wy
    nx, ny = zb.field("nx", 0.0), zb.field("ny", 0.0)
    tone = tones(nx, ny)
    s = np.nan_to_num(facade_s(zb))
    u = u_of(gx, gy)

    # ---- podium storey: grey stone (360), coursing, small windows (model), coping at the deck edge -----------------
    m = zb.kind_mask("podium")
    paint(out, m, "e_stone", tone)
    paint(out, m & (hash01(np.floor(s * 0.5), np.floor(z), 11) < 0.18), "e_stone_dark", tone)
    paint(out, m & (np.mod(np.floor(z), 8) == 0) & (z > 2), "e_stone_dark", tone)
    win = m & (np.mod(s, 26.0) >= 9) & (np.mod(s, 26.0) < 15) & (z >= 12) & (z < 22)
    paint(out, win, "e_glass_lo", tone)
    paint(out, win & (np.floor(z) == 21), "e_glass", tone)
    paint(out, m & (z < 1), "wall_dark", tone)
    paint(out, m & (z >= PODIUM - 2), "e_coping", tone)
    # yellow 'UNIVERSITY OF INFORMATION TECHNOLOGY' plate at lobby level (real photo), between columns 2 and 3
    front = m & ((nx * NV[0] + ny * NV[1]) > 0.95)
    pu = abs(u - PLATE_U)
    plate = front & (pu <= PLATE_HALF) & (z >= PLATE_Z[0]) & (z < PLATE_Z[1])
    out[plate] = P["warm3"]
    out[plate & ((pu > PLATE_HALF - 1) | (np.floor(z) == PLATE_Z[0]) | (np.floor(z) == PLATE_Z[1] - 1))] = P["earth2"]
    rel = u - (PLATE_U - PLATE_HALF)
    out[plate & (rel >= 2) & (rel < 7) & (z >= PLATE_Z[0] + 3) & (z < PLATE_Z[1] - 3)] = P["cool1"]       # logo
    words = (hash01(np.floor(rel / 3), 0, 9) < 0.8) & (np.mod(np.floor(rel), 3) != 2)
    for zr in (PLATE_Z[0] + 4, PLATE_Z[0] + 7):                                                     # text strokes
        out[plate & (rel >= 9) & (rel < 2 * PLATE_HALF - 2) & (np.floor(z) == zr) & words] = P["earth1"]

    # ---- deck (podium top): pale paving with an 8 px grid ---------------------------------------------------------
    m = zb.kind_mask("deck")
    out[m] = P["n3"]
    out[m & ((np.mod(np.floor(gx + gy), 12) == 0) | (np.mod(np.floor(gx - gy), 12) == 0))] = P["n2"]

    # ---- tower walls ---------------------------------------------------------------------------------------------
    t = zb.kind_mask("tower")
    core = t & (zb.field("ax") * EU[0] + zb.field("ay") * EU[1] < U_CORE) & \
        (zb.field("bx") * EU[0] + zb.field("by") * EU[1] < U_CORE + 1)
    slab = t & ~core
    # slab: lobby (32-69) glazed storefront, then curtain wall floors 2-12, parapet band at the top
    lobby = slab & (z < F2)
    paint(out, lobby, "e_recess", tone)
    paint(out, lobby & (np.mod(np.floor(s), 12) == 0), "e_mullion", tone)
    paint(out, lobby & (np.floor(z) == F2 - 9), "e_mullion", tone)
    paint(out, lobby & (z >= F2 - 8), "e_glass_lo", tone)
    paint(out, lobby & (z >= F2 - 3), "e_spandrel", tone)
    # posters on the glass at lobby level (360 'Sân giữa A-E'): blue boards between the mullions
    post = lobby & (z >= PODIUM + 8) & (z < PODIUM + 24) & (np.mod(s, 12.0) >= 2) & (np.mod(s, 12.0) < 10) & \
        (hash01(np.floor(s / 12), 0, 5) < 0.55)
    paint(out, post, "e_poster", tone)
    paint(out, post & (hash01(np.floor(s), np.floor(z), 6) < 0.18), "e_poster_hi", tone)
    upper = slab & (z >= F2) & (z < ROOF - 6)
    paint_curtain(out, upper, s, z - F2, tone, CURTAIN, prefix="e_")
    paint(out, slab & (z >= ROOF - 6), "e_spandrel", tone)
    paint(out, slab & (z >= ROOF - 1), "e_ledge", tone)
    paint(out, slab & (np.floor(z) == ROOF - 6), "e_ledge", tone)
    # main door at the top of the stair: glazed double door with a canopy line, between columns 1 and 2
    tx, ty = STAIR["top_game_px"]
    dpl = np.hypot(gx - tx, gy - ty)
    door = slab & (dpl < 9) & (z >= PODIUM) & (z < PODIUM + 24)
    paint(out, door, "e_glass", tone)
    paint(out, door & (np.floor(z) == PODIUM + 22), "e_glass_hi", tone)
    paint(out, door & ((dpl >= 8) | (np.abs(dpl) < 0.6) | (np.floor(z) == PODIUM + 17)), "frame", tone)
    paint(out, slab & (dpl < 10.5) & (z >= PODIUM + 24) & (z < PODIUM + 26), "e_ledge", tone)
    # core: white-silver aluminium, panel joints, paired windows per storey (model), posters at lobby level
    paint(out, core, "e_alu", tone)
    vz = np.mod(z - F2, PER)
    paint(out, core & ((np.mod(np.floor(z - F2), 16) == 0) | (np.mod(np.floor(s), 12) == 0)), "e_alu_joint", tone)
    ss = np.mod(s, 24.0)
    cw = core & (z >= F2) & (z < ROOF - 8) & (vz >= 11) & (vz < 21) & (((ss >= 6) & (ss < 10)) | ((ss >= 13) & (ss < 17)))
    paint(out, cw, "e_glass", tone)
    paint(out, cw & (np.floor(vz) == 20), "e_glass_hi", tone)
    paint(out, cw & (np.floor(vz) == 11), "e_glass_lo", tone)
    cl = core & (z < F2)
    paint(out, cl, "e_recess", tone)
    cp = cl & (z >= PODIUM + 6) & (z < PODIUM + 26) & (np.mod(s, 10.0) >= 1) & (np.mod(s, 10.0) < 9)
    paint(out, cp, "e_poster", tone)
    paint(out, cp & (hash01(np.floor(s), np.floor(z), 8) < 0.2), "e_poster_hi", tone)
    paint(out, cl & (z >= F2 - 3), "e_alu", tone)
    paint(out, core & (z >= ROOF - 2), "e_alu", tone)

    # ---- round columns: silver, 4 tones by facing, dark foot ----------------------------------------------------
    m = zb.kind_mask("column")
    k = nx * LIGHT[0] - ny * 0.2
    out[m] = np.where(k > 0.45, P["n4"], np.where(k > 0.05, P["n3"], np.where(k > -0.35, P["n2"], P["n1"])))[m]
    out[m & (z < 2)] = P["n1"]
    out[m & (z >= COL_TOP - 2)] = P["n3"]
    out[zb.kind_mask("column_top")] = P["n4"]

    # ---- spiral stair shaft (model): blue balustrade spiralling up, dark open gaps with tread edges -----------------
    m = zb.kind_mask("spiral")
    ang = np.degrees(np.arctan2(ny, nx))
    hel = np.mod(z + ang / 360.0 * PER, PER)
    paint(out, m, "e_recess", tone)
    paint(out, m & (np.mod(np.floor(hel), 4) == 0) & (hel >= 14), "e_stone_dark", tone)
    rail = m & (hel < 12)
    paint(out, rail, "e_rail", tone)
    paint(out, rail & (np.floor(hel) == 11), "e_glass_hi", tone)
    paint(out, m & (hel >= 12) & (hel < 13.5), "e_mullion", tone)
    paint(out, m & (z < 2), "wall_dark", tone)
    out[zb.kind_mask("spiral_top")] = P["n3"]

    # ---- roof: parapet cap, shadow line on the lit side, shadow of the canopy ---------------------------------------
    m = zb.kind_mask("roof")
    tw = poly("tower")
    dist = edge_distance(gx, gy, tw)
    lit = np.zeros(m.shape, bool)
    best = np.full(m.shape, np.inf)
    for (ax, ay), (bx, by) in zip(tw, tw[1:] + tw[:1]):
        L = math.hypot(bx - ax, by - ay) or 1e-9
        enx, eny = -(by - ay) / L, (bx - ax) / L
        d = edge_distance(gx, gy, [(ax, ay), (bx, by)])
        closer = d < best
        best = np.where(closer, d, best)
        lit = np.where(closer, (enx * LIGHT[0] + eny * LIGHT[1]) > 0, lit)
    paint_flat_roof(out, m, gx, gy, dist, lit, parapet=3.0, seed=17)
    cs = m & inside(gx - 7, gy - 7, poly("hall_canopy")) & (dist >= 3)
    out[cs] = P["n2"]
    # ---- canopy on posts: light metal roof with ribs, darker fascia ---------------------------------------------
    m = zb.kind_mask("canopy")
    out[m] = P["n4"]
    out[m & (np.mod(np.floor(u), 5) == 0)] = P["n3"]
    m = zb.kind_mask("canopy_edge")
    paint(out, m, "e_coping", tone)
    paint(out, m & (z < CAN["z_bottom_px"] + 2), "e_glass_lo", tone)
    out[zb.kind_mask("post")] = P["n2"]
    out[zb.kind_mask("post_top")] = P["n3"]

    # ---- internal silhouette edges between separate parts -------------------------------------------------------
    part = zb.field("part", -1).astype(int)
    e = zb.depth_edges(4.0, group=part)
    thin = zb.kind_mask("post") | zb.kind_mask("post_top")
    out[e & ~thin] = P["ink2"]
    return out


SIGN_TEXT = "TRƯỜNG ĐẠI HỌC CÔNG NGHỆ THÔNG TIN"


def _canopy_edge(side):
    """End points (game x, y) of the canopy's front (side=+1, towards the A-E courtyard) or back (side=-1) edge."""
    cp = np.array(poly("hall_canopy"))
    v = cp @ NV * side
    edge = cp[v > v.max() - 6]
    u = edge @ EU
    return edge[np.argmin(u)], edge[np.argmax(u)]


def _sign_row(lay, ox, oy, side, key):
    """One row of free-standing letters on a canopy edge, as in the model and the real photo: true projection, so
    vertical strokes stay vertical and every font column drops with the edge (baseline slopes like the facade).
    The back row is seen from behind, so it is mirrored. Returns the row width in px."""
    a, b = _canopy_edge(side)
    slope = (b[1] - a[1]) / (b[0] - a[0])
    width = sign_font.line_width(SIGN_TEXT)
    assert width <= b[0] - a[0] + 1, f"sign {width} px longer than the canopy edge {b[0] - a[0]:.0f} px"
    span = G["roof_signs"][key]
    mid = (span["from_game_px"][0] + span["to_game_px"][0]) / 2
    x0 = min(max(mid - width / 2, a[0]), b[0] - width)          # centred on the model's sign, kept on the edge
    z_base = SIGN["z_px"][0]                                    # bottom row of the capitals (model: 443)
    for fx, fy in sign_font.line_pixels(SIGN_TEXT, mirror=side < 0):
        X = math.floor(x0) + fx
        yb = a[1] + (X + 0.5 - a[0]) * slope
        lay[math.floor(yb - (z_base + 6 - fy) - oy), X - math.floor(ox)] = P["cool1"]
    return width


def sign_layer(ox, oy, W, H):
    """Roof sign 'TRƯỜNG ĐẠI HỌC CÔNG NGHỆ THÔNG TIN' (model + real photo): blue 4x7 letters standing on the front
    edge of the canopy, and the back row on the back edge (mirrored)."""
    lay = np.zeros((H, W), np.uint8)
    _sign_row(lay, ox, oy, -1, "back")
    _sign_row(lay, ox, oy, +1, "front")
    return lay


def render(sign_fn=None, post_shade=None):
    """Full / base / upper on the z-buffer canvas with the roof sign merged, cropped to the sprite.
    `sign_fn(ox, oy, W, H)` replaces sign_layer and `post_shade(zb, img)` may repaint parts before the split (v02).
    Returns (zb, full, base, upper, (cx0, cy0)): the crop's top-left on the z-buffer canvas."""
    zb = build()
    img = shade(zb)
    if post_shade:
        post_shade(zb, img)
    full, base, upper = split(zb, img, BASE_TOP, upper_kinds=("roof", "canopy", "canopy_edge", "post", "post_top",
                                                              "spiral_top", "column_top"))
    # roof sign: drawn on the z-buffer canvas, merged into full and upper (it stands above everything on the roof)
    sign = (sign_fn or sign_layer)(zb.x0, zb.y0, zb.w, zb.h)
    sky = (sign > 0) & (full == 0)
    rim = np.zeros_like(sky)
    rim[1:] |= sky[:-1]; rim[:-1] |= sky[1:]; rim[:, 1:] |= sky[:, :-1]; rim[:, :-1] |= sky[:, 1:]
    rim &= (sign == 0) & (full == 0)
    halo = sign > 0                                # clear the canopy ribs right around the letters so they read
    for _ in range(2):
        g = halo.copy(); g[1:] |= halo[:-1]; g[:-1] |= halo[1:]; g[:, 1:] |= halo[:, :-1]; g[:, :-1] |= halo[:, 1:]
        halo = g
    halo &= (sign == 0) & zb.kind_mask("canopy") & (full == P["n3"])
    for a in (full, upper):                       # no drop shadow: on sheared letters it merges with the strokes
        a[halo] = P["n4"]
        a[sign > 0] = sign[sign > 0]
        a[rim] = P["ink"]
    ys, xs = np.nonzero(full)
    cx0, cy0, cx1, cy1 = xs.min(), ys.min(), xs.max(), ys.max()
    crop = lambda a: a[cy0:cy1 + 1, cx0:cx1 + 1].copy()
    return zb, crop(full), crop(base), crop(upper), (int(cx0), int(cy0))


def main():
    zb, full, base, upper, (cx0, cy0) = render()
    H, W = full.shape
    ox, oy = float(zb.x0 + cx0), float(zb.y0 + cy0)
    pivot_local = [PIVOT[0] - ox, PIVOT[1] - oy]
    sizes = {"base": save(base, OUT / "uit_building_e_base_v01.png"),
             "upper": save(upper, OUT / "uit_building_e_upper_v01.png")}

    # footprint: Phase 01 layout polygon (collision basis) on the same canvas
    lay_json = json.loads((ROOT / "game/data/campus_3d/campus_layout.json").read_text(encoding="utf-8"))
    rec = next(x for x in lay_json["records"] if x["id"] == "building_04")
    a = math.radians(-136.33982379904756); c, s_ = math.cos(a), math.sin(a)
    fp = [(((x + 7.53) * 256) * c - ((z + 0.41) * 256) * s_, ((x + 7.53) * 256) * s_ + ((z + 0.41) * 256) * c)
          for x, z in rec["footprint"]["polygons"][0]["outer"]]
    loc = [(x - ox, y - oy) for x, y in fp]
    mask = Image.new("1", (W, H), 0)
    ImageDraw.Draw(mask).polygon([(x - 0.5, y - 0.5) for x, y in loc], fill=1)
    fpa = np.where(np.array(mask, bool), P["warm2"], 0).astype(np.uint8)
    sizes["footprint"] = save(fpa, OUT / "uit_building_e_footprint_v01.png")
    simple = rdp(loc + [loc[0]], 1.5)[:-1]
    # model plan (podium) vs layout footprint: worst distance of podium vertices to the layout polygon
    podium_off = max(float(edge_distance(np.array([x]), np.array([y]), fp)[0]) for x, y in poly("podium"))
    fp_json = {
        "asset": "uit_building_e_footprint_v01", "canvas": [W, H], "units": "px, 1 texel = 1 game px",
        "sprite_top_left_game_px": [round(ox, 2), round(oy, 2)],
        "pivot_sprite_px": [round(p, 2) for p in pivot_local],
        "polygon_sprite_px": [[round(x, 1), round(y, 1)] for x, y in simple],
        "polygon_pivot_px": [[round(x - pivot_local[0], 1), round(y - pivot_local[1], 1)] for x, y in simple],
        "simplification": "Ramer-Douglas-Peucker 1.5 px of the Phase 01 footprint (campus_layout.json building_04)",
        "model_podium_max_offset_px": round(podium_off, 1),
        "satellite_check": SATELLITE_NOTE,
    }
    (OUT / "uit_building_e_footprint_v01.json").write_text(json.dumps(fp_json, indent=2, ensure_ascii=False),
                                                           encoding="utf-8")

    def point(gxy, tag, z=0.0, **kw):
        gx, gy = gxy
        return dict(id=tag, game_px=[round(gx, 1), round(gy, 1)], height_px=round(z, 1),
                    sprite_px=[round(gx - ox, 1), round(gy - z - oy, 1)],
                    pivot_px=[round(gx - PIVOT[0], 1), round(gy - PIVOT[1], 1)], **kw)
    facing = round(math.degrees(math.atan2(NV[1], NV[0])) % 360, 1)
    bx, by = STAIR_FOOT
    PLATE_FOOT = EU * PLATE_U + NV * (_VFRONT + 2)                # on the podium front, ~2 px before the slab
    board = tuple(STAIR_FOOT + NV * 40 - EU * 34)
    lm = {
        "asset": "uit_building_e_landmarks_v01", "frame": G["frame"],
        "pivot": {"game_px": PIVOT, "sprite_px": [round(p, 2) for p in pivot_local], "rule": G["pivot_rule"]},
        "base_upper_split": {"height_px": BASE_TOP, "rule": "wall pixels whose 3D height < 33 px (the stone podium "
                             "storey and the column feet) go to base; the lobby, the tower, roof, canopy, posts and the "
                             "sign letters go to upper. Both PNGs share one canvas and offset."},
        "y_sort_note": "The slab runs diagonally (long axis 44 deg on screen). One pivot at the front-most footprint "
                       "point (the south corner) sorts a player at the stair (about 100 px further up the screen) "
                       "behind the whole upper. For integration, split the upper into strips along the long axis, "
                       "each sorted at its own point on the front edge (PD-024 style), or use a sort line.",
        "landmarks": [
            point((bx, by), "main_entrance", kind="entrance", side="long face towards the A-E courtyard",
                  facing_deg=facing, width_px=STAIR["width_px"], verified=False,
                  source="UIT Tour 360 'Lối vào tòa E': a straight stair up to the raised lobby between two silver "
                         "columns, Tòa A behind the camera. Stair position and size from NewMap.glb. Ground point "
                         "where the player starts climbing."),
            point(tuple(STAIR["top_game_px"]), "lobby_door", z=PODIUM, kind="door", facing_deg=facing, width_px=16,
                  verified=False, source="Top of the model's stair, between columns 1 and 2; door look is a game choice."),
            point(board, "info_board", kind="info_board", facing_deg=facing, verified=False,
                  source="Game choice: on the lawn beside the stair foot. Sprite: reuse uit_notice_board_v01. No real "
                         "board position is known."),
            point(tuple(PLATE_FOOT), "uit_plate", z=PLATE_Z[0], kind="sign", verified=False,
                  text="UNIVERSITY OF INFORMATION TECHNOLOGY",
                  source="Yellow plate at lobby level in the real photo (images/locations/toae/1.webp). Its exact "
                         "place along the facade is an estimate (between columns 2 and 3); the text is not legible at 1x."),
            point(tuple(SP["center_game_px"]), "spiral_stair", kind="feature", verified=False,
                  source="External spiral stair at the south-east end, model only (no 360 view). Not an entrance."),
            point(tuple(SIGN["from_game_px"]), "roof_sign", z=SIGN["z_px"][0], kind="sign", verified=False,
                  text=SIGN["text"], rows=["front (towards the A-E courtyard)", "back (mirrored from this side)"],
                  source="Letters on the roof canopy edges in NewMap.glb; the real photo on the UIT site "
                         "(images/locations/toae/1.webp) shows the same blue letters standing on the roof edge along "
                         "the glass facade. Drawn in a narrow 4x7 font to fit the ~145 px edge (owner, 2026-11-08)."),
        ],
        "floors": {"total": FM["floors_total"], "lobby_floor_px": PODIUM, "roof_px": ROOF,
                   "basis": "model slabs every 32 px; '12 tầng' on the UIT 3D site"},
    }
    (OUT / "uit_building_e_landmarks_v01.json").write_text(json.dumps(lm, indent=2, ensure_ascii=False), encoding="utf-8")

    # debug sheet: full, base, upper + footprint
    gap = 8
    sheet = np.full((H + 2 * gap, 3 * W + 4 * gap), P["ink2"], np.uint8)
    sheet[gap:gap + H, gap:gap + W] = np.where(full > 0, full, P["n1"])
    sheet[gap:gap + H, 2 * gap + W:2 * gap + 2 * W] = np.where(base > 0, base, P["n1"])
    sheet[gap:gap + H, 3 * gap + 2 * W:3 * gap + 3 * W] = np.where(upper > 0, upper, np.where(fpa > 0, P["warm1"], P["n1"]))
    to_rgba(sheet).save(REV / "building_e_layers_v01_1x.png")
    assert ((base > 0) & (upper > 0)).sum() == 0, "base and upper overlap"
    assert (np.where(base > 0, base, upper) == full).all(), "base + upper != full"
    print("sizes", sizes, "pivot", pivot_local, "top-left game px", (ox, oy), "podium vs layout max px", round(podium_off, 1))
    return dict(full=full, base=base, upper=upper, ox=ox, oy=oy, pivot=pivot_local)


if __name__ == "__main__":
    main()
