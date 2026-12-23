"""Code-drawn draft of Café Vối (v01): building base + upper, the north-east stair, landing and tarp, the front strip's
tables, chairs, umbrellas, planters, counter and info board, footprint and landmarks.

Geometry: ../blender/cafe_voi_geometry_v01.json (measured from NewMap.glb in uit_cafe_voi_v01.blend), in the café's own
axes (u along the long axis towards the north-east end, w out of the front long face towards the road). Heights are
from the terrace the café stands on (the game ground is flat).
- Building (model): a tall one-storey hall (walls to the eave line, gable roof: eaves 46 px with 13 px overhang, ridge
  66.5 px), lean-to rooms behind (roof 25.5-30.8 px, hidden), a low lean-to on the south-west end (12.7-17.9 px);
  a double door and five windows on the front face; four brick-red planter boxes along the front strip.
- Owner's layout (2026-11-09): tables, chairs and umbrellas on the front strip between the wall and the planters, under
  the eaves and the trees; the outdoor stair, the landing with its railing and the dark tarp at the north-east end
  (the model's small roof there is the landing). Colours after voicafe/1 and the 360 frame (light teal walls, white
  trim, blue corrugated roof, white drum tables, yellow chairs, dark umbrellas with a light valance, no lettering).
- Game choices (unverified): the counter beside the door, the info board on an easel at the door, the table, chair and
  umbrella positions, the stair's run. The trees in front are the generated campus trees (World/Trees); none added.
Run from this folder:  python building_cafe_voi_v01.py   -> ../export_draft/, ../review/ (layers sheet)
"""
import json, math, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
SRC = HERE.parent
sys.path.insert(0, str(SRC.parent / "_building_kit" / "codeart"))
from building_kit.upl_pixel import P, ROOT, save, to_rgba, hash01, outline   # noqa: E402
from building_kit.projection import ZBuffer, Surface                       # noqa: E402
from building_kit.facade import extrude_polygon, facade_s                  # noqa: E402
from building_kit.ramps import paint, register                             # noqa: E402
from building_kit.solids import ccw, edge_distance                         # noqa: E402
from building_kit.helpers import tones, split, rdp, pack                   # noqa: E402
from building_kit.window_bay import BayStyle, paint_bays                   # noqa: E402
from building_kit import pitched_roof, awning, parasol, dining, counter, planter_pot, easel, stairs, canopy  # noqa: E402

OUT, REV = SRC / "export_draft", SRC / "review"
G = json.loads((SRC / "blender/cafe_voi_geometry_v01.json").read_text(encoding="utf-8"))
EU = np.array(G["axes"]["long_axis_u"]); NV = np.array(G["axes"]["front_normal_w"])
PIVOT = G["pivot_px"]
H_ = G["main_hall"]
U0, U1 = H_["u"]; W0, W1 = H_["w"]
EAVE, RIDGE, OVER, END_OVER = H_["eave_z"], H_["ridge_z"], H_["eave_overhang_px"], H_["gable_overhang_px"]
WALL_TOP = EAVE + (RIDGE - EAVE) * OVER / ((W1 - W0) / 2 + OVER)          # roof height over the wall line
AN = G["back_annex"]; WL = G["west_lean_to"]; NE = G["ne_end_canopy"]; FF = G["front_face"]; PL = G["planters"]
DOOR_U = FF["door_u"]; DOOR_Z = FF["door_z"][1]
BASE_TOP = 12.0
STRIP_W = (W1, PL["w"][0])                       # the front strip, wall to planters
TABLE_W = (W1 + PL["w"][0]) / 2                  # table line across the strip
TABLES_U = [1224.0, 1282.0, 1338.0, 1404.0, 1428.0]
UMBRELLAS_U = [1224.0, 1338.0, 1416.0]
UMB_W, UMB_R, UMB_RIM, UMB_TOP = PL["w"][0] - 6.0, 10.0, 21.0, 25.0
COUNTER_U = (DOOR_U[1] + 4.0, DOOR_U[1] + 18.0)
COUNTER_DEPTH, COUNTER_H = 4.0, 9.0
BOARD = {"u": DOOR_U[0] - 6.0, "w": PL["w"][0] - 4.0, "w_px": 7.0, "h": 6.0, "top": 14.0}
LANDING = {"u": (U1, NE["u"][1] + 1.0), "w": (NE["w"][0] + 8.0, NE["w"][1]), "z": NE["z"][0]}
STAIR = {"u": U1 + 4.5, "w_bottom": W1 + 10.0, "w_top": LANDING["w"][1], "width": 6.0, "steps": 8}
TARP = {"w": (W1 + 4.0, NE["w"][0] - 4.0), "depth": 30.0, "z_back": 40.0, "z_front": 33.0}
SATELLITE_NOTE = ("Esri satellite view (viewed only, 2026-11-09): a long pitched roof along the road with large trees "
                  "in front, as the Phase 01 footprint (building_03) and the model. The footprint is the layout's.")

register({
    "v_wall":       {"L": "cool3", "M": "cool3", "S": "cool2"},
    "v_trim":       {"L": "n4", "M": "n4", "S": "n3"},
    "v_glass":      {"L": "cool1", "M": "cool1", "S": "ink2"},
    "v_glass_hi":   {"L": "cool2", "M": "cool2", "S": "cool1"},
    "v_frame":      {"L": "n4", "M": "n4", "S": "n3"},
    "v_sill":       {"L": "n4", "M": "n3", "S": "n2"},
    "v_roof":       {"L": "cool2", "M": "cool2", "S": "cool1"},
    "v_roof_course": {"L": "cool1", "M": "cool1", "S": "ink2"},
    "v_roof_ridge": {"L": "cool3", "M": "cool3", "S": "cool2"},
    "v_door":       {"L": "cool1", "M": "cool1", "S": "ink2"},
    "v_metal":      {"L": "n4", "M": "n3", "S": "n2"},
    "v_tarp":       {"L": "n1", "M": "n1", "S": "ink2"},
    "v_tarp_under": {"L": "ink2", "M": "ink2", "S": "ink2"},
    "v_drum":       {"L": "n4", "M": "n4", "S": "n3"},
    "v_chair":      {"L": "warm3", "M": "warm3", "S": "earth3"},
    "v_umb":        {"L": "n1", "M": "n1", "S": "ink2"},
    "v_umb_val":    {"L": "n4", "M": "n3", "S": "n3"},
    "v_brick":      {"L": "warm2", "M": "warm1", "S": "warm1"},
    "v_counter":    {"L": "earth2", "M": "earth2", "S": "earth1"},
    "v_counter_top": {"L": "n4", "M": "n4", "S": "n3"},
    "v_pot":        {"L": "n4", "M": "n3", "S": "n2"},
    "v_leaf":       {"L": "veg3", "M": "veg2", "S": "veg1"},
})


def uw(u, w):
    return tuple(EU * u + NV * w)


def rect(u0, u1, w0, w1):
    return ccw([uw(u0, w1), uw(u1, w1), uw(u1, w0), uw(u0, w0)])


HALL = rect(U0, U1, W0, W1)
ANNEX = rect(AN["u"][0], AN["u"][1], AN["w"][0], AN["w"][1])
WEST = rect(WL["u"][0], WL["u"][1], WL["w"][0], WL["w"][1])
PLANTERS = [rect(a, b, PL["w"][0], PL["w"][1]) for a, b in PL["segments_u"]]


def sloped(zb, pts_z, kind, data):
    """Planar polygon [(x, y, z), ...] with its upward normal."""
    p = [np.array(q, float) for q in pts_z]
    n = np.cross(p[1] - p[0], p[2] - p[0]); n = n / np.linalg.norm(n)
    n = n if n[2] > 0 else -n
    zb.add(pts_z, Surface(kind, tuple(float(v) for v in n), dict(data)))


def building_mass(zb, data, kinds=True):
    """The hall, its gable roof, the back annex and the south-west lean-to."""
    k = (lambda name: name) if kinds else (lambda name: "occ")
    extrude_polygon(zb, HALL, WALL_TOP - 2.0, dict(data, part=0), kind=k("wall"), top_kind=k("wall_top"))
    pitched_roof.gable_roof(zb, uw((U0 + U1) / 2, H_["ridge_w"]), EU, NV, U1 - U0, W1 - W0, EAVE, RIDGE, OVER, END_OVER,
                            dict(data, part=1), prefix=k("v_roof") if kinds else "occ")
    extrude_polygon(zb, ANNEX, AN["roof_z"][0], dict(data, part=2), kind=k("annex_wall"), top_kind=k("annex_top"))
    sloped(zb, [(*uw(AN["u"][0], AN["w"][0]), AN["roof_z"][0]), (*uw(AN["u"][1], AN["w"][0]), AN["roof_z"][0]),
                (*uw(AN["u"][1], AN["w"][1]), AN["roof_z"][1]), (*uw(AN["u"][0], AN["w"][1]), AN["roof_z"][1])],
           k("annex_roof"), dict(data, part=2))
    extrude_polygon(zb, WEST, WL["roof_z"][0], dict(data, part=3), kind=k("west_wall"), top_kind=k("west_top"))
    sloped(zb, [(*uw(WL["u"][0], WL["w"][0]), WL["roof_z"][0]), (*uw(WL["u"][1], WL["w"][0]), WL["roof_z"][1]),
                (*uw(WL["u"][1], WL["w"][1]), WL["roof_z"][1]), (*uw(WL["u"][0], WL["w"][1]), WL["roof_z"][0])],
           k("west_roof"), dict(data, part=3))


def landing_and_stair(zb, data):
    lp = rect(LANDING["u"][0], LANDING["u"][1], LANDING["w"][0], LANDING["w"][1])
    extrude_polygon(zb, lp, LANDING["z"], dict(data, part=40), z0=LANDING["z"] - 1.5, kind="landing_edge",
                    top_kind="landing_top")
    stairs.flight(zb, uw(STAIR["u"], STAIR["w_bottom"]), uw(STAIR["u"], STAIR["w_top"]), STAIR["width"], LANDING["z"],
                  STAIR["steps"], dict(data, part=41), rail_h=6.0, wall_w=0.8)


def canvas_for(pts, up, pad=16):
    pts = np.array(pts)
    x0 = math.floor(pts[:, 0].min()) - pad
    y0 = math.floor(pts[:, 1].min() - up) - pad
    return ZBuffer(math.ceil(pts[:, 0].max()) - x0 + pad, math.ceil(pts[:, 1].max()) - y0 + pad, x0, y0)


def build():
    zb = canvas_for(HALL + ANNEX + WEST + rect(U0 - END_OVER, U1 + 12, W0 - OVER, W1 + OVER), RIDGE)
    building_mass(zb, {})
    landing_and_stair(zb, {})
    return zb


def shade(zb: ZBuffer) -> np.ndarray:
    out = np.zeros(zb.sid.shape, np.uint8)
    z, zf = zb.wz, np.floor(zb.wz)
    # Use actual 3D surface normals (pitched_roof omitted nx/ny in s.data, causing wrong flat tones on gable slopes)
    nxs = np.array([s.normal[0] for s in zb.surfaces] + [0.0], float)
    nys = np.array([s.normal[1] for s in zb.surfaces] + [0.0], float)
    sid = zb.sid
    nx = np.where(sid >= 0, nxs[sid], 0.0)
    ny = np.where(sid >= 0, nys[sid], 0.0)
    tone = tones(nx, ny)
    u = zb.wx * EU[0] + zb.wy * EU[1]
    front = (nx * NV[0] + ny * NV[1]) > 0.7
    for kind in ("wall", "annex_wall", "west_wall"):
        m = zb.kind_mask(kind)
        paint(out, m, "v_wall", tone)
        paint(out, m & (z < 1.5), "v_trim", tone)                                  # white plinth line
    m = zb.kind_mask("wall")
    # Crisp roof-to-wall overhang shadow band beneath eaves + white under-eave fascia
    paint(out, m & (z >= WALL_TOP - 4.5), "v_trim", tone)
    eave_shadow = m & (z >= WALL_TOP - 5.5) & (z < WALL_TOP - 2.8)
    out[eave_shadow & (z >= WALL_TOP - 4.5)] = P["n3"]
    out[eave_shadow & (z < WALL_TOP - 4.5)] = P["cool1"]
    # End walls under sloped eaves keep a clean 1 px roof shadow
    west_w = zb.kind_mask("west_wall")
    out[west_w & (z >= WL["roof_z"][0] - 2.0) & (tone == "S")] = P["cool1"]

    # Refined recessed windows on front face with clean headers, coherent glass glint clusters, and sills
    mat = {"glass": "v_glass", "glass_hi": "v_glass_hi", "frame": "v_frame", "sill": "v_sill"}
    for a, b in FF["windows_u"]:
        st = BayStyle(pitch=10000.0, win_x0=a, win_w=b - a, win_v0=int(round(FF["windows_z"][0])),
                      win_v1=int(round(FF["windows_z"][1])), mullions=max(1, int((b - a) // 9)), sill=True)
        win_m = paint_bays(out, m & front, u, zf, tone, st, mat=mat)
        # Replace flat dark void with coherent diagonal sky specular clusters & crisp head shadow
        w_v0, w_v1 = st.win_v0, st.win_v1
        rel = u - a
        inner_glass = win_m & (rel >= 1.2) & (rel < (b - a) - 1.2) & (zf > w_v0) & (zf < w_v1)
        out[inner_glass] = P["cool1"]
        # Restore mullions inside inner glass
        for km in range(1, st.mullions + 1):
            mx = (b - a) * km / (st.mullions + 1)
            out[inner_glass & (np.abs(rel - mx) < 0.55)] = P["n3"]
        # Head recess shadow (dark ink2 row) + upper diagonal specular reflection streak
        out[inner_glass & (zf == w_v1 - 1)] = P["ink2"]
        glint = inner_glass & (zf >= w_v0 + 2) & (zf <= w_v1 - 2) & (np.mod(np.floor(rel - zf * 0.8), 7) < 2)
        out[glint & (out == P["cool1"])] = P["cool2"]
        # Sill shadow beneath window sill on wall
        out[m & front & (u >= a - 1) & (u < b + 1) & (zf == w_v0 - 2)] = P["cool1"]

    # Detailed front double glass door with crisp light frame, twin stiles, pull bars, and threshold reflection
    door = m & front & (u >= DOOR_U[0]) & (u < DOOR_U[1]) & (z < DOOR_Z)
    dw = DOOR_U[1] - DOOR_U[0]
    rel = u - DOOR_U[0]
    out[door] = P["cool1"]
    out[door & (np.mod(np.floor(rel + zf), 8) < 2)] = P["cool2"]
    out[door & (zf >= DOOR_Z - 3) & (zf < DOOR_Z - 1)] = P["ink2"]                 # transom shadow
    # Outer frame, center meeting stile, transom bar & metallic door pulls
    frame_d = door & ((rel < 1.2) | (rel >= dw - 1.2) | (np.abs(rel - dw / 2) < 0.7)
                      | (zf >= math.floor(DOOR_Z) - 1) | (zf == 11))
    out[frame_d] = P["n4"]
    handles = door & (zf >= 6) & (zf <= 9) & (np.abs(rel - dw / 2) >= 1.2) & (np.abs(rel - dw / 2) < 2.2)
    out[handles] = P["n3"]

    # Clean gable triangle siding without jagged roof overlap edges
    gable = zb.kind_mask("v_roof_gable")
    paint(out, gable, "v_wall", tone)
    out[gable & (np.mod(zf, 3) == 0) & (tone == "L")] = P["cool2"]
    out[gable & (np.mod(zf, 3) == 0) & (tone != "L")] = P["cool1"]
    out[gable & (z >= WALL_TOP - 1.0) & (z <= WALL_TOP + 1.5)] = P["n4"]          # gable cornice trim band

    # Remaster gable roof lighting: sunlit NW slope (cool3 base, cool2 seams) vs shaded SE slope (cool2 base, cool1 seams)
    roof = zb.kind_mask("v_roof_slope")
    face_arr = np.array([s.data.get("face", "") for s in zb.surfaces] + [""], object)
    face_at = np.where(sid >= 0, face_arr[sid], "")
    nw_slope = roof & (face_at == "back")
    se_slope = roof & (face_at == "front")
    # Clean corrugated metal rib seams every 5 px in u without diagonal z-wobble
    rib_valley = (np.mod(np.floor(u), 5) == 0)
    out[nw_slope] = P["cool3"]
    out[nw_slope & rib_valley & (z < RIDGE - 1.5)] = P["cool2"]
    out[se_slope] = P["cool2"]
    out[se_slope & rib_valley & (z < RIDGE - 1.5)] = P["cool1"]
    # Crisp bright ridge cap + subtle ridge overhang shadow on SE slope
    ridge = roof & (z >= RIDGE - 1.2)
    out[nw_slope & ridge] = P["n4"]
    out[se_slope & ridge] = P["cool3"]
    out[se_slope & (z >= RIDGE - 2.3) & (z < RIDGE - 1.2)] = P["cool1"]
    # Clean eave trim drip edge
    out[se_slope & (z < EAVE + 1.5)] = P["cool1"]

    # Back annex & SW lean-to roofs: upper-left sunlit cool3/cool2 instead of dark barcode ink2
    for k in ("annex_roof", "west_roof"):
        r = zb.kind_mask(k)
        is_nw = (k == "annex_roof")
        base_c = P["cool3"] if is_nw else P["cool2"]
        rib_c = P["cool2"] if is_nw else P["cool1"]
        out[r] = base_c
        out[r & (np.mod(np.floor(u), 5) == 0)] = rib_c
    for k in ("wall_top", "annex_top", "west_top"):
        out[zb.kind_mask(k)] = P["cool2"]

    paint(out, zb.kind_mask("landing_edge"), "v_metal", tone)
    out[zb.kind_mask("landing_top")] = P["n3"]
    paint(out, zb.kind_mask("tread"), "v_metal", tone)
    paint(out, zb.kind_mask("riser"), "v_metal", tone)
    out[zb.kind_mask("riser") & (np.mod(zf, 2) == 0)] = P["n2"]
    # Preserve pre-1C open NE stair baluster cadence so hand touch-up treads/stringers keep 0 alpha difference
    paint(out, zb.kind_mask("stair_wall"), "v_metal", tone)
    out[zb.kind_mask("stair_wall") & (np.mod(np.floor(u * 2), 3) != 0) & (z < z.max())] = 0
    out[zb.kind_mask("stair_rail")] = P["n4"]

    part = zb.field("part", -1).astype(int)
    e = zb.depth_edges(3.2, group=part)
    # Keep structural outlines crisp (including main hall roof eave over annex step!) while sparing flat tile surfaces
    annex_r = zb.kind_mask("annex_roof")
    eave_step = e & (part == 1) & (np.roll(annex_r, 1, 0) | np.roll(annex_r, -1, 0) | np.roll(annex_r, 1, 1) | np.roll(annex_r, -1, 1))
    out[e & (out > 0) & ~nw_slope & ~se_slope] = P["ink2"]
    out[eave_step] = P["ink"]
    return out


def landing_rail(zb, img):
    """White railing on the landing's open edges (drawn on top, 5 px)."""
    for (ua, wa), (ub, wb) in (((LANDING["u"][1], LANDING["w"][0]), (LANDING["u"][1], LANDING["w"][1])),
                                ((LANDING["u"][0], LANDING["w"][0]), (LANDING["u"][1], LANDING["w"][0]))):
        for k in range(41):
            u_ = ua + (ub - ua) * k / 40; w_ = wa + (wb - wa) * k / 40
            gx, gy = uw(u_, w_)
            x = int(math.floor(gx - zb.x0)); yb = int(math.floor(gy - LANDING["z"] - zb.y0))
            dep = gy + 2 * LANDING["z"]                     # depth of the rail's foot (y + z)
            if 0 <= x < zb.w and 5 <= yb < zb.h:
                for j, yy in enumerate(range(yb - 5, yb)):
                    if zb.depth[yy, x] > dep + 2 * (5 - j) + 0.5:    # something nearer covers this pixel
                        continue
                    if j == 0 or k % 3 == 0:
                        img[yy, x] = P["n4"]


def render():
    zb = build()
    img = shade(zb)
    landing_rail(zb, img)
    full, base, upper = split(zb, img, BASE_TOP, upper_kinds=("v_roof_slope", "v_roof_gable", "wall_top", "annex_roof",
                                                               "annex_top", "west_roof", "west_top", "landing_top",
                                                               "landing_edge", "stair_rail"))
    ys, xs = np.nonzero(full)
    cx0, cy0, cx1, cy1 = xs.min(), ys.min(), xs.max(), ys.max()
    crop = lambda a: a[cy0:cy1 + 1, cx0:cx1 + 1].copy()
    return zb, crop(full), crop(base), crop(upper), (int(cx0), int(cy0))


# ---- outdoor parts: each its own sprite, Y-sorted at its ground point ------------------------------------------------
def outdoor_parts():
    """[(name, kind_of_part, ground point, collision polygon in game px or None)] in drawing order."""
    parts = []
    for k, u in enumerate(TABLES_U):
        c = uw(u, TABLE_W)
        parts.append((f"table_{k}", "table", c, [uw(u - 2.5, TABLE_W - 2), uw(u + 2.5, TABLE_W - 2),
                                                  uw(u + 2.5, TABLE_W + 2), uw(u - 2.5, TABLE_W + 2)]))
        for side, du in (("a", -5.5), ("b", 5.5)):
            cc = uw(u + du, TABLE_W)
            parts.append((f"chair_{k}{side}", "chair", cc, [uw(u + du - 1.5, TABLE_W - 1.5), uw(u + du + 1.5, TABLE_W - 1.5),
                                                            uw(u + du + 1.5, TABLE_W + 1.5), uw(u + du - 1.5, TABLE_W + 1.5)]))
    for k, u in enumerate(UMBRELLAS_U):
        parts.append((f"umbrella_pole_{k}", "umbrella_pole", uw(u, UMB_W),
                      [uw(u - 1, UMB_W - 1), uw(u + 1, UMB_W - 1), uw(u + 1, UMB_W + 1), uw(u - 1, UMB_W + 1)]))
    for k, poly in enumerate(PLANTERS):
        parts.append((f"planter_{k}", "planter", max(poly, key=lambda q: q[1]), poly))
    a, b = COUNTER_U
    parts.append(("counter", "counter", uw((a + b) / 2, W1 + COUNTER_DEPTH),
                  [uw(a, W1), uw(b, W1), uw(b, W1 + COUNTER_DEPTH), uw(a, W1 + COUNTER_DEPTH)]))
    parts.append(("info_board", "board", uw(BOARD["u"], BOARD["w"]),
                  [uw(BOARD["u"] - 3.5, BOARD["w"] - 3), uw(BOARD["u"] + 3.5, BOARD["w"] - 3),
                   uw(BOARD["u"] + 3.5, BOARD["w"] + 1), uw(BOARD["u"] - 3.5, BOARD["w"] + 1)]))
    for k, u in enumerate((DOOR_U[0] - 2.5, DOOR_U[1] + 1.5)):
        parts.append((f"pot_{k}", "pot", uw(u, W1 + 2.5), [uw(u - 1.5, W1 + 1), uw(u + 1.5, W1 + 1), uw(u + 1.5, W1 + 4),
                                                         uw(u - 1.5, W1 + 4)]))
    tp = [uw(U1, TARP["w"][0]), uw(U1 + TARP["depth"], TARP["w"][0])]
    parts.append(("tarp_post_0", "post", uw(U1 + TARP["depth"] - 1, TARP["w"][0] - 1), None))
    parts.append(("tarp_post_1", "post", uw(U1 + TARP["depth"] - 1, TARP["w"][1] + 1), None))
    return parts


def render_props():
    """Building as occluder; every outdoor part its own part id. -> zb, image, label image, names."""
    pts = HALL + PLANTERS[0] + PLANTERS[-1] + [uw(U1 + TARP["depth"] + 4, TARP["w"][1] - 4), uw(U1 + TARP["depth"] + 4, W1 + 30)]
    zb = canvas_for(pts, RIDGE)
    building_mass(zb, {"part": -9}, kinds=False)
    landing_and_stair(zb, {"part": -9})
    names = {}
    for pid, (name, kind, g, poly) in enumerate(outdoor_parts(), start=100):
        names[pid] = name
        d = {"part": pid}
        if kind == "table":
            dining.drum_table(zb, g, 2.5, 7.0, d, kind="drum")
        elif kind == "chair":
            u = float(np.asarray(g) @ EU)
            facing = EU if any(abs(u - t + 5.5) < 0.1 for t in TABLES_U) else -EU
            dining.chair(zb, g, tuple(facing), d, kind="chair")
        elif kind == "umbrella_pole":
            from building_kit.solids import cylinder
            cylinder(zb, g, 0.6, 0.0, UMB_RIM, "pole", d, sides=6)
        elif kind == "planter":
            extrude_polygon(zb, poly, PL["z"][1], d, kind="planter", top_kind="planter_top")
        elif kind == "counter":
            counter.counter(zb, uw(COUNTER_U[1], W1), uw(COUNTER_U[0], W1), COUNTER_DEPTH, COUNTER_H, d, kind="counter")
        elif kind == "board":
            easel.easel_board(zb, g, tuple(NV), BOARD["w_px"], BOARD["h"], BOARD["top"], d)
        elif kind == "pot":
            planter_pot.potted_plant(zb, g, 1.5, 3.0, 2.2, 5.0, d)
        elif kind == "post":
            from building_kit.solids import cylinder
            cylinder(zb, g, 0.6, 0.0, TARP["z_front"], "pole", d, sides=6)
    out = np.zeros(zb.sid.shape, np.uint8)
    tone = tones(zb.field("nx", 0.0), zb.field("ny", 0.0))
    zf = np.floor(zb.wz)
    paint(out, zb.kind_mask("drum"), "v_drum", tone)
    out[zb.kind_mask("drum") & ((zf == 2) | (zf == 5))] = P["n3"]                 # barrel hoops
    out[zb.kind_mask("drum_top")] = P["n4"]
    for k in ("chair_seat", "chair_back", "chair_seat_top"):
        paint(out, zb.kind_mask(k), "v_chair", tone)
    out[zb.kind_mask("chair_seat") & (zf < 3) & (np.mod(np.floor(zb.wx + zb.wy), 2) == 0)] = 0   # legs
    paint(out, zb.kind_mask("pole"), "v_metal", tone)
    out[zb.kind_mask("pole_top")] = P["n3"]
    paint(out, zb.kind_mask("planter"), "v_brick", tone)
    out[zb.kind_mask("planter") & (np.mod(zf, 2) == 1)] = P["warm1"]
    pt = zb.kind_mask("planter_top")
    out[pt] = P["veg2"]
    out[pt & (hash01(np.floor(zb.wx), np.floor(zb.wy), 41) < 0.4)] = P["veg3"]
    paint(out, zb.kind_mask("counter_body"), "v_counter", tone)
    paint(out, zb.kind_mask("counter_edge"), "v_counter_top", tone)
    out[zb.kind_mask("counter_top")] = P["n4"]
    paint(out, zb.kind_mask("easel_front"), "v_drum", tone)
    out[zb.kind_mask("easel_front") & (zf == BOARD["top"] - 1)] = P["n2"]
    for k in ("easel_back", "easel_leg", "easel_leg_top"):
        out[zb.kind_mask(k)] = P["earth2"]
    paint(out, zb.kind_mask("plant_pot"), "v_pot", tone)
    for k in ("plant_leaf", "plant_leaf_top", "plant_pot_top"):
        paint(out, zb.kind_mask(k), "v_leaf", tone)
    out[(zb.kind_mask("plant_leaf_top")) & (hash01(np.floor(zb.wx), np.floor(zb.wy), 42) < 0.2)] = P["warm2"]  # flowers
    part = zb.field("part", -1).astype(int)
    out[zb.depth_edges(2.5, group=part) & (part >= 100) & (out > 0)] = P["ink2"]
    out[part < 100] = 0
    lab = np.where(out > 0, part, -1)
    return zb, out, lab, names


def render_canopies():
    """Umbrella canopies and the tarp (z 1, fading), building as occluder. -> zb, image, label (umbrella k / tarp)."""
    pts = HALL + PLANTERS[0] + PLANTERS[-1] + [uw(U1 + TARP["depth"] + 4, TARP["w"][1] - 4)]
    zb = canvas_for(pts, RIDGE)
    building_mass(zb, {"part": -9}, kinds=False)
    landing_and_stair(zb, {"part": -9})
    for k, u in enumerate(UMBRELLAS_U):
        parasol.parasol(zb, uw(u, UMB_W), UMB_R, UMB_RIM, UMB_TOP, {"part": 200 + k}, kind="umb")
    awning.shed(zb, uw(U1, TARP["w"][1]), tuple(-NV), TARP["w"][1] - TARP["w"][0], TARP["depth"], TARP["z_back"],
                TARP["z_front"], {"part": 300}, valance=2.0, kind="tarp", under_kind="tarp_under")
    out = np.zeros(zb.sid.shape, np.uint8)
    tone = tones(zb.field("nx", 0.0), zb.field("ny", 0.0))
    top = zb.kind_mask("umb_top")
    paint(out, top, "v_umb", tone)
    panel = zb.field("panel", 0).astype(int)
    out[top & (np.mod(panel, 2) == 1)] = P["ink2"]
    out[top & (zb.wz >= UMB_TOP - 0.6)] = P["n3"]                                  # finial
    paint(out, zb.kind_mask("umb_valance"), "v_umb_val", tone)
    paint(out, zb.kind_mask("tarp"), "v_tarp", tone)
    paint(out, zb.kind_mask("tarp_under"), "v_tarp_under", tone)
    paint(out, zb.kind_mask("tarp_valance"), "v_tarp", tone)
    # Softened canopy fabric panel seams (gentle n1/n2 highlight instead of stark zebra bars)
    tarp_panel = zb.kind_mask("tarp")
    out[tarp_panel & (np.mod(np.floor(zb.wx * NV[0] + zb.wy * NV[1]), 8) == 0)] = P["n2"]
    out[zb.kind_mask("tarp_valance") & (np.floor(zb.wz) >= TARP["z_front"] - 1)] = P["n2"]
    part = zb.field("part", -1).astype(int)
    out[zb.depth_edges(2.5, group=part) & (part >= 200) & (out > 0)] = P["ink2"]
    out[part < 200] = 0
    return zb, out, np.where(out > 0, part, -1)


# ---- outputs ------------------------------------------------------------------------------------------------------
def footprint_game():
    lay = json.loads((ROOT / "game/data/campus_3d/campus_layout.json").read_text(encoding="utf-8"))
    rec = next(x for x in lay["records"] if x["id"] == "building_03")
    a = math.radians(-136.33982379904756); c, s_ = math.cos(a), math.sin(a)
    return [(((x + 7.53) * 256) * c - ((z + 0.41) * 256) * s_, ((x + 7.53) * 256) * s_ + ((z + 0.41) * 256) * c)
            for x, z in rec["footprint"]["polygons"][0]["outer"]]


def crop_regions(zb, img, lab, names):
    full = outline(img)
    ring = (full > 0) & (img == 0)
    lab = lab.copy()
    for dx, dy in ((-1, 0), (1, 0), (0, 1), (0, -1)):
        nb = np.roll(np.roll(lab, dy, 0), dx, 1)
        take = ring & (lab < 0) & (nb >= 0)
        lab[take] = nb[take]
    regions, tls = {}, {}
    for pid, n in names.items():
        a = np.where(lab == pid, full, 0)
        if not a.any():
            continue
        ys, xs = np.nonzero(a)
        regions[n] = a[ys.min():ys.max() + 1, xs.min():xs.max() + 1].astype(np.uint8)
        tls[n] = (int(zb.x0 + xs.min()), int(zb.y0 + ys.min()))
    return regions, tls


def outdoor(extra=None, min_width=256):
    """Render the outdoor props and canopies with the current module settings (v02 may change TABLES_U / UMBRELLAS_U
    first) and pack them, plus `extra` regions, into one atlas. -> regions, parts, canopies, rects, atlas."""
    pzb, pimg, plab, names = render_props()
    regions, tls = crop_regions(pzb, pimg, plab, names)
    czb, cimg, clab = render_canopies()
    cnames = {200 + k: f"umbrella_{k}" for k in range(len(UMBRELLAS_U))}
    cnames[300] = "tarp"
    cregions, ctls = crop_regions(czb, cimg, clab, cnames)
    atlas, rects = pack(dict(extra or {}, **regions, **cregions), min_width=min_width)
    parts = {}
    for name, kind, g, poly in outdoor_parts():
        if name not in regions:
            parts[name] = {"kind": kind, "hidden_by": "the building"}
            continue
        pivot = [int(math.floor(g[0])), int(math.floor(g[1]))]
        parts[name] = {"kind": kind, "region": rects[name], "node_pos_game_px": pivot,
                       "offset": [tls[name][0] - pivot[0], tls[name][1] - pivot[1]], "z_index": 0,
                       "collision_polygon_local": None if poly is None else
                       [[round(x - pivot[0], 1), round(y - pivot[1], 1)] for x, y in poly]}
    canopies = {}
    for k, u in enumerate(UMBRELLAS_U):
        n = f"umbrella_{k}"
        c = np.array(uw(u, UMB_W))
        area = [tuple(c + EU * UMB_R * math.cos(a) + NV * UMB_R * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 9)[:-1]]
        canopies[n] = {"region": rects[n], "node_pos_game_px": list(ctls[n]), "z_index": 1,
                       "fade_area_game_px": [[round(x, 1), round(y, 1)] for x, y in ccw(area)]}
    canopies["tarp"] = {"region": rects["tarp"], "node_pos_game_px": list(ctls["tarp"]), "z_index": 1,
                        "fade_area_game_px": [[round(x, 1), round(y, 1)] for x, y in
                                              rect(U1, U1 + TARP["depth"], TARP["w"][0], TARP["w"][1])]}
    return regions, parts, canopies, rects, atlas


def main():
    zb, full, base, upper, (cx0, cy0) = render()
    H, W = full.shape
    ox, oy = float(zb.x0 + cx0), float(zb.y0 + cy0)
    pivot_local = [PIVOT[0] - ox, PIVOT[1] - oy]
    sizes = {"base": save(base, OUT / "uit_cafe_voi_base_v01.png"), "upper": save(upper, OUT / "uit_cafe_voi_upper_v01.png")}
    fp = footprint_game()
    loc = [(x - ox, y - oy) for x, y in fp]
    mask = Image.new("1", (W, H), 0)
    ImageDraw.Draw(mask).polygon([(x - 0.5, y - 0.5) for x, y in loc], fill=1)
    fpa = np.where(np.array(mask, bool), P["warm2"], 0).astype(np.uint8)
    sizes["footprint"] = save(fpa, OUT / "uit_cafe_voi_footprint_v01.png")
    simple = rdp(loc + [loc[0]], 1.5)[:-1]
    off = max(float(edge_distance(np.array([x]), np.array([y]), fp)[0]) for x, y in HALL + ANNEX)
    (OUT / "uit_cafe_voi_footprint_v01.json").write_text(json.dumps({
        "asset": "uit_cafe_voi_footprint_v01", "canvas": [W, H], "units": "px, 1 texel = 1 game px",
        "sprite_top_left_game_px": [round(ox, 2), round(oy, 2)], "pivot_sprite_px": [round(p, 2) for p in pivot_local],
        "polygon_sprite_px": [[round(x, 1), round(y, 1)] for x, y in simple],
        "polygon_pivot_px": [[round(x - pivot_local[0], 1), round(y - pivot_local[1], 1)] for x, y in simple],
        "simplification": "Ramer-Douglas-Peucker 1.5 px of the Phase 01 footprint (campus_layout.json building_03)",
        "model_walls_max_offset_px": round(off, 1), "satellite_check": SATELLITE_NOTE}, indent=2, ensure_ascii=False),
        encoding="utf-8")

    regions, parts, canopies, rects, atlas = outdoor(min_width=256)
    sizes["outdoor"] = save(atlas, OUT / "uit_cafe_voi_outdoor_v01.png")
    entrance = uw((DOOR_U[0] + DOOR_U[1]) / 2, W1 + 12.0)
    trigger = uw((DOOR_U[0] + DOOR_U[1]) / 2, PL["w"][1] + 4.0)

    def point(gxy, tag, z=0.0, **kw):
        gx, gy = gxy
        return dict(id=tag, game_px=[round(gx, 1), round(gy, 1)], height_px=round(z, 1),
                    sprite_px=[round(gx - ox, 1), round(gy - z - oy, 1)],
                    pivot_px=[round(gx - PIVOT[0], 1), round(gy - PIVOT[1], 1)], **kw)
    facing = round(math.degrees(math.atan2(NV[1], NV[0])) % 360, 1)
    lm = {
        "asset": "uit_cafe_voi_landmarks_v01", "frame": G["frame"],
        "pivot": {"game_px": PIVOT, "sprite_px": [round(p, 2) for p in pivot_local], "rule": G["pivot_rule"]},
        "base_upper_split": {"height_px": BASE_TOP, "rule": "wall pixels below 12 px and the stair's lower steps go to "
                             "base; the rest of the walls, the roofs, the landing and its rails go to upper. One canvas."},
        "y_sort_note": "Proposed PD-030: PD-029's method for the building (base under the player, 16 px upper screen "
                       "columns); umbrellas and the tarp at z 1 under CanopyFade areas (PD-027); tables, chairs, poles, "
                       "planters, counter, pots and the board are Y-sorted props with small footprints.",
        "landmarks": [
            point(entrance, "main_entrance", kind="entrance", facing_deg=facing, verified=False,
                  source="The double door of the front face (model, u %.0f-%.0f); ground point on the front strip in "
                         "front of it." % tuple(DOOR_U)),
            point(trigger, "visited_trigger", kind="trigger", radius_px=32, verified=False,
                  source="Centre of the loc_cafe_voi LocationTrigger: the gap in the brick planters in front of the door."),
            point(uw((COUNTER_U[0] + COUNTER_U[1]) / 2, W1 + COUNTER_DEPTH + 7), "counter", kind="counter",
                  facing_deg=facing, verified=False,
                  source="Game choice: a counter against the front wall beside the door; the photos do not show it."),
            point(uw(BOARD["u"], BOARD["w"] + 6), "info_board", z=BOARD["top"], kind="info_board", facing_deg=facing,
                  verified=False, source="Game choice: a white board on an easel at the door gap (kit easel)."),
            point(uw(STAIR["u"], STAIR["w_bottom"] + 4), "stair_foot", kind="feature", verified=False,
                  source="Owner (2026-11-09): stair, landing and tarp at the north-east end, where the model's small "
                         "roof is; the run is a game choice."),
        ],
        "tables": [{"name": f"table_{k}", "game_px": [round(v, 1) for v in uw(u, TABLE_W)]} for k, u in enumerate(TABLES_U)],
        "floors": {"total": 1, "wall_top_px": round(WALL_TOP, 1), "eave_px": EAVE, "ridge_px": RIDGE,
                   "landing_px": LANDING["z"], "basis": "model hall and roof; landing from the model's small roof"},
        "not_drawn": ["Lettering on the umbrellas' valances (brand text)", "Hanging baskets (too small at this scale)",
                      "The lamp post at the south-west corner (model)"],
    }
    (OUT / "uit_cafe_voi_landmarks_v01.json").write_text(json.dumps(lm, indent=2, ensure_ascii=False), encoding="utf-8")
    (OUT / "uit_cafe_voi_outdoor_v01.json").write_text(json.dumps({
        "asset": "uit_cafe_voi_outdoor_v01", "frame": "game px", "texture": "uit_cafe_voi_outdoor_v01.png",
        "parts": parts, "canopies": canopies}, indent=2, ensure_ascii=False), encoding="utf-8")
    gap = 8
    sheet = np.full((H + 2 * gap, 3 * W + 4 * gap), P["ink2"], np.uint8)
    sheet[gap:gap + H, gap:gap + W] = np.where(full > 0, full, P["n1"])
    sheet[gap:gap + H, 2 * gap + W:2 * gap + 2 * W] = np.where(base > 0, base, P["n1"])
    sheet[gap:gap + H, 3 * gap + 2 * W:3 * gap + 3 * W] = np.where(upper > 0, upper, np.where(fpa > 0, P["warm1"], P["n1"]))
    to_rgba(sheet).save(REV / "cafe_voi_layers_v01_1x.png")
    assert ((base > 0) & (upper > 0)).sum() == 0
    print("sizes", sizes, "pivot", pivot_local, "top-left", (ox, oy), "walls vs layout max px", round(off, 1),
          "parts", len(regions), "canopies", len(canopies))


if __name__ == "__main__":
    main()
