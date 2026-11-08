"""Code-drawn draft of Tòa D (v01): base + upper sprites, footprint and landmarks.

Geometry: ../blender/building_d_geometry_v01.json (measured from NewMap.glb in uit_building_d_v01.blend), in D's own
axes (u along the long axis, w out of the front long face). One storey: walls to 26 px, eaves at 28 px.
Owner's choices (2026-11-08), after the real photo images/locations/toad/1.webp and the local 360 view 'Cổng B':
- a hipped blue roof (the model has a flat roof behind a blue fascia): eaves at 28 px with the model's 5 px overhang,
  ridge at the model's parapet top (55 px);
- a white porch on two posts in front of the double door of the front long face (the model's porch at the far short end
  is not drawn).
Colours from the photo: light-blue walls, white fascia and porch, glass door and windows with white frames, a red
banner on the porch fascia and a white sign board on the wall. Window and door positions are the model's; the sign and
banner positions are game choices.
Run from this folder:  python building_d_v01.py   -> ../export_draft/, ../review/ (layers sheet)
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
from building_kit.facade import extrude_polygon                            # noqa: E402
from building_kit.ramps import paint, register                             # noqa: E402
from building_kit.solids import box, ccw, edge_distance                    # noqa: E402
from building_kit.window_bay import BayStyle, paint_bays                   # noqa: E402
from building_kit.helpers import tones, split, rdp                         # noqa: E402
from building_kit import canopy, pitched_roof                               # noqa: E402

OUT, REV = SRC / "export_draft", SRC / "review"
G = json.loads((SRC / "blender/building_d_geometry_v01.json").read_text(encoding="utf-8"))
EU = np.array(G["axes"]["long_axis_u"]); NV = np.array(G["axes"]["front_normal_w"])
PIVOT = G["pivot_px"]
BOX = G["box"]
U0, U1 = BOX["u"]; W0, W1 = BOX["w"]
WALL = 26.0
EAVE = 28.0
OVERHANG = G["eave"]["overhang_px"]
RIDGE = G["model_roof"]["parapet_top_px"]                    # 55
BASE_TOP = 12.0                                              # base = the lower half of the walls (plinth, sills)
DOOR = G["front_face"]["doors"][0]
WINDOWS = G["front_face"]["windows"]
PORCH_DEPTH, PORCH_Z0, PORCH_Z1 = 24.0, 23.0, 25.5
PORCH_HALF = (DOOR["u"][1] - DOOR["u"][0]) / 2 + 9
SIGN_U, SIGN_Z = (WINDOWS[0]["u"][1] + 2, DOOR["u"][0] - 3), (12.0, 22.0)   # between the first windows and the door
SATELLITE_NOTE = ("Not checked closely: in the Esri satellite view (viewed only, 2026-11-08) the building is small and "
                  "under trees. The footprint is the Phase 01 layout's (building_01), the wall box the model's.")

register({
    "d_wall":       {"L": "cool3", "M": "cool3", "S": "cool2"},
    "d_wall_dark":  {"L": "cool2", "M": "cool2", "S": "cool1"},
    "d_fascia":     {"L": "n4", "M": "n4", "S": "n3"},
    "d_glass":      {"L": "cool1", "M": "cool1", "S": "ink2"},
    "d_glass_hi":   {"L": "cool2", "M": "cool2", "S": "cool1"},
    "d_frame":      {"L": "n4", "M": "n4", "S": "n3"},
    "d_sill":       {"L": "n4", "M": "n3", "S": "n2"},
    "d_roof":       {"L": "cool2", "M": "cool2", "S": "cool1"},
    "d_roof_course": {"L": "cool1", "M": "cool1", "S": "ink2"},
    "d_roof_ridge": {"L": "cool3", "M": "cool3", "S": "cool2"},
    "d_porch":      {"L": "n4", "M": "n4", "S": "n3"},
    "d_post":       {"L": "n4", "M": "n4", "S": "n3"},
})


def uw(u, w):
    return tuple(EU * u + NV * w)


def rect(u0, u1, w0, w1):
    return ccw([uw(u0, w1), uw(u1, w1), uw(u1, w0), uw(u0, w0)])


WALLS = rect(U0, U1, W0, W1)
DOOR_U = (DOOR["u"][0] + DOOR["u"][1]) / 2
PORCH = rect(DOOR_U - PORCH_HALF, DOOR_U + PORCH_HALF, W1, W1 + PORCH_DEPTH)
POSTS = [uw(DOOR_U - PORCH_HALF + 2, W1 + PORCH_DEPTH - 2), uw(DOOR_U + PORCH_HALF - 2, W1 + PORCH_DEPTH - 2)]


def build():
    pts = np.array(rect(U0 - 12, U1 + 12, W0 - 12, W1 + PORCH_DEPTH + 4))
    x0 = math.floor(pts[:, 0].min()) - 12
    y0 = math.floor(pts[:, 1].min() - RIDGE) - 12
    w = math.ceil(pts[:, 0].max()) - x0 + 12
    h = math.ceil(max(PIVOT[1], pts[:, 1].max())) - y0 + 12
    zb = ZBuffer(w, h, x0, y0)
    extrude_polygon(zb, WALLS, WALL, {"part": 0}, kind="wall", top_kind="wall_top")
    extrude_polygon(zb, rect(U0 - OVERHANG, U1 + OVERHANG, W0 - OVERHANG, W1 + OVERHANG), EAVE, {"part": 1}, z0=WALL,
                    kind="fascia", top_kind="fascia_top")
    centre = uw((U0 + U1) / 2, (W0 + W1) / 2)
    pitched_roof.hip_roof(zb, centre, EU, NV, U1 - U0, W1 - W0, EAVE, RIDGE, OVERHANG, {"part": 2}, prefix="d_roof")
    canopy.roof_slab(zb, PORCH, PORCH_Z0, PORCH_Z1, {"part": 3}, kind="porch_edge", top_kind="porch_top")
    for k, p in enumerate(POSTS):
        box(zb, p, 2.5, 2.5, 0.0, PORCH_Z0, "post", {"part": 10 + k})
    return zb


def shade(zb: ZBuffer) -> np.ndarray:
    out = np.zeros(zb.sid.shape, np.uint8)
    z, gx, gy = zb.wz, zb.wx, zb.wy
    nx, ny = zb.field("nx", 0.0), zb.field("ny", 0.0)
    tone = tones(nx, ny)
    u = gx * EU[0] + gy * EU[1]
    w = gx * NV[0] + gy * NV[1]
    front = (nx * NV[0] + ny * NV[1]) > 0.9

    m = zb.kind_mask("wall")
    paint(out, m, "d_wall", tone)
    paint(out, m & (z < 2), "d_wall_dark", tone)                              # plinth
    mat = {"glass": "d_glass", "glass_hi": "d_glass_hi", "frame": "d_frame", "sill": "d_sill"}
    for win in WINDOWS:
        st = BayStyle(pitch=10000.0, win_x0=win["u"][0], win_w=win["u"][1] - win["u"][0],
                      win_v0=int(round(win["z"][0])), win_v1=int(round(win["z"][1])), mullions=1, sill=True)
        paint_bays(out, m & front, u, np.floor(z), tone, st, mat=mat)
    door = m & front & (u >= DOOR["u"][0]) & (u < DOOR["u"][1]) & (z < DOOR["z"][1])
    paint(out, door, "d_glass", tone)
    paint(out, door & (np.floor(z) == math.floor(DOOR["z"][1]) - 1), "d_glass_hi", tone)
    rel = u - DOOR["u"][0]
    dw = DOOR["u"][1] - DOOR["u"][0]
    paint(out, door & ((rel < 1) | (rel >= dw - 1) | (np.abs(rel - dw / 2) < 0.5) | (np.floor(z) == math.floor(DOOR["z"][1]) - 1)),
          "d_frame", tone)
    sign = m & front & (u >= SIGN_U[0]) & (u < SIGN_U[1]) & (z >= SIGN_Z[0]) & (z < SIGN_Z[1])
    out[sign] = P["n4"]
    srel = u - SIGN_U[0]
    out[sign & (np.floor(z) == SIGN_Z[0] + 2) & (np.mod(np.floor(srel), 3) != 2) & (srel > 2) & (srel < SIGN_U[1] - SIGN_U[0] - 2)] = P["cool1"]
    out[sign & ((srel < 0.6) | (srel >= SIGN_U[1] - SIGN_U[0] - 0.6) | (np.floor(z) == SIGN_Z[0]))] = P["n2"]

    paint(out, zb.kind_mask("fascia"), "d_fascia", tone)
    roof = zb.kind_mask("d_roof_slope")
    ridge = roof & (z >= RIDGE - 1.2)
    hips = np.zeros(roof.shape, bool)
    d_end = np.minimum(np.abs(u - U0 + OVERHANG), np.abs(U1 + OVERHANG - u))
    d_side = np.minimum(np.abs(w - W0 + OVERHANG), np.abs(W1 + OVERHANG - w))
    hips |= roof & (np.abs(d_end - d_side) < 0.8)
    pitched_roof.paint_tiles(out, roof, z * 2.0, tone, course=3.0, ridge_mask=ridge | hips, prefix="d_roof")  # a course every 1.5 px of rise
    paint(out, zb.kind_mask("porch_top"), "d_porch", tone)
    pe = zb.kind_mask("porch_edge")
    paint(out, pe, "d_porch", tone)
    banner = pe & front & (np.abs(u - DOOR_U) < PORCH_HALF - 3)
    out[banner] = P["warm1"]
    out[banner & (hash01(np.floor(u), np.floor(z), 4) < 0.35)] = P["warm3"]
    paint(out, zb.kind_mask("post"), "d_post", tone)
    out[zb.kind_mask("post_top")] = P["n4"]

    part = zb.field("part", -1).astype(int)
    e = zb.depth_edges(3.0, group=part)
    thin = zb.kind_mask("post") | zb.kind_mask("post_top")
    out[e & ~thin] = P["ink2"]
    return out


def render(post_shade=None):
    zb = build()
    img = shade(zb)
    if post_shade:
        post_shade(zb, img)
    full, base, upper = split(zb, img, BASE_TOP, upper_kinds=("d_roof_slope", "fascia", "fascia_top", "porch_top",
                                                              "porch_edge", "post_top", "wall_top"))
    ys, xs = np.nonzero(full)
    cx0, cy0, cx1, cy1 = xs.min(), ys.min(), xs.max(), ys.max()
    crop = lambda a: a[cy0:cy1 + 1, cx0:cx1 + 1].copy()
    return zb, crop(full), crop(base), crop(upper), (int(cx0), int(cy0))


def footprint_game():
    lay = json.loads((ROOT / "game/data/campus_3d/campus_layout.json").read_text(encoding="utf-8"))
    rec = next(x for x in lay["records"] if x["id"] == "building_01")
    a = math.radians(-136.33982379904756); c, s_ = math.cos(a), math.sin(a)
    return [(((x + 7.53) * 256) * c - ((z + 0.41) * 256) * s_, ((x + 7.53) * 256) * s_ + ((z + 0.41) * 256) * c)
            for x, z in rec["footprint"]["polygons"][0]["outer"]]


def main():
    zb, full, base, upper, (cx0, cy0) = render()
    H, W = full.shape
    ox, oy = float(zb.x0 + cx0), float(zb.y0 + cy0)
    pivot_local = [PIVOT[0] - ox, PIVOT[1] - oy]
    sizes = {"base": save(base, OUT / "uit_building_d_base_v01.png"),
             "upper": save(upper, OUT / "uit_building_d_upper_v01.png")}
    fp = footprint_game()
    loc = [(x - ox, y - oy) for x, y in fp]
    mask = Image.new("1", (W, H), 0)
    ImageDraw.Draw(mask).polygon([(x - 0.5, y - 0.5) for x, y in loc], fill=1)
    fpa = np.where(np.array(mask, bool), P["warm2"], 0).astype(np.uint8)
    sizes["footprint"] = save(fpa, OUT / "uit_building_d_footprint_v01.png")
    simple = rdp(loc + [loc[0]], 1.5)[:-1]
    off = max(float(edge_distance(np.array([x]), np.array([y]), fp)[0]) for x, y in WALLS)
    (OUT / "uit_building_d_footprint_v01.json").write_text(json.dumps({
        "asset": "uit_building_d_footprint_v01", "canvas": [W, H], "units": "px, 1 texel = 1 game px",
        "sprite_top_left_game_px": [round(ox, 2), round(oy, 2)], "pivot_sprite_px": [round(p, 2) for p in pivot_local],
        "polygon_sprite_px": [[round(x, 1), round(y, 1)] for x, y in simple],
        "polygon_pivot_px": [[round(x - pivot_local[0], 1), round(y - pivot_local[1], 1)] for x, y in simple],
        "simplification": "Ramer-Douglas-Peucker 1.5 px of the Phase 01 footprint (campus_layout.json building_01)",
        "model_walls_max_offset_px": round(off, 1), "satellite_check": SATELLITE_NOTE}, indent=2, ensure_ascii=False),
        encoding="utf-8")

    def point(gxy, tag, z=0.0, **kw):
        gx, gy = gxy
        return dict(id=tag, game_px=[round(gx, 1), round(gy, 1)], height_px=round(z, 1),
                    sprite_px=[round(gx - ox, 1), round(gy - z - oy, 1)],
                    pivot_px=[round(gx - PIVOT[0], 1), round(gy - PIVOT[1], 1)], **kw)
    facing = round(math.degrees(math.atan2(NV[1], NV[0])) % 360, 1)
    mp = G["model_porch"]
    lm = {
        "asset": "uit_building_d_landmarks_v01", "frame": G["frame"],
        "pivot": {"game_px": PIVOT, "sprite_px": [round(p, 2) for p in pivot_local], "rule": G["pivot_rule"]},
        "base_upper_split": {"height_px": BASE_TOP, "rule": "wall pixels below 12 px (plinth, lower wall, sills) go to "
                             "base; the rest of the walls, the porch, the fascia and the roof go to upper. One canvas."},
        "y_sort_note": "PD-028 (owner, 2026-11-08): at integration the upper is cut into 16 px strips along D's long axis, "
                       "each sorted at its front-most ground point, as for Tòa C and Tòa E.",
        "landmarks": [
            point(uw(DOOR_U, W1 + PORCH_DEPTH + 10), "main_entrance", kind="entrance", facing_deg=facing,
                  width_px=round(DOOR["u"][1] - DOOR["u"][0], 1), verified=False,
                  source="Real photo images/locations/toad/1.webp: a glass door under a white porch on two posts. Door "
                         "position from NewMap.glb (the double door of the front long face); the porch in front of it is "
                         "the owner's choice (2026-11-08). Ground point in front of the porch."),
            point(uw(DOOR_U + PORCH_HALF + 30, W1 + 22), "info_board", kind="info_board", facing_deg=facing, verified=False,
                  source="Game choice: beside the porch. Sprite: reuse uit_notice_board_v01. The photo shows a large blue "
                         "'SAY HI UIT K2025' board beside the building; the model has two 26 px posts behind the far end "
                         "(see links)."),
            point(uw(DOOR_U, W1 + 12), "porch", z=PORCH_Z1, kind="feature", verified=False,
                  source="White porch roof (23-25.5 px) on two posts with a red banner on its fascia (photo)."),
        ],
        "model_porch_not_drawn": {"u": mp["u"], "w": mp["w"], "z": mp["z"], "note": mp["note"]},
        "links": {"items": G["links"]["items"], "note": G["links"]["note"] + " The two 'Sree_Nails_4' items are 26 px "
                  "posts behind the far end (a sign or billboard frame); not drawn."},
        "floors": {"total": 1, "wall_px": WALL, "eave_px": EAVE, "ridge_px": RIDGE,
                   "basis": "model wall box; roof form after the real photo (owner, 2026-11-08)"},
    }
    (OUT / "uit_building_d_landmarks_v01.json").write_text(json.dumps(lm, indent=2, ensure_ascii=False), encoding="utf-8")
    gap = 8
    sheet = np.full((H + 2 * gap, 3 * W + 4 * gap), P["ink2"], np.uint8)
    sheet[gap:gap + H, gap:gap + W] = np.where(full > 0, full, P["n1"])
    sheet[gap:gap + H, 2 * gap + W:2 * gap + 2 * W] = np.where(base > 0, base, P["n1"])
    sheet[gap:gap + H, 3 * gap + 2 * W:3 * gap + 3 * W] = np.where(upper > 0, upper, np.where(fpa > 0, P["warm1"], P["n1"]))
    to_rgba(sheet).save(REV / "building_d_layers_v01_1x.png")
    assert ((base > 0) & (upper > 0)).sum() == 0
    assert (np.where(base > 0, base, upper) == full).all()
    print("sizes", sizes, "pivot", pivot_local, "top-left", (ox, oy), "walls vs layout max px", round(off, 1))


if __name__ == "__main__":
    main()
