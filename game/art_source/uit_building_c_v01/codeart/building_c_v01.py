"""Code-drawn draft of Tòa C (v01): base + upper sprites, footprint and landmarks.

Geometry: ../blender/building_c_geometry_v01.json (measured from NewMap.glb in uit_building_c_v01.blend). Heights 1:1
with the model (owner's choice 2026-11-08): ground floor 35 px, two 32 px storeys, wing roofs at 104, the lobby block
at 113, three stair towers at 124-126. Two long wings with open galleries round two courtyards, a lobby block with an
open, pillared ground floor (Sảnh C) and a west block.
Colours: the local UIT 360 views 'Sân trước tòa C' and 'Sảnh tòa C' and the real photo images/locations/toac/1.webp
(sky-blue walls, darker blue box sun hoods, white louvres on the gable ends, stone-clad pillars in the lobby), roofs
after the satellite view (light wing roofs, red-orange roofs on the lobby and west blocks).
Run from this folder:  python building_c_v01.py   -> ../export_draft/, ../review/ (layers sheet)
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
from building_kit.projection import Surface, ZBuffer                       # noqa: E402
from building_kit.facade import extrude_polygon, LIGHT                     # noqa: E402
from building_kit.ramps import paint, register                             # noqa: E402
from building_kit.roof import paint_flat_roof                              # noqa: E402
from building_kit.solids import box, edge_distance                         # noqa: E402
from building_kit.window_bay import BayStyle, paint_bays                   # noqa: E402
from building_kit.railing import paint_corridor                            # noqa: E402
from building_kit.sunshade import hood_boxes                               # noqa: E402
from building_kit.louver import paint_louvers                              # noqa: E402
from building_kit.helpers import tones, split, rdp                         # noqa: E402

OUT, REV = SRC / "export_draft", SRC / "review"
G = json.loads((SRC / "blender/building_c_geometry_v01.json").read_text(encoding="utf-8"))
EU = np.array(G["axes"]["long_axis_u"]); NV = np.array(G["axes"]["front_normal_v"])
PIVOT = G["pivot_px"]
GF = 35                                   # ground floor top (floor-2 slab)
PER = 32
SLABS = G["floor_module"]["slabs_px"]     # 35, 67, 99
FLOORS = [0, GF - 3, GF - 3 + PER]        # storey bases for windows/hoods: the model's bands repeat every 32 px from 0
WING_TOP = 105.0                          # wing parapet top (model 105.4)
BASE_TOP = GF                             # base sprite = the ground floor storey
BAYS = G["north_bays"]
PITCH = BAYS["pitch_px"]
PIL0 = BAYS["pilasters_u"][0]
WIN = [w["u_in_bay"] for w in BAYS["windows"]]              # [[8, 18], [21, 31]]
WIN_Z = (11, 26)                                             # glass 10.9-26.8 above each storey base
HOOD_Z = tuple(BAYS["hood"]["band_z"][0])                    # (29.4, 34.7)
HOOD_D = max(3.0, BAYS["hood"]["proud_px"])
WINGS = G["wings"]; COURTS = G["courtyards"]
LOBBY = G["lobby_block"][0]; WEST = G["west_block"][0]
TOWERS = G["stair_towers"]
PILOTIS = G["pilotis"]["lobby"]
SATELLITE_NOTE = ("Compared by eye with the Esri World Imagery satellite view (2026-11-08, viewed in the browser only; "
                  "the Google Maps pane would not zoom): two long light-roofed wings round a dark courtyard, a "
                  "red-orange roofed cross block towards the east end (the lobby), a small red-roofed block at the "
                  "west end, Tòa E just north-west. Same layout as the model; not traced, no scale calibration.")

register({
    "c_wall":       {"L": "cool3", "M": "cool3", "S": "cool2"},
    "c_wall_dark":  {"L": "cool2", "M": "cool2", "S": "cool1"},
    "c_pilaster":   {"L": "n4", "M": "n4", "S": "cool3"},
    "c_hood":       {"L": "cool2", "M": "cool2", "S": "cool1"},
    "c_hood_top":   {"L": "cool3", "M": "cool3", "S": "cool3"},
    "c_glass":      {"L": "cool1", "M": "cool1", "S": "ink2"},
    "c_glass_hi":   {"L": "cool2", "M": "cool2", "S": "cool1"},
    "c_win_frame":  {"L": "n4", "M": "n4", "S": "n3"},
    "c_sill":       {"L": "n4", "M": "n3", "S": "n2"},
    "c_white":      {"L": "n4", "M": "n4", "S": "n3"},
    "c_white_dark": {"L": "n3", "M": "n3", "S": "n2"},
    "c_louver":     {"L": "n4", "M": "n4", "S": "n3"},
    "c_louver_gap": {"L": "n2", "M": "n2", "S": "n1"},
    "c_louver_frame": {"L": "n3", "M": "n3", "S": "n2"},
    "c_stone":      {"L": "n4", "M": "n3", "S": "n2"},
    "c_stone_dark": {"L": "n2", "M": "n2", "S": "n1"},
    "c_void":       {"L": "n1", "M": "ink2", "S": "ink2"},
    "c_slab":       {"L": "n4", "M": "n4", "S": "n3"},
})


def uv(u, v):
    return tuple(EU * u + NV * v)


def rect(r, pad=0.0):
    """(u, v) rectangle -> game polygon, counter-clockwise on screen."""
    (u0, u1), (v0, v1) = r["u"], r["v"]
    pts = [uv(u0 - pad, v1 + pad), uv(u1 + pad, v1 + pad), uv(u1 + pad, v0 - pad), uv(u0 - pad, v0 - pad)]
    a = sum(pts[i][0] * pts[i - 1][1] - pts[i - 1][0] * pts[i][1] for i in range(4))
    return pts if a > 0 else pts[::-1]


def R(u0, u1, v0, v1):
    return {"u": [u0, u1], "v": [v0, v1]}


def gallery_strips():
    """Open galleries round each courtyard: north and south strips over the courtyard's length, plus an end strip
    where the courtyard stops short of the next solid block (the east courtyard's east end)."""
    wn = max(WINGS, key=lambda r: r["v"][1])           # north wing (largest v)
    ws = min(WINGS, key=lambda r: r["v"][1])
    v_in_n, v_in_s = wn["v"][0], ws["v"][1]             # inner faces of the wings
    u_end = max(r["u"][1] for r in WINGS)
    out = []
    for c in COURTS:
        (u0, u1), (v0, v1) = c["u"], c["v"]
        out.append(R(u0, u1, v1, v_in_n))
        out.append(R(u0, u1, v_in_s, v0))
        if u_end - u1 > 3 and not (LOBBY["u"][0] - 2 <= u1 <= LOBBY["u"][0] + 2):
            out.append(R(u1, u_end, v_in_s, v_in_n))
    return out


GALLERIES = gallery_strips()
PILASTERS = BAYS["pilasters_u"]
WEST_COLS = sorted({p["center_uv"][0] for p in G["pilotis"]["west"]})


def bay_origin(r):
    """Bay phase of a block: its first measured pilaster (wings) or wall column (west block)."""
    inside = [p for p in (PILASTERS if r is not WEST else WEST_COLS) if r["u"][0] - 2 <= p <= r["u"][1] + 2]
    return float(inside[0])


def bay_u(u):
    """u relative to the bay phase of the block each pixel belongs to (by u range)."""
    out = u - PIL0
    for r in WINGS + [WEST]:
        sel = (u >= r["u"][0] - 1) & (u <= r["u"][1] + 1)
        out = np.where(sel, u - bay_origin(r), out)
    return out


def build(min_hood: float = 0.0):
    """min_hood > 0 (v02): skip hoods of partial bays narrower than that at the block ends."""
    polys = [rect(r) for r in WINGS + GALLERIES + [LOBBY, WEST] + TOWERS]
    pts = np.array([p for poly in polys for p in poly])
    x0 = math.floor(pts[:, 0].min()) - 12
    y0 = math.floor(pts[:, 1].min() - 130) - 12
    w = math.ceil(pts[:, 0].max()) - x0 + 12
    h = math.ceil(max(PIVOT[1], pts[:, 1].max())) - y0 + 12
    zb = ZBuffer(w, h, x0, y0)
    part = 0
    for r in WINGS:
        extrude_polygon(zb, rect(r), WING_TOP, {"part": part}, kind="wing", top_kind="roof"); part += 1
    for r in GALLERIES:
        extrude_polygon(zb, rect(r), SLABS[-1], {"part": part}, kind="gallery", top_kind="gallery_roof"); part += 1
    for c in COURTS:
        zb.add([(x, y, 0.0) for x, y in rect(c)], Surface("yard", (0.0, 0.0, 1.0), {"part": part})); part += 1
    # lobby block: closed upper storeys over an open, pillared ground floor (Sảnh C)
    extrude_polygon(zb, rect(LOBBY), LOBBY["roof_z"], {"part": part}, z0=GF, kind="lobby", top_kind="lobby_roof")
    part += 1
    extrude_polygon(zb, rect(LOBBY, pad=-6), GF, {"part": part}, kind="lobby_in", top_kind="lobby_in_top"); part += 1
    for k, p in enumerate(PILOTIS):
        c = uv(*p["center_uv"])
        box(zb, c, 5.0, 5.0, 0, GF, "pier", {"part": part}); part += 1
    extrude_polygon(zb, rect(WEST), WEST["roof_z"], {"part": part}, kind="west", top_kind="west_roof"); part += 1
    for r in TOWERS:
        extrude_polygon(zb, rect(r), r["roof_z"], {"part": part}, kind="tower", top_kind="tower_roof"); part += 1
    # box sun hoods on the north faces of the wings (360: one hood per bay and storey, with side fins)
    for r in WINGS + [WEST]:
        if r is not WEST and r["v"][1] < max(w["v"][1] for w in WINGS):
            continue                                     # south wing: hoods face away from the camera
        vf = r["v"][1]
        ua, ub = r["u"][1], r["u"][0]                    # a -> b runs east -> west so the outward normal is +v
        o = bay_origin(r)
        k0 = math.floor((ub - o) / PITCH)
        starts = [ua - (o + k * PITCH + PITCH) for k in range(k0, k0 + int((ua - ub) / PITCH) + 2)]
        if min_hood > 0:
            starts = [st for st in starts if min(st + PITCH - 1.2, ua - ub) - max(st + 1.2, 0.0) >= min_hood]
        hood_boxes(zb, uv(ua, vf), uv(ub, vf), starts, 1.2, PITCH - 2.4, FLOORS if r is not WEST else FLOORS[1:],
                   HOOD_Z, HOOD_D, fin_down=7.0, fin_w=2.0, data={"part": part})
        part += 1
    # west end of the west block: hoods over the floor 2-3 windows (model), a -> b runs north -> south (normal -u)
    (u0, _), (v0, v1) = WEST["u"], WEST["v"]
    starts = [v1 - (v0 + (k + 1) * PITCH) for k in range(int((v1 - v0) / PITCH) + 1)]
    hood_boxes(zb, uv(u0, v1), uv(u0, v0), starts, 1.2, PITCH - 2.4, FLOORS[1:], HOOD_Z, HOOD_D, fin_down=7.0,
               fin_w=2.0, data={"part": part})
    return zb


def shade(zb: ZBuffer) -> np.ndarray:
    out = np.zeros(zb.sid.shape, np.uint8)
    z, gx, gy = zb.wz, zb.wx, zb.wy
    nx, ny = zb.field("nx", 0.0), zb.field("ny", 0.0)
    tone = tones(nx, ny)
    u = gx * EU[0] + gy * EU[1]
    v = gx * NV[0] + gy * NV[1]
    facing_n = (nx * NV[0] + ny * NV[1]) > 0.9
    facing_w = (nx * EU[0] + ny * EU[1]) < -0.9
    s = np.where(facing_n, u, v)                         # distance along the facade for the visible faces

    def storey(zz):
        k = np.clip(np.floor(zz / PER), 0, 2)
        return zz - k * PER, k

    # ---- wings: sky-blue walls, pilasters each bay, two windows per bay and storey, white louvres on gable ends ----
    m = zb.kind_mask("wing")
    paint(out, m, "c_wall", tone)
    sz, _ = storey(z)
    ub_ = bay_u(u)
    bay = np.mod(ub_, PITCH)
    north = m & facing_n
    pil = north & ((bay < 1.3) | (bay >= PITCH - 1.3))
    paint(out, pil & (bay < 1.3) & (bay >= 0.3), "c_pilaster", tone)
    paint(out, pil & (bay >= PITCH - 1.3), "c_wall_dark", tone)
    win_mat = {"glass": "c_glass", "glass_hi": "c_glass_hi", "frame": "c_win_frame", "sill": "c_sill"}
    for x0, x1 in WIN:
        st = BayStyle(pitch=PITCH, win_x0=x0, win_w=x1 - x0, win_v0=WIN_Z[0], win_v1=WIN_Z[1], mullions=1, sill=True)
        paint_bays(out, north & ~pil, ub_, np.floor(sz), tone, st, mat=win_mat)
    gable = m & facing_w
    panels = []
    for r in WINGS:
        (v0, v1) = r["v"]
        mid = (v0 + v1) / 2
        for base in FLOORS:
            panels.append((mid - 12, mid + 12, base + 8, base + 26))
    paint_louvers(out, gable, v, z, tone, panels, pitch=3, frame=1, prefix="c_louver")
    paint(out, m & (z >= WING_TOP - 2), "c_white", tone)                        # parapet coping
    paint(out, m & (z < 1.5), "c_wall_dark", tone)

    # ---- galleries facing the courtyards: slab edges, white railing, dark corridor with doors ----------------------
    m = zb.kind_mask("gallery")
    for k, base in enumerate([0] + SLABS[:-1]):
        top = SLABS[k]
        band = m & (z >= base) & (z < top)
        rel = np.floor(z - base)
        paint_corridor(out, band, s, rel, tone, 0, int(top - base) - 1, rail_v=int(top - base) - 12,
                       post_pitch=3, door_pitch=PITCH / 2, door_w=7)
        paint(out, band & (rel >= top - base - 3), "c_slab", tone)           # floor slab edge under the next storey
    paint(out, m & (z < 1.5), "c_wall_dark", tone)
    out[zb.kind_mask("gallery_roof")] = P["n3"]

    # ---- courtyards: lawn with a paved rim ------------------------------------------------------------------------
    m = zb.kind_mask("yard")
    out[m] = P["veg2"]
    out[m & (hash01(np.floor(gx), np.floor(gy), 4) < 0.08)] = P["veg3"]
    rim = np.zeros(m.shape, bool)
    for c in COURTS:
        (u0, u1), (v0, v1) = c["u"], c["v"]
        inside_c = (u >= u0) & (u <= u1) & (v >= v0) & (v <= v1)
        rim |= inside_c & ((u - u0 < 4) | (u1 - u < 4) | (v - v0 < 4) | (v1 - v < 4))
    out[m & rim] = P["n3"]

    # ---- lobby block: blue frame, open loggias with white railings (floors 2-3), open ground floor --------------
    m = zb.kind_mask("lobby")
    paint(out, m, "c_wall", tone)
    cols = sorted({round(p["center_uv"][0]) for p in PILOTIS})
    near_col = np.zeros(m.shape, bool)
    for cu in cols + list(LOBBY["u"]):
        near_col |= np.abs(u - cu) < 3.5
    open_ = m & facing_n & ~near_col & (z >= GF + 3) & (z < SLABS[-1]) & (np.mod(z - GF, PER) >= 3)
    paint(out, open_, "c_void", tone)
    rail_z = np.mod(z - GF, PER)
    rail = open_ & (rail_z < 13)
    paint(out, rail, "c_white", tone)
    gaps = rail & (rail_z >= 5) & (rail_z < 12) & (np.mod(np.floor(u), 3) == 1)   # balusters (360 'Sảnh tòa C')
    paint(out, gaps, "c_void", tone)
    paint(out, open_ & (np.floor(rail_z) == 3), "c_white_dark", tone)
    paint(out, m & ~open_ & ((np.mod(z - GF, PER) < 3) | (z >= SLABS[-1])), "c_wall_dark", tone)
    paint(out, m & (z >= LOBBY["roof_z"] - 2), "c_white", tone)
    paint(out, zb.kind_mask("lobby_in"), "c_void", tone)
    lin = zb.kind_mask("lobby_in")
    far = lin & (np.mod(np.floor(u), 9) < 2) & (z > 6)                       # light from the far (south) side
    paint(out, far, "c_stone_dark", tone)
    out[lin & (z < 1.5)] = P["n2"]
    m = zb.kind_mask("pier")
    paint(out, m, "c_stone", tone)
    paint(out, m & (hash01(np.floor(gx + gy), np.floor(z), 12) < 0.15), "c_stone_dark", tone)
    paint(out, m & (z < 6), "c_stone_dark", tone)                              # plinth of the pillar (360)
    out[zb.kind_mask("pier_top")] = P["n3"]

    # ---- west block: blue walls, windows on floors 2-3, a ground-floor doorway on the west end ------------------
    m = zb.kind_mask("west")
    paint(out, m, "c_wall", tone)
    sz2, k2 = storey(z)
    ub_ = bay_u(u)
    wpil = m & (np.mod(ub_, PITCH) < 1.3)
    paint(out, wpil & facing_n, "c_pilaster", tone)
    upper_f = m & (z >= GF - 3)
    for x0, x1 in WIN:
        st = BayStyle(pitch=PITCH, win_x0=x0, win_w=x1 - x0, win_v0=WIN_Z[0], win_v1=WIN_Z[1], mullions=1, sill=True)
        paint_bays(out, upper_f & facing_n & ~wpil, ub_, np.floor(sz2), tone, st, mat=win_mat)
        paint_bays(out, upper_f & facing_w, v - WEST["v"][0], np.floor(sz2), tone,
                   BayStyle(pitch=PITCH, win_x0=x0, win_w=x1 - x0, win_v0=WIN_Z[0], win_v1=WIN_Z[1], mullions=1),
                   mat=win_mat)
    vmid = (WEST["v"][0] + WEST["v"][1]) / 2
    door = m & facing_w & (np.abs(v - vmid) < 9) & (z < 26)
    paint(out, door, "c_void", tone)
    paint(out, door & ((np.abs(v - vmid) >= 8) | (np.floor(z) == 25)), "c_white", tone)
    paint(out, m & (z >= WEST["roof_z"] - 2), "c_white", tone)
    paint(out, m & (z < 1.5), "c_wall_dark", tone)

    # ---- stair towers: white with blue corner strips and small stair windows --------------------------------------
    m = zb.kind_mask("tower")
    paint(out, m, "c_white", tone)
    for r in TOWERS:
        (u0, u1), (v0, v1) = r["u"], r["v"]
        in_r = (u >= u0 - 0.5) & (u <= u1 + 0.5) & (v >= v0 - 0.5) & (v <= v1 + 0.5)
        mm = m & in_r
        edge = (np.minimum(u - u0, u1 - u) < 2.5) & facing_n | (np.minimum(v - v0, v1 - v) < 2.5) & facing_w
        paint(out, mm & edge, "c_wall", tone)
        mid = (u0 + u1) / 2
        slot = mm & facing_n & (np.abs(u - mid) < 4) & (np.mod(z - 6, 16) < 8) & (z > 40) & (z < r["roof_z"] - 6)
        paint(out, slot, "c_glass", tone)
    paint(out, m & (z >= 0) & (z < 1.5), "c_white_dark", tone)

    # ---- hoods ------------------------------------------------------------------------------------------------------
    for k in ("hood", "hood_fin"):
        paint(out, zb.kind_mask(k), "c_hood", tone)
    for k in ("hood_top", "hood_fin_top"):
        paint(out, zb.kind_mask(k), "c_hood_top", tone)

    # ---- roofs: light wing roofs, red-orange lobby/west roofs (satellite), towers -------------------------------
    def roof(kind, poly_list, fill=None, seed=0):
        mk = zb.kind_mask(kind)
        if not mk.any():
            return mk
        dist = np.full(mk.shape, np.inf)
        lit = np.zeros(mk.shape, bool)
        for pl in poly_list:
            for (ax, ay), (bx, by) in zip(pl, pl[1:] + pl[:1]):
                L = math.hypot(bx - ax, by - ay) or 1e-9
                enx, eny = -(by - ay) / L, (bx - ax) / L
                d = edge_distance(gx, gy, [(ax, ay), (bx, by)])
                closer = d < dist
                dist = np.where(closer, d, dist)
                lit = np.where(closer, (enx * LIGHT[0] + eny * LIGHT[1]) > 0, lit)
        paint_flat_roof(out, mk, gx, gy, dist, lit, parapet=2.0, seed=seed)
        if fill:
            body = mk & (dist >= 2)
            out[body] = P[fill[0]]
            out[body & (np.mod(np.floor(u), 4) == 0) & (hash01(np.floor(v), np.floor(u), seed) < 0.7)] = P[fill[1]]
            out[body & (dist < 3) & lit] = P[fill[2]]
        return mk
    roof("roof", [rect(r) for r in WINGS], seed=3)
    roof("lobby_roof", [rect(LOBBY)], fill=("warm2", "warm1", "earth1"), seed=5)
    roof("west_roof", [rect(WEST)], fill=("warm2", "warm1", "earth1"), seed=7)
    roof("tower_roof", [rect(r) for r in TOWERS], seed=9)
    out[zb.kind_mask("lobby_in_top")] = P["n2"]

    # ---- internal silhouette edges between parts --------------------------------------------------------------
    part = zb.field("part", -1).astype(int)
    e = zb.depth_edges(4.0, group=part)
    thin = zb.kind_mask("hood_fin") | zb.kind_mask("hood_fin_top") | zb.kind_mask("pier_top")
    out[e & ~thin] = P["ink2"]
    return out


def render(post_shade=None, min_hood: float = 0.0):
    """Full / base / upper on the z-buffer canvas, cropped to the sprite. Returns (zb, full, base, upper, (cx0, cy0))."""
    zb = build(min_hood)
    img = shade(zb)
    if post_shade:
        post_shade(zb, img)
    full, base, upper = split(zb, img, BASE_TOP, upper_kinds=("roof", "gallery_roof", "lobby_roof", "west_roof",
                                                              "tower_roof", "hood_top", "hood_fin_top", "pier_top",
                                                              "lobby_in_top"))
    ys, xs = np.nonzero(full)
    cx0, cy0, cx1, cy1 = xs.min(), ys.min(), xs.max(), ys.max()
    crop = lambda a: a[cy0:cy1 + 1, cx0:cx1 + 1].copy()
    return zb, crop(full), crop(base), crop(upper), (int(cx0), int(cy0))


def footprint_game():
    lay_json = json.loads((ROOT / "game/data/campus_3d/campus_layout.json").read_text(encoding="utf-8"))
    rec = next(x for x in lay_json["records"] if x["id"] == "building_02")
    a = math.radians(-136.33982379904756); c, s_ = math.cos(a), math.sin(a)
    conv = lambda x, z: (((x + 7.53) * 256) * c - ((z + 0.41) * 256) * s_, ((x + 7.53) * 256) * s_ + ((z + 0.41) * 256) * c)
    poly = rec["footprint"]["polygons"][0]
    return [conv(x, z) for x, z in poly["outer"]], [[conv(x, z) for x, z in h] for h in poly.get("holes", [])]


def main():
    zb, full, base, upper, (cx0, cy0) = render()
    H, W = full.shape
    ox, oy = float(zb.x0 + cx0), float(zb.y0 + cy0)
    pivot_local = [PIVOT[0] - ox, PIVOT[1] - oy]
    sizes = {"base": save(base, OUT / "uit_building_c_base_v01.png"),
             "upper": save(upper, OUT / "uit_building_c_upper_v01.png")}

    # footprint: Phase 01 layout polygon (collision basis) with its courtyard holes, on the same canvas
    outer, holes = footprint_game()
    loc = [(x - ox, y - oy) for x, y in outer]
    mask = Image.new("1", (W, H), 0)
    d = ImageDraw.Draw(mask)
    d.polygon([(x - 0.5, y - 0.5) for x, y in loc], fill=1)
    hl = [[(x - ox, y - oy) for x, y in h] for h in holes]
    for h in hl:
        d.polygon([(x - 0.5, y - 0.5) for x, y in h], fill=0)
    fpa = np.where(np.array(mask, bool), P["warm2"], 0).astype(np.uint8)
    sizes["footprint"] = save(fpa, OUT / "uit_building_c_footprint_v01.png")
    simple = rdp(loc + [loc[0]], 1.5)[:-1]
    simple_holes = [rdp(h + [h[0]], 1.5)[:-1] for h in hl]
    model_off = max(float(edge_distance(np.array([x]), np.array([y]), outer)[0])
                    for r in WINGS + [LOBBY, WEST] for x, y in rect(r))
    fp_json = {
        "asset": "uit_building_c_footprint_v01", "canvas": [W, H], "units": "px, 1 texel = 1 game px",
        "sprite_top_left_game_px": [round(ox, 2), round(oy, 2)],
        "pivot_sprite_px": [round(p, 2) for p in pivot_local],
        "polygon_sprite_px": [[round(x, 1), round(y, 1)] for x, y in simple],
        "polygon_pivot_px": [[round(x - pivot_local[0], 1), round(y - pivot_local[1], 1)] for x, y in simple],
        "holes_sprite_px": [[[round(x, 1), round(y, 1)] for x, y in h] for h in simple_holes],
        "simplification": "Ramer-Douglas-Peucker 1.5 px of the Phase 01 footprint (campus_layout.json building_02); "
                          "holes = the courtyards of the layout polygon",
        "model_blocks_max_offset_px": round(model_off, 1),
        "satellite_check": SATELLITE_NOTE,
    }
    (OUT / "uit_building_c_footprint_v01.json").write_text(json.dumps(fp_json, indent=2, ensure_ascii=False),
                                                           encoding="utf-8")

    def point(gxy, tag, z=0.0, **kw):
        gx, gy = gxy
        return dict(id=tag, game_px=[round(gx, 1), round(gy, 1)], height_px=round(z, 1),
                    sprite_px=[round(gx - ox, 1), round(gy - z - oy, 1)],
                    pivot_px=[round(gx - PIVOT[0], 1), round(gy - PIVOT[1], 1)], **kw)
    facing_n = round(math.degrees(math.atan2(NV[1], NV[0])) % 360, 1)
    facing_s = round((facing_n + 180) % 360, 1)
    cols = sorted({round(p["center_uv"][0], 1) for p in PILOTIS})
    tw = next(r for r in TOWERS if LOBBY["u"][0] < (r["u"][0] + r["u"][1]) / 2 < LOBBY["u"][1])
    v_front = LOBBY["v"][1]
    ent_u = (cols[0] + tw["u"][0]) / 2                           # west opening, between the first pillar and the tower
    ent2_u = (tw["u"][1] + cols[-1]) / 2
    canopy = next(r for r in G["links"]["canopies"] if r["touches_north_face"])
    wn = max(WINGS, key=lambda r: r["v"][1])
    lm = {
        "asset": "uit_building_c_landmarks_v01", "frame": G["frame"],
        "pivot": {"game_px": PIVOT, "sprite_px": [round(p, 2) for p in pivot_local], "rule": G["pivot_rule"]},
        "base_upper_split": {"height_px": BASE_TOP, "rule": "wall pixels whose 3D height < 35 px (the ground floor "
                             "storey, the lobby pillars and the inner lobby) go to base; floors 2-3, roofs, hood tops and "
                             "the towers go to upper. Both PNGs share one canvas and offset."},
        "y_sort_note": "Like Tòa E the building runs diagonally (long axis 44 deg on screen) and is 900 px wide, so one "
                       "pivot cannot sort it. For integration, cut the upper into strips along the long axis, each "
                       "sorted at its own point on the north face (PD-025 style). Tòa E stands in front of the "
                       "middle of the north face and hides part of it from the camera.",
        "landmarks": [
            point(uv(ent_u, v_front + 6), "main_entrance", kind="entrance", side="north face, open ground floor of the "
                  "lobby block (Sảnh C), west of the stair tower", facing_deg=facing_n,
                  width_px=round(tw["u"][0] - cols[0], 1), verified=False,
                  source="UIT 360 'Sảnh tòa C' (open pillared hall, open to both sides) and 'Sân trước tòa C' (passage "
                         "through the building beside the blue facade). Opening and pillar positions from NewMap.glb; "
                         "which opening is the main one is a game choice (owner, 2026-11-08: north face)."),
            point(uv(ent2_u, v_front + 6), "lobby_opening_east", kind="entrance", side="north face, east of the stair "
                  "tower", facing_deg=facing_n, width_px=round(cols[-1] - tw["u"][1], 1), verified=False,
                  source="Second opening of the open lobby in the model."),
            point(uv((LOBBY["u"][0] + LOBBY["u"][1]) / 2, LOBBY["v"][0] - 6), "south_exit", kind="entrance",
                  side="south face (hidden from the camera; not painted)", facing_deg=facing_s, verified=False,
                  source="The lobby is open through to the south (360 'Sảnh tòa C' back view: lawn and a red gate). "
                         "Recorded only (owner, 2026-11-08)."),
            point(uv(ent_u - 110, v_front + 30), "info_board", kind="info_board", facing_deg=facing_n, verified=False,
                  source="Game choice: on the walkway west of the lobby opening. Sprite: reuse uit_notice_board_v01. "
                         "No real board position is known."),
            point(uv(sum(canopy["south_end_u"]) / 2, wn["v"][1]), "link_canopy_to_toa_e", kind="connection",
                  verified=False, roof_z_px=canopy["roof_z"], width_px=round(canopy["south_end_u"][1] - canopy["south_end_u"][0], 1),
                  run_uv={"u": canopy["u"], "v": canopy["v"]},
                  source="NewMap.glb: a blue canopy roof on posts (UIT_Wall_Azure_PBR, roof ~41-45 px) leaves the north "
                         "face at this point and runs north past Tòa E's east end (run_uv includes a branch at Tòa E). Shared with "
                         "Tòa E's surroundings: NOT drawn here (owner's rule: report, do not draw the shared part)."),
        ],
        "neighbours": {
            "raised_terrace": "campus_layout structure_unidentified_682910eb / court_or_plaza_a0bd1c64: a stone terrace up "
                              "to ~33 px high between Tòa E and the north face (model x -3.67..-1.77, z 2.37..4.21), "
                              "with steps and stone benches (360 'Sân trước tòa C'). It stops ~36 px short of the wing "
                              "face, so it is not attached; shared ground, not drawn.",
            "cafe_canopy": "Another blue canopy (roof ~59 px) at u 1944-2000 beside Café Vối, 180 px east of Tòa C's "
                           "east end; not attached.",
            "ground_glass_patch": "A flat UIT_window_glass patch on the ground in front of the lobby (u 1427-1573, out to "
                                  "80 px north) in the model; meaning unknown (water? glass canopy?); not drawn.",
        },
        "floors": {"total": 3, "ground_floor_px": GF, "slabs_px": SLABS, "wing_roof_px": WINGS[0]["roof_z"],
                   "lobby_roof_px": LOBBY["roof_z"], "west_roof_px": WEST["roof_z"],
                   "basis": "model slabs; '3 tầng' on the UIT 3D site. The real photo seems to show four levels on one "
                            "block (south side): not followed."},
    }
    (OUT / "uit_building_c_landmarks_v01.json").write_text(json.dumps(lm, indent=2, ensure_ascii=False), encoding="utf-8")

    gap = 8
    sheet = np.full((H + 2 * gap, 3 * W + 4 * gap), P["ink2"], np.uint8)
    sheet[gap:gap + H, gap:gap + W] = np.where(full > 0, full, P["n1"])
    sheet[gap:gap + H, 2 * gap + W:2 * gap + 2 * W] = np.where(base > 0, base, P["n1"])
    sheet[gap:gap + H, 3 * gap + 2 * W:3 * gap + 3 * W] = np.where(upper > 0, upper, np.where(fpa > 0, P["warm1"], P["n1"]))
    to_rgba(sheet).save(REV / "building_c_layers_v01_1x.png")
    assert ((base > 0) & (upper > 0)).sum() == 0, "base and upper overlap"
    assert (np.where(base > 0, base, upper) == full).all(), "base + upper != full"
    print("sizes", sizes, "pivot", pivot_local, "top-left game px", (ox, oy), "model blocks vs layout max px",
          round(model_off, 1))
    return dict(full=full, base=base, upper=upper, ox=ox, oy=oy, pivot=pivot_local)


if __name__ == "__main__":
    main()
