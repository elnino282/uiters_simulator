"""Build game/scenes/world/pilot_road_remaster_ground.tscn from exact Phase 2B.3A CAD geometry + Revision Polish.

Display-only ground overlay (z_index = -48, texture_filter = 1, zero CollisionObject2D)
matching the repo's PD-031 hand-owned overlay pattern (StageCourt/GroundOverlay, SanCoGround).
Leaves CampusGroundV02.tscn and all areas outside the Pilot Route (Nha An -> Toa B) untouched.

Phase 2B.3A Revision enhancements:
  1. Multi-plane 3/4 architectural stone kerbs: [Viền đá trong] -> [Mặt trên] -> [Cạnh bắt sáng 1px UL]
     -> [Thành đứng tùy hướng nhìn 0.4..1.9px] -> [Bóng tiếp xúc mỏng] + radial 20px masonry stone joints.
  2. Natural 1-2px grass-paver transitions (directional turf overhang + muted stone edge).
  3. Chamfered architectural brick rest alcoves integrated under BenchB0, BenchB1, BenchNhaAn0/1, DolphinBinNhaAn.
  4. Deliberate reversible stone threshold bands at CUT_W, CUT_NE, CUT_S, and Gate_to_NhaAn archway.
"""

from __future__ import annotations

import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import geometry_cad as cad  # noqa: E402

ROOT = cad.ROOT
SCENE_OUT = ROOT / "game/scenes/world/pilot_road_remaster_ground.tscn"

# Temporary v02<->v03 transition stripes removed in Phase 2B.3B; permanent NhaAn archway sill kept inside TransitionThresholds
ENABLE_V02_SEAM_THRESHOLDS = False
ENABLE_TRANSITION_THRESHOLDS = True

# upl_core_v1 normalized RGBA tuples
COL = {
    "ink":  (0.1333, 0.1255, 0.2039, 1.0),  # #222034
    "ink2": (0.2471, 0.2471, 0.3333, 1.0),  # #3f3f55
    "n1":   (0.4118, 0.4157, 0.4157, 1.0),  # #696a6a
    "n2":   (0.6078, 0.6118, 0.5686, 1.0),  # #9b9c91
    "n3":   (0.7804, 0.7804, 0.7020, 1.0),  # #c7c7b3
    "n4":   (0.9333, 0.8980, 0.8118, 1.0),  # #eee5cf
    "veg1": (0.2118, 0.3569, 0.2392, 1.0),  # #365b3d
}

SUN_DIR = cad.v_norm((-0.62, -0.78))
STONE_BLOCK_LEN_PX = 20.0  # 16-24 px architectural curb stone length


def poly_area(pts: list[tuple[float, float]]) -> float:
    return 0.5 * sum(pts[i][0] * pts[(i + 1) % len(pts)][1] - pts[(i + 1) % len(pts)][0] * pts[i][1] for i in range(len(pts)))


def ensure_ccw(pts: list[tuple[float, float]]) -> list[tuple[float, float]]:
    return list(reversed(pts)) if poly_area(pts) < 0 else pts


def fmt_vec2_array(pts: list[tuple[float, float]]) -> str:
    return "PackedVector2Array(" + ", ".join(f"{x:.2f}, {y:.2f}" for x, y in pts) + ")"


def merge_multi_polys(polys_list: list[list[tuple[float, float]]]) -> tuple[list[tuple[float, float]], list[list[int]]]:
    verts: list[tuple[float, float]] = []
    idx_lists: list[list[int]] = []
    for p in polys_list:
        if len(p) < 3 or abs(poly_area(p)) < 0.05:
            continue
        base = len(verts)
        verts.extend(p)
        idx_lists.append(list(range(base, base + len(p))))
    return verts, idx_lists


def clean_pts(pts: list[tuple[float, float]], min_dist: float = 0.75) -> list[tuple[float, float]]:
    return cad.dedupe_pts(pts, tol=min_dist)


def simplify_collinear_pair(
    pts_a: list[tuple[float, float]],
    pts_b: list[tuple[float, float]],
    eps: float = 0.02,
) -> tuple[list[tuple[float, float]], list[tuple[float, float]]]:
    """Remove intermediate index k only when BOTH pts_a[k] and pts_b[k] are collinear (< eps px deviation), preserving 1-to-1 pairing."""
    if len(pts_a) < 3 or len(pts_a) != len(pts_b):
        return list(pts_a), list(pts_b)
    out_a = [pts_a[0]]
    out_b = [pts_b[0]]

    def _perp(ax: float, ay: float, bx: float, by: float, cx: float, cy: float) -> float:
        abx, aby = cx - ax, cy - ay
        l = math.hypot(abx, aby)
        return 999.0 if l < 1e-6 else abs((bx - ax) * aby - (by - ay) * abx) / l

    for i in range(1, len(pts_a) - 1):
        pa = _perp(out_a[-1][0], out_a[-1][1], pts_a[i][0], pts_a[i][1], pts_a[i + 1][0], pts_a[i + 1][1])
        pb = _perp(out_b[-1][0], out_b[-1][1], pts_b[i][0], pts_b[i][1], pts_b[i + 1][0], pts_b[i + 1][1])
        if pa >= eps or pb >= eps:
            out_a.append(pts_a[i])
            out_b.append(pts_b[i])
    out_a.append(pts_a[-1])
    out_b.append(pts_b[-1])
    return out_a, out_b


def merge_multi_polys_colored(
    colored_polys: list[tuple[list[tuple[float, float]], tuple[float, float, float, float]]],
) -> tuple[list[tuple[float, float]], list[tuple[float, float, float, float]], list[list[int]]]:
    verts: list[tuple[float, float]] = []
    vcols: list[tuple[float, float, float, float]] = []
    idx_lists: list[list[int]] = []
    for p, rgba in colored_polys:
        if len(p) < 3 or abs(poly_area(p)) < 0.05:
            continue
        base = len(verts)
        verts.extend(p)
        vcols.extend([rgba] * len(p))
        idx_lists.append(list(range(base, base + len(p))))
    return verts, vcols, idx_lists


def fmt_color_array(cols: list[tuple[float, float, float, float]]) -> str:
    return "PackedColorArray(" + ", ".join(f"{r:.4f}, {g:.4f}, {b:.4f}, {a:.4f}" for r, g, b, a in cols) + ")"


def cumulative_dist(pts: list[tuple[float, float]]) -> tuple[list[float], float]:
    cum = [0.0]
    for i in range(1, len(pts)):
        cum.append(cum[-1] + cad.v_len(cad.v_sub(pts[i], pts[i - 1])))
    return cum, cum[-1]


def vertex_normals(pts: list[tuple[float, float]], dir_sign: float) -> list[tuple[float, float]]:
    n = len(pts)
    out = []
    for i in range(n):
        if i == 0:
            u = cad.v_norm(cad.v_sub(pts[1], pts[0]))
            nrm = cad.v_mul(cad.v_perp_r(u), dir_sign)
        elif i == n - 1:
            u = cad.v_norm(cad.v_sub(pts[-1], pts[-2]))
            nrm = cad.v_mul(cad.v_perp_r(u), dir_sign)
        else:
            u1 = cad.v_norm(cad.v_sub(pts[i], pts[i - 1]))
            u2 = cad.v_norm(cad.v_sub(pts[i + 1], pts[i]))
            n1 = cad.v_mul(cad.v_perp_r(u1), dir_sign)
            n2 = cad.v_mul(cad.v_perp_r(u2), dir_sign)
            bis = cad.v_add(n1, n2)
            bl = cad.v_len(bis)
            if bl < 1e-6:
                nrm = n1
            else:
                bn = (bis[0] / bl, bis[1] / bl)
                nrm = cad.v_mul(bn, 1.0 / max(0.68, cad.v_dot(bn, n1)))
        out.append(nrm)
    return out


def interpolate_at_s(pts: list[tuple[float, float]], cum: list[float], s_target: float) -> tuple[tuple[float, float], tuple[float, float]]:
    """Interpolate exact point and unit forward tangent along `pts` at arc distance `s_target`."""
    for i in range(len(pts) - 1):
        if cum[i + 1] >= s_target:
            span = max(1e-6, cum[i + 1] - cum[i])
            t = max(0.0, min(1.0, (s_target - cum[i]) / span))
            p0, p1 = pts[i], pts[i + 1]
            pm = (p0[0] + (p1[0] - p0[0]) * t, p0[1] + (p1[1] - p0[1]) * t)
            u = cad.v_norm(cad.v_sub(p1, p0))
            return pm, u
    return pts[-1], cad.v_norm(cad.v_sub(pts[-1], pts[-2]))


def build_kerb_and_trim_buckets(
    edge_pts: list[tuple[float, float]],
    w_prof: list[float],
    dir_sign_to_road: float,
    mask_skip_trim_fn=None,
) -> dict[str, list[list[tuple[float, float]]]]:
    """Build 3/4 dimensional stone kerb + natural grass-paver edging + uniform radial ~20 px curb stone joints.

    Cross-section from usable pavers (-2.50) across asphalt edge (0.0) into contact shadow:
      - [-2.50 .. -1.65] : [Viền đá phía trong] (0.85 px mortar seam separating pavers from curb stone)
      - [-1.70 .. -0.65] : [Mặt trên bó vỉa] (n3 warm stone top face, slightly shaded n2 only when steep SE)
      - [-0.85 .. +0.10] : [Cạnh bắt sáng] (crisp ~0.95 px n4 upper-left lip highlight, n3 on deeply turned back sides)
      - [ 0.00 .. +riser]: [Thành đứng bó vỉa] (0.45..1.90 px viewing-angle vertical riser: tall on south-facing drops, low on backs!)
      - [+riser .. +sh  ]: [Bóng tiếp xúc] (0.65..1.05 px crisp ink shadow onto asphalt; unbroken continuous silhouette)
    Total sidewalk encroachment <= 2.50 px past road edge -> keeps >= 18.50 px clear pavers everywhere.
    """
    buckets: dict[str, list[list[tuple[float, float]]]] = {
        "trim": [],
        "stone_trim": [],
        "coping_sun": [],
        "coping_shade": [],
        "riser_mid": [],
        "riser_dark": [],
        "shadow": [],
        "joints": [],
    }
    pts = clean_pts(edge_pts, 0.75)
    n = len(pts)
    cum, total_len = cumulative_dist(pts)
    v_norms = vertex_normals(pts, dir_sign_to_road)

    def end_taper(s: float) -> float:
        d_end = min(s, total_len - s)
        if d_end >= 20.0:
            return 1.0
        t = max(0.0, min(1.0, d_end / 20.0))
        return 0.45 + 0.55 * (t * t * (3.0 - 2.0 * t))

    def riser_depth(ny: float, taper_val: float) -> float:
        # 3/4 view: facing South (ny > 0) exposes vertical stone drop (~1.85 px);
        # facing East/West (ny = 0) shows ~1.05 px side stone; facing North (ny < 0) shows minimal ~0.40 px back lip.
        vis = 0.38 + 0.67 * max(0.0, 1.0 + ny) if ny < 0.0 else (1.05 + 0.85 * ny)
        return max(0.35, min(1.90, vis)) * taper_val

    def shadow_depth(ny: float, taper_val: float) -> float:
        sh = 0.65 + 0.42 * max(0.0, ny + 0.35)
        return sh * taper_val

    # Continuous contact shadow ribbon (outside riser onto asphalt, never broken by masonry joints!)
    sh_in_pts = []
    sh_out_pts = []
    for i in range(n):
        ny = v_norms[i][1]
        t_val = end_taper(cum[i])
        r_d = riser_depth(ny, t_val)
        s_d = shadow_depth(ny, t_val)
        sh_in_pts.append(cad.v_add(pts[i], cad.v_mul(v_norms[i], max(0.15, r_d - 0.15))))
        sh_out_pts.append(cad.v_add(pts[i], cad.v_mul(v_norms[i], r_d + s_d)))
    sa_c, sb_c = simplify_collinear_pair(sh_in_pts, sh_out_pts, 0.015)
    buckets["shadow"].append(ensure_ccw(clean_pts(sa_c, 0.2) + list(reversed(clean_pts(sb_c, 0.2)))))

    # Helper to batch consecutive segments sharing the same palette bucket into single continuous ribbons (slashes vertex count & prevents micro-quad seams)
    def _close_ribbon(bk: str, tc: list[tuple[float, float]], bc: list[tuple[float, float]]) -> None:
        tc_s, bc_s = simplify_collinear_pair(tc, bc, 0.015)
        poly = ensure_ccw(clean_pts(tc_s, 0.2) + list(reversed(clean_pts(bc_s, 0.2))))
        if len(poly) >= 3 and abs(poly_area(poly)) >= 0.05:
            buckets[bk].append(poly)

    def emit_ribbon_runs(seg_recs: list[tuple[str, tuple[float, float], tuple[float, float], tuple[float, float], tuple[float, float]]]) -> None:
        if not seg_recs:
            return
        run_bucket = seg_recs[0][0]
        top_chain = [seg_recs[0][1], seg_recs[0][2]]
        bot_chain = [seg_recs[0][3], seg_recs[0][4]]
        for rec in seg_recs[1:]:
            bk, a0, a1, b0, b1 = rec
            if bk == run_bucket and cad.v_len(cad.v_sub(a0, top_chain[-1])) < 0.05 and cad.v_len(cad.v_sub(b0, bot_chain[-1])) < 0.05:
                top_chain.append(a1)
                bot_chain.append(b1)
            else:
                _close_ribbon(run_bucket, top_chain, bot_chain)
                run_bucket = bk
                top_chain = [a0, a1]
                bot_chain = [b0, b1]
        _close_ribbon(run_bucket, top_chain, bot_chain)

    inner_seam_recs = []
    top_recs = []
    lip_recs = []
    riser_recs = []

    # Per-segment kerb planes matching local sun_dot & 3/4 elevation
    for i in range(n - 1):
        p0, p1 = pts[i], pts[i + 1]
        seg = cad.v_sub(p1, p0)
        slen = cad.v_len(seg)
        if slen < 0.2:
            continue
        u = (seg[0] / slen, seg[1] / slen)
        n_seg = cad.v_mul(cad.v_perp_r(u), dir_sign_to_road)
        sun_dot = cad.v_dot(n_seg, SUN_DIR)
        t0, t1 = end_taper(cum[i]), end_taper(cum[i + 1])
        n0, n1_v = v_norms[i], v_norms[i + 1]

        # 1. [Viền đá phía trong] -2.50 .. -1.65 (crisp stone inner border separating pavers from curb block)
        inner_seam_recs.append((
            "riser_mid" if sun_dot > 0.15 else "joints",
            cad.v_add(p0, cad.v_mul(n0, -2.50 * t0)),
            cad.v_add(p1, cad.v_mul(n1_v, -2.50 * t1)),
            cad.v_add(p0, cad.v_mul(n0, -1.65 * t0)),
            cad.v_add(p1, cad.v_mul(n1_v, -1.65 * t1)),
        ))

        # 2. [Mặt trên bó vỉa] -1.70 .. -0.60
        top_recs.append((
            "coping_shade",
            cad.v_add(p0, cad.v_mul(n0, -1.70 * t0)),
            cad.v_add(p1, cad.v_mul(n1_v, -1.70 * t1)),
            cad.v_add(p0, cad.v_mul(n0, -0.60 * t0)),
            cad.v_add(p1, cad.v_mul(n1_v, -0.60 * t1)),
        ))

        # 3. [Cạnh bắt sáng] -0.82 .. +0.12 (sharp ~0.95 px front catchlight lip so 1x reads crisp!)
        lip_recs.append((
            "coping_sun" if (sun_dot > -0.45 or n_seg[1] > -0.25) else "coping_shade",
            cad.v_add(p0, cad.v_mul(n0, -0.82 * t0)),
            cad.v_add(p1, cad.v_mul(n1_v, -0.82 * t1)),
            cad.v_add(p0, cad.v_mul(n0, 0.12 * t0)),
            cad.v_add(p1, cad.v_mul(n1_v, 0.12 * t1)),
        ))

        # 4. [Thành đứng bó vỉa] +0.02 .. +riser_depth(n_seg.y)
        r0 = riser_depth(n0[1], t0)
        r1 = riser_depth(n1_v[1], t1)
        riser_recs.append((
            "riser_mid" if sun_dot >= -0.08 else "riser_dark",
            cad.v_add(p0, cad.v_mul(n0, 0.02)),
            cad.v_add(p1, cad.v_mul(n1_v, 0.02)),
            cad.v_add(p0, cad.v_mul(n0, r0)),
            cad.v_add(p1, cad.v_mul(n1_v, r1)),
        ))

    emit_ribbon_runs(inner_seam_recs)
    emit_ribbon_runs(top_recs)
    emit_ribbon_runs(lip_recs)
    emit_ribbon_runs(riser_recs)

    # 5. Arc-length uniform radial masonry joints (16-24 px stones, rotated strictly along perpendicular!)
    usable_span = total_len - 40.0
    if usable_span >= STONE_BLOCK_LEN_PX:
        n_stones = max(1, round(usable_span / STONE_BLOCK_LEN_PX))
        step_s = usable_span / float(n_stones)
        for k in range(n_stones + 1):
            s_cur = 20.0 + k * step_s
            pm, u = interpolate_at_s(pts, cum, s_cur)
            n_rad = cad.v_mul(cad.v_perp_r(u), dir_sign_to_road)
            t_cur = end_taper(s_cur)
            r_cur = riser_depth(n_rad[1], t_cur)
            pu0 = cad.v_sub(pm, cad.v_mul(u, 0.45))
            pu1 = cad.v_add(pm, cad.v_mul(u, 0.45))
            tick = ensure_ccw([
                cad.v_add(pu0, cad.v_mul(n_rad, -2.40 * t_cur)),
                cad.v_add(pu1, cad.v_mul(n_rad, -2.40 * t_cur)),
                cad.v_add(pu1, cad.v_mul(n_rad, r_cur * 0.92)),
                cad.v_add(pu0, cad.v_mul(n_rad, r_cur * 0.92)),
            ])
            buckets["joints"].append(tick)

    # 6. Directional grass-paver border (1-2 px natural edge: soft veg1 turf overhang + muted n2 stone edge, zero dark ring!)
    verge_pts = cad.offset_polyline(pts, [-w for w in w_prof], max_miter_ratio=1.22)
    cur_run_e: list[tuple[float, float]] = []
    cur_run_w: list[float] = []
    trim_runs: list[tuple[list[tuple[float, float]], list[float]]] = []
    for i, vp in enumerate(verge_pts):
        skip = mask_skip_trim_fn(vp) if mask_skip_trim_fn else False
        if not skip:
            cur_run_e.append(pts[i])
            cur_run_w.append(w_prof[i])
        else:
            if len(cur_run_e) >= 3:
                trim_runs.append((cur_run_e, cur_run_w))
            cur_run_e, cur_run_w = [], []
    if len(cur_run_e) >= 3:
        trim_runs.append((cur_run_e, cur_run_w))

    for e_run, w_run in trim_runs:
        rcum, rtot = cumulative_dist(e_run)
        if rtot < 4.0:
            continue
        # Directional thickness: where grass sits north/left of pavers (n_to_paver = n_seg, so n_seg.y > 0), grass casts slightly fuller veg1 edge (~1.05 px);
        # where grass sits below/right of pavers, keep veg1 lighter (~0.65 px) with a clean ~0.80 px warm stone edge (n2)!
        e_norms = vertex_normals(e_run, dir_sign_to_road)
        d_turf_out = []
        d_turf_in = []
        d_stone_out = []
        d_stone_in = []
        for i in range(len(e_run)):
            t_end = min(1.0, min(rcum[i], rtot - rcum[i]) / 14.0)
            ny_to_paver = e_norms[i][1]  # >0 means grass is ABOVE pavers
            turf_th = (0.55 + 0.45 * max(0.0, ny_to_paver + 0.25)) * (0.4 + 0.6 * t_end)
            stone_th = (0.50 + 0.35 * max(0.0, 0.35 - ny_to_paver)) * (0.4 + 0.6 * t_end)
            d_turf_out.append(-(w_run[i] + turf_th))
            d_turf_in.append(-(w_run[i] - 0.10))
            d_stone_out.append(-(w_run[i] + 0.05))
            d_stone_in.append(-(w_run[i] - stone_th))

        ta = cad.offset_polyline(e_run, d_turf_out, max_miter_ratio=1.12)
        tb = cad.offset_polyline(e_run, d_turf_in, max_miter_ratio=1.12)
        ta_s, tb_s = simplify_collinear_pair(ta, tb, 0.02)
        buckets["trim"].append(ensure_ccw(clean_pts(ta_s, 0.45) + list(reversed(clean_pts(tb_s, 0.45)))))

        sa = cad.offset_polyline(e_run, d_stone_out, max_miter_ratio=1.12)
        sb = cad.offset_polyline(e_run, d_stone_in, max_miter_ratio=1.12)
        sa_s, sb_s = simplify_collinear_pair(sa, sb, 0.02)
        buckets["stone_trim"].append(ensure_ccw(clean_pts(sa_s, 0.45) + list(reversed(clean_pts(sb_s, 0.45)))))

    return buckets


def add_chamfer_bay_profile(
    pts: list[tuple[float, float]],
    w: list[float],
    bays: list[dict],
) -> list[float]:
    """Smoothstep/chamfer-shaped stone rest bays projecting perpendicularly into outer lawn behind benches/bins.
    bays = [{"c": (x,y), "half_flat": float, "ramp": float, "depth": float}, ...]
    """
    cum, _ = cumulative_dist(pts)
    bay_stations = []
    for bay in bays:
        cx, cy = bay["c"]
        best_i = min(range(len(pts)), key=lambda i: (pts[i][0] - cx) ** 2 + (pts[i][1] - cy) ** 2)
        bay_stations.append((cum[best_i], bay["half_flat"], bay["ramp"], bay["depth"]))

    def sm(t: float) -> float:
        t = max(0.0, min(1.0, t))
        return t * t * (3.0 - 2.0 * t)

    out = list(w)
    for i, s in enumerate(cum):
        extra = 0.0
        for s_c, hf, rmp, dp in bay_stations:
            dist = abs(s - s_c)
            if dist <= hf:
                extra = max(extra, dp)
            elif dist < hf + rmp:
                u = 1.0 - (dist - hf) / rmp
                # Gentle rounded chamfer bevel (70% linear + 30% smoothstep for clean 45-deg corners without jagged steps!)
                b = 0.65 * u + 0.35 * sm(u)
                extra = max(extra, dp * b)
        out[i] += extra
    return out


def add_threshold_band_on_end(
    colored_thresholds: list[tuple[list[tuple[float, float]], tuple[float, float, float, float]]],
    p_edge: tuple[float, float],
    p_verge: tuple[float, float],
    u_into_pilot: tuple[float, float],
    s_center: float = 1.6,
    half_len: float = 1.7,
) -> None:
    """Place a flush 3.4 px stone threshold sill strictly aligned with the actual [p_edge -> p_verge] cut boundary."""
    t_vec = cad.v_sub(p_verge, p_edge)
    span = cad.v_len(t_vec)
    if span < 4.0:
        return
    t_dir = (t_vec[0] / span, t_vec[1] / span)
    # Keep cleanly inside [0.4 .. span - 0.3] so ends never overhang asphalt or grass border
    a0 = cad.v_add(p_edge, cad.v_mul(t_dir, 0.40))
    a1 = cad.v_add(p_edge, cad.v_mul(t_dir, span - 0.30))

    # Project strips along u_into_pilot shifted by s_center (strictly inside Sidewalks, never poking outside cut!)
    def strip(o0: float, o1: float) -> list[tuple[float, float]]:
        return ensure_ccw([
            cad.v_add(a0, cad.v_mul(u_into_pilot, s_center + o0)),
            cad.v_add(a1, cad.v_mul(u_into_pilot, s_center + o0)),
            cad.v_add(a1, cad.v_mul(u_into_pilot, s_center + o1)),
            cad.v_add(a0, cad.v_mul(u_into_pilot, s_center + o1)),
        ])

    # Place highlight edge on upper-left side in screen space
    dot_ul = cad.v_dot(u_into_pilot, SUN_DIR)
    # [Outer seam -> catchlight -> stone slab -> inner seam]
    if dot_ul < 0.0:
        colored_thresholds.append((strip(-half_len, -half_len + 0.65), COL["n1"]))
        colored_thresholds.append((strip(-half_len + 0.60, -half_len + 1.50), COL["n4"]))
        colored_thresholds.append((strip(-half_len + 1.45, half_len - 0.60), COL["n3"]))
        colored_thresholds.append((strip(half_len - 0.65, half_len), COL["n1"]))
    else:
        colored_thresholds.append((strip(-half_len, -half_len + 0.65), COL["n1"]))
        colored_thresholds.append((strip(-half_len + 0.60, half_len - 1.45), COL["n3"]))
        colored_thresholds.append((strip(half_len - 1.50, half_len - 0.60), COL["n4"]))
        colored_thresholds.append((strip(half_len - 0.65, half_len), COL["n1"]))


def build_synced_sidewalk_and_edge(edge_pts: list[tuple[float, float]], width_fn):
    e = clean_pts(edge_pts, 0.75)
    w = width_fn(e)
    verge = cad.offset_polyline(e, [-x for x in w], max_miter_ratio=1.35)
    return e, w, verge


def main() -> int:
    sol = cad.solve_pilot_geometry()
    raw_ne, raw_in, raw_sw = cad.build_boundaries(sol)

    # Subdivide raw_ne ONLY around the bench/bin bays (~6.5 px spacing) so chamfer corners stay razor-clean without bloating road curves
    bay_specs_ne = [
        {"c": (-1166.0, -2177.0), "half_flat": 9.5,  "ramp": 9.0,  "depth": 12.0},  # DolphinBinNhaAn full paved apron
        {"c": (-1088.0, -2244.0), "half_flat": 27.0, "ramp": 13.0, "depth": 20.5},  # BenchNhaAn0 + BenchNhaAn1 clean separated alcoves
        {"c": (-935.0,  -2318.0), "half_flat": 16.0, "ramp": 11.0, "depth": 19.5},  # BenchB0 rest bay
        {"c": (-860.0,  -2336.0), "half_flat": 16.0, "ramp": 11.0, "depth": 17.5},  # BenchB1 rest bay
    ]
    raw_ne = cad.refine_pts_near(raw_ne, [b["c"] for b in bay_specs_ne], radius=48.0, max_seg=6.5)

    def width_ne_fn(pts):
        w = cad.tapered_width_profile(pts, 28.0, 26.0, 21.0, ramp_len=80.0)
        for idx, p in enumerate(pts):
            d_nha = cad.v_len(cad.v_sub(p, (-1119.0, -2193.0)))
            if d_nha < 95.0:
                w[idx] += 10.0 * 0.5 * (1.0 + math.cos(math.pi * d_nha / 95.0))
        return add_chamfer_bay_profile(pts, w, bay_specs_ne)

    def width_sw_fn(pts):
        return cad.tapered_width_profile(pts, 29.0, 25.0, 26.5, ramp_len=85.0)

    edge_outer_ne, w_ne_prof, verge_outer_ne = build_synced_sidewalk_and_edge(raw_ne, width_ne_fn)
    edge_outer_sw, w_sw_prof, verge_outer_sw = build_synced_sidewalk_and_edge(raw_sw, width_sw_fn)
    edge_inner, w_in_prof, verge_inner = build_synced_sidewalk_and_edge(raw_in, cad.inner_sidewalk_profile)

    def _collinear_only(pts: list[tuple[float, float]], eps: float = 0.03) -> list[tuple[float, float]]:
        out, _ = simplify_collinear_pair(pts, pts, eps)
        return out

    asphalt_poly = ensure_ccw(_collinear_only(clean_pts(edge_outer_ne + edge_inner + edge_outer_sw, 0.5), 0.03))

    sw_ne_a, sw_ne_b = simplify_collinear_pair(cad.offset_polyline(edge_outer_ne, +0.6, 1.35), verge_outer_ne, 0.02)
    sw_sw_a, sw_sw_b = simplify_collinear_pair(cad.offset_polyline(edge_outer_sw, +0.6, 1.35), verge_outer_sw, 0.02)
    sw_in_a, sw_in_b = simplify_collinear_pair(cad.offset_polyline(edge_inner, +0.6, 1.35), verge_inner, 0.02)
    sw_ne = ensure_ccw(clean_pts(sw_ne_a + list(reversed(sw_ne_b)), 0.5))
    sw_sw = ensure_ccw(clean_pts(sw_sw_a + list(reversed(sw_sw_b)), 0.5))
    sw_in = ensure_ccw(clean_pts(sw_in_a + list(reversed(sw_in_b)), 0.5))

    def capped_mask_ne(pts):
        base = cad.tapered_width_profile(pts, 0.0, 20.0, 0.0, ramp_len=40.0)
        for i, p in enumerate(pts):
            if cad.v_len(cad.v_sub(p, sol["C_g1_n"])) < 80.0:
                base[i] = min(base[i], 11.0)
        return base

    w_mask_ne = capped_mask_ne(edge_outer_ne)
    mask_ne_out = cad.offset_polyline(edge_outer_ne, [-(w_ne_prof[i] + w_mask_ne[i]) for i in range(len(edge_outer_ne))], max_miter_ratio=1.2)
    mask_ne_in = cad.offset_polyline(edge_outer_ne, [-(w_ne_prof[i] - 3.5) for i in range(len(edge_outer_ne))], max_miter_ratio=1.2)
    mask_ne_poly = ensure_ccw(clean_pts(mask_ne_in + list(reversed(mask_ne_out)), 0.5))

    def capped_mask_sw(pts):
        base = cad.tapered_width_profile(pts, 0.0, 22.0, 0.0, ramp_len=40.0)
        for i, p in enumerate(pts):
            if cad.v_len(cad.v_sub(p, sol["C_g1_s"])) < 80.0:
                base[i] = min(base[i], 11.0)
        return base

    w_mask_sw = capped_mask_sw(edge_outer_sw)
    mask_sw_out = cad.offset_polyline(edge_outer_sw, [-(w_sw_prof[i] + w_mask_sw[i]) for i in range(len(edge_outer_sw))], max_miter_ratio=1.2)
    mask_sw_in = cad.offset_polyline(edge_outer_sw, [-(w_sw_prof[i] - 3.5) for i in range(len(edge_outer_sw))], max_miter_ratio=1.2)
    mask_sw_skirt = ensure_ccw(clean_pts(mask_sw_in + list(reversed(mask_sw_out)), 0.5))

    sw_triangle_patch = ensure_ccw([
        (-958.0, -1297.0),
        (-932.0, -1318.0),
        (-946.0, -1364.0),
        (-980.0, -1392.0),
        (-1026.0, -1380.0),
        (-1012.0, -1322.0),
        (-988.0, -1308.0),
    ])

    inner_north_pts = []
    inner_north_w = []
    inner_north_d = []
    for i, p in enumerate(edge_inner):
        deg = math.degrees(math.atan2(p[1] - cad.CB[1], p[0] - cad.CB[0]))
        deg_cw = deg if deg >= 165.0 else deg + 360.0
        if 167.0 <= deg_cw <= 328.0:
            inner_north_pts.append(p)
            inner_north_w.append(w_in_prof[i])
            inner_north_d.append(28.5 if deg_cw <= 198.0 else 24.0)
    mask_in_north = None
    if len(inner_north_pts) >= 4:
        taper = cad.tapered_width_profile(inner_north_pts, 0.0, 28.5, 8.0, ramp_len=28.0)
        eff = [min(taper[i], inner_north_d[i]) for i in range(len(inner_north_pts))]
        m_in = cad.offset_polyline(inner_north_pts, [-(inner_north_w[i] - 3.5) for i in range(len(inner_north_pts))], max_miter_ratio=1.2)
        m_out = cad.offset_polyline(inner_north_pts, [-(inner_north_w[i] + eff[i]) for i in range(len(inner_north_pts))], max_miter_ratio=1.2)
        mask_in_north = ensure_ccw(clean_pts(m_in + list(reversed(m_out)), 0.5))

    def skip_ne_trim(vp: tuple[float, float]) -> bool:
        if vp[0] > -732.0 and vp[1] < -2185.0:
            return True
        # Leave covered walkway archway entrance (-1149..-1108) open without grass trim across pavers
        if cad.v_len(cad.v_sub(vp, (-1127.0, -2197.0))) < 24.0:
            return True
        return False

    def skip_in_trim(vp: tuple[float, float]) -> bool:
        deg = math.degrees(math.atan2(vp[1] - cad.CB[1], vp[0] - cad.CB[0]))
        deg_cw = deg if deg >= 165.0 else deg + 360.0
        if 167.0 <= deg_cw <= 328.0:
            return False
        if -808.0 <= vp[0] <= -765.0 and -1425.0 <= vp[1] <= -1314.0:
            return False
        return True

    b_ne = build_kerb_and_trim_buckets(edge_outer_ne, w_ne_prof, +1.0, skip_ne_trim)
    b_sw = build_kerb_and_trim_buckets(edge_outer_sw, w_sw_prof, +1.0, None)
    b_in = build_kerb_and_trim_buckets(edge_inner, w_in_prof, +1.0, skip_in_trim)

    all_buckets: dict[str, list[list[tuple[float, float]]]] = {}
    for k in b_ne:
        all_buckets[k] = b_ne[k] + b_sw[k] + b_in[k]

    # Deliberate flush architectural threshold stone bands at all v03 <-> v02 boundaries + Nha An covered walkway mouth.
    # Placed in a dedicated TransitionThresholds node between Sidewalks and Kerb* so Phase 2B.3B can remove it cleanly and Kerb* only tracks raised stone kerbs.
    threshold_polys: list[tuple[list[tuple[float, float]], tuple[float, float, float, float]]] = []
    if ENABLE_V02_SEAM_THRESHOLDS:
        # 1. CUT_W North & South (Gate 1 scanner threshold)
        add_threshold_band_on_end(
            threshold_polys, edge_outer_ne[0], verge_outer_ne[0],
            cad.v_norm(cad.v_sub(edge_outer_ne[1], edge_outer_ne[0]))
        )
        add_threshold_band_on_end(
            threshold_polys, edge_outer_sw[-1], verge_outer_sw[-1],
            cad.v_norm(cad.v_sub(edge_outer_sw[-2], edge_outer_sw[-1]))
        )

        # 2. CUT_NE North & South (Cafe Voi)
        add_threshold_band_on_end(
            threshold_polys, edge_outer_ne[-1], verge_outer_ne[-1],
            cad.v_norm(cad.v_sub(edge_outer_ne[-2], edge_outer_ne[-1]))
        )
        add_threshold_band_on_end(
            threshold_polys, edge_inner[0], verge_inner[0],
            cad.v_norm(cad.v_sub(edge_inner[1], edge_inner[0]))
        )

        # 3. CUT_S SW (Toa B South Fork sidewalk, curb-to-lawn bounded — SE open Toa A plaza joins flush without a partial dangling sill)
        add_threshold_band_on_end(
            threshold_polys, edge_outer_sw[0], verge_outer_sw[0],
            cad.v_norm(cad.v_sub(edge_outer_sw[1], edge_outer_sw[0]))
        )

    if ENABLE_TRANSITION_THRESHOLDS:
        # 4. Gate_to_NhaAn covered walkway archway threshold sill between CheekSw & CheekNe piers
        arch_a = (-1146.0, -2181.0)
        arch_b = (-1114.0, -2214.0)
        u_arch = cad.v_norm(cad.v_sub(arch_b, arch_a))
        n_arch = cad.v_perp_r(u_arch)  # points SE toward road
        add_threshold_band_on_end(threshold_polys, arch_a, arch_b, n_arch, s_center=0.0, half_len=1.5)

    lines: list[str] = [
        '[gd_scene format=3]',
        '',
        '[ext_resource type="Texture2D" path="res://assets/tiles/uit_grass_v02.png" id="1_grass"]',
        '[ext_resource type="Texture2D" path="res://assets/tiles/uit_paver_v03.png" id="2_paver"]',
        '[ext_resource type="Texture2D" path="res://assets/tiles/uit_asphalt_v03.png" id="3_asphalt"]',
        '',
        '[node name="PilotRoadRemasterGround" type="Node2D"]',
        'z_index = -48',
        'texture_filter = 1',
        'metadata/note = "Display only (PD-031, Phase 2B.3A Revision): parametric road, dimensional 3/4 kerb, bench alcoves, and stone transition thresholds for Nha An -> Toa B pilot route. Built by game/art_source/uit_pilot_road_v03/build_pilot_road_scene.py."',
        '',
    ]

    mask_polys = [mask_ne_poly, mask_sw_skirt, sw_triangle_patch]
    if mask_in_north:
        mask_polys.append(mask_in_north)
    m_verts, m_idxs = merge_multi_polys(mask_polys)
    lines += [
        '[node name="GrassMask" type="Polygon2D" parent="."]',
        'texture_repeat = 2',
        'texture = ExtResource("1_grass")',
        f'polygon = {fmt_vec2_array(m_verts)}',
        f'polygons = [{", ".join("PackedInt32Array(" + ", ".join(str(x) for x in il) + ")" for il in m_idxs)}]',
        '',
    ]

    sw_verts, sw_idxs = merge_multi_polys([sw_ne, sw_sw, sw_in])
    lines += [
        '[node name="Sidewalks" type="Polygon2D" parent="."]',
        'texture_repeat = 2',
        'texture = ExtResource("2_paver")',
        f'polygon = {fmt_vec2_array(sw_verts)}',
        f'polygons = [{", ".join("PackedInt32Array(" + ", ".join(str(x) for x in il) + ")" for il in sw_idxs)}]',
        '',
    ]

    lines += [
        '[node name="Asphalt" type="Polygon2D" parent="."]',
        'texture_repeat = 2',
        'texture = ExtResource("3_asphalt")',
        f'polygon = {fmt_vec2_array(asphalt_poly)}',
        '',
    ]

    n_layers = 3
    total_verts = len(m_verts) + len(sw_verts) + len(asphalt_poly)

    if threshold_polys:
        tv, tc, ti = merge_multi_polys_colored(threshold_polys)
        if tv:
            n_layers += 1
            total_verts += len(tv)
            lines += [
                '[node name="TransitionThresholds" type="Polygon2D" parent="."]',
                f'polygon = {fmt_vec2_array(tv)}',
                f'vertex_colors = {fmt_color_array(tc)}',
                f'polygons = [{", ".join("PackedInt32Array(" + ", ".join(str(x) for x in il) + ")" for il in ti)}]',
                '',
            ]

    # Batched layers: GrassStoneTrim + GrassTrim share one GrassBorders node (keeps total node count minimal); raised 3/4 kerbs follow on top
    grass_colored = [(p, COL["n2"]) for p in all_buckets["stone_trim"]] + [(p, COL["veg1"]) for p in all_buckets["trim"]]
    if grass_colored:
        gv, gc, gi = merge_multi_polys_colored(grass_colored)
        if gv:
            n_layers += 1
            total_verts += len(gv)
            lines += [
                '[node name="GrassBorders" type="Polygon2D" parent="."]',
                f'polygon = {fmt_vec2_array(gv)}',
                f'vertex_colors = {fmt_color_array(gc)}',
                f'polygons = [{", ".join("PackedInt32Array(" + ", ".join(str(x) for x in il) + ")" for il in gi)}]',
                '',
            ]

    layer_defs = [
        ("KerbShadow",      all_buckets["shadow"],       COL["ink"]),
        ("KerbRiserMid",    all_buckets["riser_mid"],    COL["n2"]),
        ("KerbRiserDark",   all_buckets["riser_dark"],   COL["n1"]),
        ("KerbCopingShade", all_buckets["coping_shade"], COL["n3"]),
        ("KerbCopingSun",   all_buckets["coping_sun"],   COL["n4"]),
        ("KerbJoints",      all_buckets["joints"],       COL["n1"]),
    ]
    for node_name, plist, rgba in layer_defs:
        if not plist:
            continue
        v_buf, i_buf = merge_multi_polys(plist)
        if not v_buf:
            continue
        n_layers += 1
        total_verts += len(v_buf)
        lines += [
            f'[node name="{node_name}" type="Polygon2D" parent="."]',
            f'color = Color({rgba[0]:.4f}, {rgba[1]:.4f}, {rgba[2]:.4f}, {rgba[3]:.4f})',
            f'polygon = {fmt_vec2_array(v_buf)}',
            f'polygons = [{", ".join("PackedInt32Array(" + ", ".join(str(x) for x in il) + ")" for il in i_buf)}]',
            '',
        ]

    text = "\n".join(lines)
    if "--check" in sys.argv[1:]:
        fresh = SCENE_OUT.exists() and SCENE_OUT.read_text(encoding="utf-8") == text
        print(f"{'FRESH' if fresh else 'STALE'}: {SCENE_OUT}")
        return 0 if fresh else 1
    SCENE_OUT.parent.mkdir(parents=True, exist_ok=True)
    SCENE_OUT.write_text(text, encoding="utf-8")
    print(f"Generated {SCENE_OUT}: {n_layers} Polygon2D layers, total vertices={total_verts}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
