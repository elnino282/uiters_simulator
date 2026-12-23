"""Tòa E v02: v01 geometry and shading with two generator changes, the Pixelorama touch-up overlay, and the upper layer
split for Y-sort as PD-025 decides, packed in one atlas.

Generator changes against v01 (owner's touch-up list, 2026-11-08):
- roof sign: the same 4x7 letters along the canopy edges, but each letter stays upright and sits on its own
  baseline, which steps down with the edge (fully sheared letters did not read at 1x); since 2026-12-08 light letters
  on a dark stepped plate, and the back row reads left to right like the front one (owner);
- spiral stair: the open part between the balustrade bands shows tread nosings and the centre post.
Then touchup/building_e_touchup_v02.png (hand edits in touchup/building_e_touchup_v02.pxo, same canvas; transparent =
keep the generated pixel) is laid on top, so re-running keeps the hand edits.

Regions (PD-025): `base` (podium storey, z -2 so the stair decal at -1 draws over it, at the building pivot), `upper_sNN` (16 px strips across the long axis,
each at the front-most point of the tower footprint in the strip), `upper_eNN` (the south-east face in 16 px rows,
each at its front-most point), `upper_spiral`, `upper_col1`..`upper_col6` (front-most points).
Outputs: ../export_draft/uit_building_e_v02.png + .atlas.json, touchup/building_e_generated_v02.png,
         ../review/building_e_v02_full_1x.png
Run from this folder: python building_e_v02.py
"""
import json, math, sys
from pathlib import Path
import numpy as np
from PIL import Image

import building_e_v01 as V1
from building_kit.upl_pixel import P, save, from_rgba, to_rgba        # noqa: E402 (path set by building_e_v01)
from building_kit.ramps import paint                                  # noqa: E402
from building_kit.helpers import tones, pack, fill_labels             # noqa: E402
from building_kit import sign_font                                    # noqa: E402

HERE = Path(__file__).resolve().parent
OUT, REV, TOUCH = HERE.parent / "export_draft", HERE.parent / "review", HERE / "touchup"
STEP = 16                                                             # strip / row width (plan px)
FONT = dict(space=2, slim_i=True)                                     # 2 px word gaps; room made by a 1 px I
EU, NV = V1.EU, V1.NV


# ---- generator changes ------------------------------------------------------------------------------------------
def _row(lay, ox, oy, side, key):
    """One sign row with upright letters on stepped baselines along a canopy edge: light letters on a dark plate that
    steps down with them (owner, chat 2026-12-08: the 1 px blue letters did not read on the ribbed canopy, and the
    145 px line leaves no room for 2 px strokes). Both rows read left to right: the back row is no longer mirrored."""
    a, b = V1._canopy_edge(side)
    slope = (b[1] - a[1]) / (b[0] - a[0])
    txt = V1.SIGN_TEXT
    width = sign_font.line_width(txt, **FONT)
    assert width <= b[0] - a[0] + 2, width
    span = V1.G["roof_signs"][key]
    mid = (span["from_game_px"][0] + span["to_game_px"][0]) / 2
    # keep 2 px clear of the canopy's first corner (the outline there merged with the T); may end 1 px past the edge
    x0 = math.floor(min(max(mid - width / 2, a[0] + 2), b[0] + 1 - width))
    z_base = V1.SIGN["z_px"][0]
    placed = []
    for lx, pts, w in sign_font.glyphs(txt, **FONT):
        X = x0 + lx - math.floor(ox)
        yb = a[1] + (x0 + lx + w / 2 - a[0]) * slope     # edge under the letter's centre
        top = math.floor(yb - (z_base + 6) - oy)
        placed.append((X, top, pts, w))
        lay[top - 4:top + 10, X - 1:X + w + 1] = P["cool1"]          # plate: marks reach y -3, the dot below y 8
    for X, top, pts, w in placed:
        for dx, dy in pts:
            lay[top + dy, X + dx] = P["n4"]


def sign_stepped(ox, oy, W, H):
    lay = np.zeros((H, W), np.uint8)
    _row(lay, ox, oy, -1, "back")
    _row(lay, ox, oy, +1, "front")
    return lay


def spiral_detail(zb, img):
    """Open part of the spiral stair + full Phase 1C Tòa E surface remaster:
    1) Calm podium stone speckles & poster confetti; sharpen yellow plaque & doorway clarity;
    2) Refine curtain-wall glass (wider structural mullions, calm noise, cohesive diagonal reflection ribbons,
       under-ledge overhang shadows); separate 6 round silver columns from glass via column cast shadows;
    3) Calm canopy roof standing seams & flat roof dot noise + parapet depth."""
    m = zb.kind_mask("spiral")
    z = zb.wz
    gx, gy = zb.wx, zb.wy
    nx, ny = zb.field("nx", 0.0), zb.field("ny", 0.0)
    tone = tones(nx, ny)
    s = np.nan_to_num(V1.facade_s(zb))
    u = V1.u_of(gx, gy)
    hel = np.mod(z + np.degrees(np.arctan2(ny, nx)) / 360.0 * V1.PER, V1.PER)
    gap = m & (hel >= 13.5) & (z >= 2)
    paint(img, gap, "e_recess", tone)
    # Continuous clean stair treads every 4 px of helix without spotty artifacts
    paint(img, gap & (np.mod(np.floor(hel), 4) == 0), "e_mullion", tone)
    paint(img, gap & (np.mod(np.floor(hel), 4) == 1), "e_stone_dark", tone)
    post = gap & (np.abs(nx * EU[0] + ny * EU[1]) < 0.14) & (np.abs(nx * NV[0] + ny * NV[1]) > 0.5)
    img[post] = P["n2"]

    # ---- 1. Podium stone ashlar coursing + clean podium windows & plaque ----
    pod = zb.kind_mask("podium")
    paint(img, pod, "e_stone", tone)
    # Clean coursed ashlar joints every 8 px vertically, staggered vertical mortar every 18 px
    course_idx = np.floor(z / 8.0)
    h_joint = (np.mod(np.floor(z), 8) == 0) & (z > 2) & (z < V1.PODIUM - 3)
    v_joint = (np.mod(np.floor(s + 9.0 * np.mod(course_idx, 2)), 18) == 0) & (z > 2) & (z < V1.PODIUM - 3)
    paint(img, pod & (h_joint | v_joint), "e_stone_dark", tone)
    # Under-coping shadow band below podium deck coping
    paint(img, pod & (z >= V1.PODIUM - 3.2) & (z < V1.PODIUM - 2.0), "e_stone_dark", tone)
    paint(img, pod & (z >= V1.PODIUM - 2.0), "e_coping", tone)
    paint(img, pod & (z < 1.5), "e_stone_dark", tone)
    win = pod & (np.mod(s, 26.0) >= 9) & (np.mod(s, 26.0) < 15) & (z >= 12) & (z < 22)
    paint(img, win, "e_glass_lo", tone)
    paint(img, win & ((np.mod(np.floor(s + z), 6) == 0) | (np.floor(z) == 21)), "e_glass", tone)
    # Clean yellow plaque between columns 2 and 3 (crisp double text stroke instead of random hash)
    front_p = pod & ((nx * NV[0] + ny * NV[1]) > 0.95)
    pu = np.abs(u - V1.PLATE_U)
    plate = front_p & (pu <= V1.PLATE_HALF) & (z >= V1.PLATE_Z[0]) & (z < V1.PLATE_Z[1])
    img[plate] = P["warm3"]
    img[plate & ((pu > V1.PLATE_HALF - 1) | (np.floor(z) == V1.PLATE_Z[0]) | (np.floor(z) == V1.PLATE_Z[1] - 1))] = P["earth2"]
    rel_p = u - (V1.PLATE_U - V1.PLATE_HALF)
    img[plate & (rel_p >= 2) & (rel_p < 7) & (z >= V1.PLATE_Z[0] + 3) & (z < V1.PLATE_Z[1] - 3)] = P["cool1"]
    words = (np.mod(np.floor(rel_p), 3) != 2) & (rel_p >= 9) & (rel_p < 2 * V1.PLATE_HALF - 2.5)
    img[plate & words & ((np.floor(z) == V1.PLATE_Z[0] + 4) | (np.floor(z) == V1.PLATE_Z[0] + 7))] = P["earth1"]

    # ---- 2. Tower curtain-wall glass & calm core/lobby posters ----
    t = zb.kind_mask("tower")
    core = t & (zb.field("ax") * EU[0] + zb.field("ay") * EU[1] < V1.U_CORE) & \
        (zb.field("bx") * EU[0] + zb.field("by") * EU[1] < V1.U_CORE + 1)
    slab = t & ~core

    # Lobby storefront & core posters: remove noisy random hash sparkles, draw clean poster cards
    lobby = slab & (z < V1.F2)
    paint(img, lobby, "e_recess", tone)
    # Subtle glass glint inside dark storefront bays between mullions
    l_glint = lobby & (z >= V1.PODIUM + 4) & (z < V1.F2 - 4) & (np.mod(np.floor(s + z), 13) < 2)
    paint(img, l_glint, "e_glass_lo", tone)
    paint(img, lobby & (np.mod(np.floor(s), 12) == 0), "e_mullion", tone)
    paint(img, lobby & (np.floor(z) == V1.F2 - 9), "e_mullion", tone)
    paint(img, lobby & (z >= V1.F2 - 8), "e_glass_lo", tone)
    paint(img, lobby & (z >= V1.F2 - 3), "e_spandrel", tone)
    post = lobby & (z >= V1.PODIUM + 8) & (z < V1.PODIUM + 24) & (np.mod(s, 12.0) >= 2) & (np.mod(s, 12.0) < 10) & \
        (V1.hash01(np.floor(s / 12), 0, 5) < 0.55)
    paint(img, post, "e_poster", tone)
    paint(img, post & (z >= V1.PODIUM + 21) & (z < V1.PODIUM + 23) & (np.mod(s, 12.0) >= 3) & (np.mod(s, 12.0) < 9), "e_poster_hi", tone)
    paint(img, post & (np.floor(z) == V1.PODIUM + 16) & (np.mod(s, 12.0) >= 3) & (np.mod(s, 12.0) < 8), "e_glass", tone)

    # Restore doorway detail cleanly above entrance stair
    tx, ty = V1.STAIR["top_game_px"]
    dpl = np.hypot(gx - tx, gy - ty)
    door = slab & (dpl < 9) & (z >= V1.PODIUM) & (z < V1.PODIUM + 24)
    paint(img, door, "e_glass", tone)
    paint(img, door & (np.floor(z) == V1.PODIUM + 22), "e_glass_hi", tone)
    paint(img, door & ((dpl >= 8) | (np.abs(dpl) < 0.6) | (np.floor(z) == V1.PODIUM + 17)), "frame", tone)
    paint(img, slab & (dpl < 10.5) & (z >= V1.PODIUM + 24) & (z < V1.PODIUM + 26), "e_ledge", tone)

    # Curtain wall upper storeys (F2 .. ROOF - 6): coherent glass surface with atmospheric sky catch,
    # non-periodic architectural bay variation & clear lit vs shaded glass separation (no repeating zebra stripes)
    upper = slab & (z >= V1.F2) & (z < V1.ROOF - 6)
    vv = np.mod(z - V1.F2, V1.PER)
    glass = upper & (vv >= 3) & (vv < V1.PER)
    bay_u8 = np.floor(s / 8.0)
    bay_u24 = np.floor(s / 24.0)
    storey = np.floor((z - V1.F2) / V1.PER)
    h_frac = np.clip((z - V1.F2) / max(V1.ROOF - V1.F2, 1.0), 0.0, 1.0)

    # Shaded return face gets darker recessed glass; lit facade gets base cool2 glass with gentle top-spandrel darkening
    paint(img, glass, "e_glass", tone)
    paint(img, glass & (tone == "S"), "e_glass_lo", tone)
    # Interior office bay depth variation per 8 px mullion bay x storey (~22% quiet shaded office bays, ~14% soft sky-bright bays)
    bay_hash = V1.hash01(bay_u8, storey * 7 + (tone == "S").astype(int) * 19, 43)
    shaded_office = bay_hash < 0.22
    sky_catch_bay = (bay_hash > 0.84) & (h_frac > 0.30)
    img[glass & shaded_office & (tone != "S")] = P["cool1"]
    img[glass & shaded_office & (tone == "S")] = P["ink2"]

    # Broad non-repeating sky/clouds reflection sweep in upper & mid curtain wall on lit face (never repeating floor stripes)
    sweep_a = np.abs((s * 0.42 - (z - V1.F2) * 0.52) - 22.0) < 12.0
    sweep_b = np.abs((s * 0.42 - (z - V1.F2) * 0.52) - 110.0) < 10.0
    upper_sky = (h_frac > 0.62) & ((bay_u24 % 2 == 0) | sweep_a)
    lit_sky_hi = glass & (tone != "S") & ~shaded_office & (upper_sky | sweep_a | sweep_b | sky_catch_bay)
    img[lit_sky_hi] = P["cool3"]
    # Subtle soft lower sill bounce & subtle upper-edge shadow under slab ledge (varies per pane, not stamped lines)
    img[glass & (tone != "S") & (vv >= V1.PER - 3) & ~shaded_office & ~(lit_sky_hi)] = P["cool2"]
    # Keep shaded SE corner return glass cohesive in cool1/ink2 without harsh triangular diagonal cut shards
    img[glass & (tone == "S") & ~shaded_office & (h_frac > 0.72) & (bay_u8 % 3 == 0)] = P["cool1"]
    paint(img, glass & (vv < 5) & ~lit_sky_hi, "e_glass_lo", tone)

    # Secondary steel mullions every 8 px in restrained tone & primary structural mullions every 24 px
    mull8 = glass & (np.mod(np.floor(s), 8) == 0)
    mull24 = glass & (np.mod(np.floor(s), 24) == 0)
    img[mull8 & (tone != "S")] = P["cool1"]
    img[mull8 & (tone == "S")] = P["ink2"]
    paint(img, mull24, "e_mullion", tone)
    # Clean floor spandrel, bright slab ledge & crisp 1 px under-ledge cast overhang shadow (vv == PER - 1 -> below next ledge)
    paint(img, upper & ((vv == 1) | (vv == 2)), "e_spandrel", tone)
    paint(img, upper & (vv < 1), "e_ledge", tone)
    paint(img, upper & (vv >= V1.PER - 1.2), "e_ledge_shadow", tone)
    # Top parapet band under roof
    paint(img, slab & (z >= V1.ROOF - 6) & (z < V1.ROOF - 1), "e_spandrel", tone)
    paint(img, slab & (z >= V1.ROOF - 5) & (z < V1.ROOF - 4), "e_ledge_shadow", tone)
    paint(img, slab & (z >= V1.ROOF - 1), "e_ledge", tone)
    paint(img, slab & (np.floor(z) == V1.ROOF - 6), "e_ledge", tone)

    # Core posters & paired windows: remove random poster noise, add clean sill & header depth on windows
    cl = core & (z < V1.F2)
    paint(img, cl, "e_recess", tone)
    cp = cl & (z >= V1.PODIUM + 6) & (z < V1.PODIUM + 26) & (np.mod(s, 10.0) >= 1) & (np.mod(s, 10.0) < 9)
    paint(img, cp, "e_poster", tone)
    paint(img, cp & (z >= V1.PODIUM + 22) & (z < V1.PODIUM + 25) & (np.mod(s, 10.0) >= 2) & (np.mod(s, 10.0) < 8), "e_poster_hi", tone)
    paint(img, cp & (np.floor(z) == V1.PODIUM + 15) & (np.mod(s, 10.0) >= 2) & (np.mod(s, 10.0) < 7), "e_glass", tone)
    paint(img, cl & (z >= V1.F2 - 3), "e_alu", tone)
    vz = np.mod(z - V1.F2, V1.PER)
    ss = np.mod(s, 24.0)
    cw = core & (z >= V1.F2) & (z < V1.ROOF - 8) & (vz >= 11) & (vz < 21) & (((ss >= 6) & (ss < 10)) | ((ss >= 13) & (ss < 17)))
    paint(img, cw, "e_glass", tone)
    paint(img, cw & (np.floor(vz) == 20), "e_glass_lo", tone)
    paint(img, cw & (np.floor(vz) == 11), "e_glass_hi", tone)

    # Cast column separation shadows (+3 px X, +2 px Y) onto lobby storefront & stone podium behind silver columns
    cols = zb.kind_mask("column") | zb.kind_mask("column_top")
    col_sh = np.roll(np.roll(cols, 2, 0), 3, 1) & ~cols
    behind_cols = (lobby | pod) & col_sh
    img[behind_cols & lobby] = P["ink"]
    img[behind_cols & pod] = P["ink2"]

    # Crisp rim gradient on cylindrical silver columns
    cm = zb.kind_mask("column")
    ck = nx * V1.LIGHT[0] - ny * 0.2
    img[cm] = np.where(ck > 0.42, P["n4"], np.where(ck > 0.02, P["n3"], np.where(ck > -0.35, P["n2"], P["n1"])))[cm]
    img[cm & (z < 2)] = P["n1"]
    img[cm & (z >= V1.COL_TOP - 2)] = P["n3"]

    # ---- 3. Calm flat tower roof speckles & ribbed canopy standing seams ----
    rm = zb.kind_mask("roof")
    tw = V1.poly("tower")
    from building_kit.solids import edge_distance, inside
    dist = edge_distance(gx, gy, tw)
    lit = np.zeros(rm.shape, bool)
    best = np.full(rm.shape, np.inf)
    for (ax, ay), (bx, by) in zip(tw, tw[1:] + tw[:1]):
        L = math.hypot(bx - ax, by - ay) or 1e-9
        enx, eny = -(by - ay) / L, (bx - ax) / L
        d = edge_distance(gx, gy, [(ax, ay), (bx, by)])
        closer = d < best
        best = np.where(closer, d, best)
        lit = np.where(closer, (enx * V1.LIGHT[0] + eny * V1.LIGHT[1]) > 0, lit)
    img[rm] = P["n3"]
    img[rm & (dist >= 3.0) & (dist < 5.2) & lit] = P["n2"]
    img[rm & (dist >= 3.0) & (dist < 3.8) & lit] = P["n1"]
    cap = rm & (dist < 3.0)
    img[cap] = np.where(lit[cap], P["n4"], P["n3"])
    cs = rm & inside(gx - 7, gy - 7, V1.poly("hall_canopy")) & (dist >= 3)
    img[cs] = P["n2"]

    # Calm canopy standing seams (9 px spacing instead of dense 5 px striping so UIT lettering shines!)
    can = zb.kind_mask("canopy")
    img[can] = P["n4"]
    img[can & (np.mod(np.floor(u), 9) == 0)] = P["n3"]

    # Restore internal part edges cleanly without thickening canopy post halos
    part = zb.field("part", -1).astype(int)
    e = zb.depth_edges(4.0, group=part)
    thin = zb.kind_mask("post") | zb.kind_mask("post_top")
    img[e & ~thin] = P["ink2"]


# ---- PD-025 regions ---------------------------------------------------------------------------------------------
def _front_most(poly, lo, hi, axis, extra=None):
    """Max-y point of polygon `poly` restricted to lo <= p.axis <= hi (vertices plus edge crossings)."""
    pts = []
    for p, q in zip(poly, poly[1:] + poly[:1]):
        p, q = np.array(p, float), np.array(q, float)
        sp, sq = p @ axis, q @ axis
        if lo <= sp <= hi:
            pts.append(p)
        for c in (lo, hi):
            if (sp - c) * (sq - c) < 0:
                pts.append(p + (q - p) * (c - sp) / (sq - sp))
    if extra is not None:
        pts = [p for p in pts if extra(p)]
    best = max(pts, key=lambda p: p[1])
    return [int(round(best[0])), int(round(best[1]))]


def render():
    zb, full, base, upper, (cx0, cy0) = V1.render(sign_fn=sign_stepped, post_shade=spiral_detail)
    H, W = full.shape
    cr = lambda a: a[cy0:cy0 + H, cx0:cx0 + W]
    info = {"sid": cr(zb.sid), "wx": cr(zb.wx), "wy": cr(zb.wy), "nx": cr(zb.field("nx", 0.0)),
            "ny": cr(zb.field("ny", 0.0)), "part": cr(zb.field("part", -1)).astype(int)}
    for k in ("tower", "spiral", "spiral_top", "column", "column_top"):
        info[k] = cr(zb.kind_mask(k))
    layer = np.where(base > 0, 1, np.where(upper > 0, 2, 0))
    return full, layer, info, (float(zb.x0 + cx0), float(zb.y0 + cy0))


def regions_for(full, layer, info):
    """Label every upper pixel with a region name; returns (label array of indices, names, pivots)."""
    tw = V1.poly("tower")
    twa = np.array(tw)
    u_min, u_max = float((twa @ EU).min()), float((twa @ EU).max())
    v_min, v_max = float((twa @ NV).min()), float((twa @ NV).max())
    names, pivots = [], []

    def idx(name, pivot):
        if name not in names:
            names.append(name); pivots.append(pivot)
        return names.index(name)

    lab = np.full(full.shape, -1, int)
    has = info["sid"] >= 0
    u = info["wx"] * EU[0] + info["wy"] * EU[1]
    v = info["wx"] * NV[0] + info["wy"] * NV[1]
    up = layer == 2
    sp = V1.SP
    spiral = up & (info["spiral"] | info["spiral_top"])
    lab[spiral] = idx("upper_spiral", [int(round(sp["center_game_px"][0])),
                                       int(round(sp["center_game_px"][1] + sp["radius_px"]))])
    cols = V1.SEC["pilotis"]["columns"]
    for k, c in enumerate(cols):
        m = up & (info["column"] | info["column_top"]) & (info["part"] == 10 + k)
        if m.any():
            lab[m] = idx(f"upper_col{k + 1}", [int(round(c["center_game_px"][0])),
                                               int(round(c["center_game_px"][1] + c["radius_px"]))])
    se = up & has & info["tower"] & ((info["nx"] * EU[0] + info["ny"] * EU[1]) > 0.9) & (u > u_max - 6) & (lab < 0)
    for j in range(int(math.ceil((v_max - v_min) / STEP))):
        lo, hi = v_min + j * STEP, v_min + (j + 1) * STEP
        m = se & (v >= lo) & (v < hi)
        if m.any():
            lab[m] = idx(f"upper_e{j:02d}", _front_most(tw, lo, hi, NV, extra=lambda p: p @ EU > u_max - 30))
    rest = up & has & (lab < 0)
    for i in range(int(math.ceil((u_max - u_min) / STEP)) + 1):
        lo, hi = u_min + i * STEP, u_min + (i + 1) * STEP
        m = rest & (u >= lo) & (u < hi)
        if m.any():
            lab[m] = idx(f"upper_s{i:02d}", _front_most(tw, max(lo, u_min), min(hi, u_max), EU))
    # pixels without a surface (outline, sign letters, rim) or out of range: the region of a labelled neighbour
    lab = fill_labels(lab, up, rounds=16)
    stray = up & (lab < 0)
    assert not stray.any(), f"{int(stray.sum())} upper pixels without a region"
    return lab, names, pivots


def main():
    full, layer, info, (ox, oy) = render()
    TOUCH.mkdir(exist_ok=True)
    save(full, TOUCH / "building_e_generated_v02.png")
    n_touch = 0
    tp = TOUCH / "building_e_touchup_v02.png"
    if tp.exists():
        t = from_rgba(Image.open(tp))
        assert t.shape == full.shape, f"touch-up canvas {t.shape} != {full.shape}"
        tm = t > 0
        new = tm & (layer == 0)
        full = full.copy(); full[tm] = t[tm]
        layer = layer.copy(); layer[new] = 2                         # hand pixels on empty canvas belong to upper
        n_touch = int(tm.sum())
    lab, names, pivots = regions_for(full, layer, info)

    regions, nodes = {}, {}
    regions["base"] = np.where(layer == 1, full, 0).astype(np.uint8)
    nodes["base"] = (V1.PIVOT, (0, 0))
    for k, name in enumerate(names):
        a = np.where(lab == k, full, 0).astype(np.uint8)
        ys, xs = np.nonzero(a)
        rx0, ry0 = xs.min(), ys.min()
        regions[name] = a[ry0:ys.max() + 1, rx0:xs.max() + 1]
        nodes[name] = (pivots[k], (int(rx0), int(ry0)))
    approved = json.loads((OUT / "uit_building_e_v02.atlas.json").read_text(encoding="utf-8"))
    old_regions = {n: r["region"] for n, r in approved["regions"].items()}
    atlas = np.zeros((approved["size"][1], approved["size"][0]), np.uint8)
    rects = {}
    for n, patch in regions.items():
        rx, ry, rw, rh = old_regions[n]
        assert patch.shape[1] <= rw and patch.shape[0] <= rh, f"E region {n} grew {patch.shape[::-1]} > {(rw, rh)}"
        atlas[ry:ry + patch.shape[0], rx:rx + patch.shape[1]] = patch
        rects[n] = [rx, ry, patch.shape[1], patch.shape[0]]
    size = save(atlas, OUT / "uit_building_e_v02.png")
    save(atlas, HERE.parents[2] / "assets/campus/buildings/uit_building_e_v02.png")
    meta = {"asset": "uit_building_e_v02", "texture": "uit_building_e_v02.png", "size": list(size),
            "decision": "PD-025: base under the player (z_index -2, under the stair decal at -1); the upper layer in 16 px strips along the long axis, "
                        "16 px rows on the south-east face, the spiral stair and each column, each at its front-most "
                        "ground point",
            "sprite_top_left_game_px": [ox, oy], "touchup_pixels": n_touch, "regions": {}}
    for n in ["base"] + sorted(names):
        pivot, (sx, sy) = nodes[n]
        gx, gy = ox + sx, oy + sy
        meta["regions"][n] = {"region": rects[n], "node_pos_game_px": pivot,
                              "offset": [int(gx - pivot[0]), int(gy - pivot[1])], "z_index": -2 if n == "base" else 0}
    (OUT / "uit_building_e_v02.atlas.json").write_text(json.dumps(meta, indent=2, ensure_ascii=False), encoding="utf-8")

    # check: every region at its node position rebuilds the touched-up sprite exactly
    re = np.zeros_like(full)
    for n, r in meta["regions"].items():
        x, y, w, h = r["region"]
        px0 = int(r["node_pos_game_px"][0] + r["offset"][0] - ox)
        py0 = int(r["node_pos_game_px"][1] + r["offset"][1] - oy)
        src = atlas[y:y + h, x:x + w]
        dst = re[py0:py0 + h, px0:px0 + w]
        dst[src > 0] = src[src > 0]
    assert np.array_equal(re, full), "atlas regions do not rebuild the sprite"
    to_rgba(np.where(full > 0, full, P["n1"]).astype(np.uint8)).save(REV / "building_e_v02_full_1x.png")
    print("atlas", size, "regions", len(meta["regions"]), "touch-up pixels", n_touch, "sprite", full.shape[::-1],
          "top-left", (ox, oy))


if __name__ == "__main__":
    main()
