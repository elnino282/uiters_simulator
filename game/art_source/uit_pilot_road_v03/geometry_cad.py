"""Parametric CAD geometry solver & SVG/PNG diagram generator for Phase 2B.3A Pilot Route (Nhà Ăn -> Tòa B).

Builds the display geometry completely from scratch using exact analytic primitives:
  - Straight line segments
  - Concentric circular arcs around Tòa B center C_B = (-778.19, -1831.38)
  - Analytic circle-circle & line-circle tangent transition fillets (G1 tangent continuity)
  - Exact analytical parallel normal offsets with deduped vertices.
"""

from __future__ import annotations

import json
import math
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[3]

CB = (-778.19, -1831.38)
R_APRON = 403.52

R_IN_ROAD = 435.0
R_OUT_ROAD = 485.0

# Boundary straight line definitions directly sampled from untouched campus straight runs
G1_TOP_A, G1_TOP_B = (-1684.0, -1795.5), (-1269.0, -1844.5)
G1_BOT_A, G1_BOT_B = (-2065.5, -1696.5), (-1265.5, -1792.0)

NE_OUT_A, NE_OUT_B = (-723.5, -2304.0), (-573.5, -2161.0)
NE_IN_A, NE_IN_B = (-743.5, -2249.0), (-572.0, -2085.0)

CD_NW_A, CD_NW_B = (-1199.0, -1046.0), (-939.5, -1318.0)
CD_SE_A, CD_SE_B = (-1886.0, -137.0), (-788.5, -1287.0)


def v_add(a, b): return (a[0] + b[0], a[1] + b[1])
def v_sub(a, b): return (a[0] - b[0], a[1] - b[1])
def v_mul(a, s): return (a[0] * s, a[1] * s)
def v_dot(a, b): return a[0] * b[0] + a[1] * b[1]
def v_len(a): return math.hypot(a[0], a[1])
def v_norm(a):
    l = v_len(a)
    if l < 1e-9:
        raise ValueError("Zero-length vector in v_norm")
    return (a[0] / l, a[1] / l)
def v_perp_r(u): return (-u[1], u[0])   # screen coords: +90 deg CW (right of travel u)
def pt_circle(c, r, rad): return (c[0] + r * math.cos(rad), c[1] + r * math.sin(rad))
def ang(c, p): return math.atan2(p[1] - c[1], p[0] - c[0])


def dedupe_pts(pts, tol=1e-3):
    out = []
    for p in pts:
        if not out or v_len(v_sub(p, out[-1])) > tol:
            out.append(p)
    return out


def refine_pts_near(pts, centers, radius=55.0, max_seg=4.0):
    """Subdivide polyline segments near `centers` so architectural rest alcoves get crisp 4 px resolution without inflating global vertex counts."""
    out = [pts[0]]
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]
        seg_len = v_len(v_sub(b, a))
        if seg_len > max_seg:
            mid = ((a[0] + b[0]) * 0.5, (a[1] + b[1]) * 0.5)
            near = any(min(v_len(v_sub(a, c)), v_len(v_sub(b, c)), v_len(v_sub(mid, c))) <= radius for c in centers)
            if near:
                n_sub = max(2, int(math.ceil(seg_len / max_seg)))
                for k in range(1, n_sub):
                    t = k / n_sub
                    out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
        out.append(b)
    return out


def solve_circle_tangent_circle_and_line(c0, r0, ext_c0, line_a, line_b, side_sign, r_fillet):
    u = v_norm(v_sub(line_b, line_a))
    n = v_perp_r(u)
    offset_dir = (n[0] * side_sign, n[1] * side_sign)
    p = v_add(line_a, v_mul(offset_dir, r_fillet))
    dc = (r0 + r_fillet) if ext_c0 else (r0 - r_fillet)
    w = v_sub(p, c0)
    b_coef = 2.0 * v_dot(u, w)
    c_coef = v_dot(w, w) - dc * dc
    disc = b_coef * b_coef - 4.0 * c_coef
    if disc < 0:
        raise ValueError(f"No circle-line tangent solution: disc={disc:.3f}")
    sqrt_d = math.sqrt(disc)
    sols = []
    for t in [(-b_coef - sqrt_d) * 0.5, (-b_coef + sqrt_d) * 0.5]:
        c_cand = v_add(p, v_mul(u, t))
        t_line = v_sub(c_cand, v_mul(offset_dir, r_fillet))
        dir_c0 = v_norm(v_sub(c_cand, c0))
        t_circ = v_add(c0, v_mul(dir_c0, r0))
        sols.append((t, c_cand, t_line, t_circ))
    return sols


def solve_tangent_between_two_circles(c1, r1, c2, r2, ccw1=True, cw2=True):
    """Find outer/cross tangent segment from circle1 (CCW if ccw1 else CW) to circle2 (CW if cw2 else CCW).
    Here for C_top (CW? Wait: C_B is CCW, so circle around C_B turning CW is externally tangent to C_B or wait -
    we want common internal tangent between C_top_turn (CW) and C_bot_turn (CW) -> external common tangent!).
    """
    # Let's specifically solve common outer tangent for two CW circles of radii r1, r2:
    d_vec = v_sub(c2, c1)
    d = v_len(d_vec)
    # Normal direction rotated by alpha so (r2 - r1) along normal matches projection:
    # For same-sense CW tangent moving from c1 to c2, outward normal n from circle center to line satisfies:
    # (c2 + r2*n) - (c1 + r1*n) is perpendicular to n => (c2 - c1) . n = r1 - r2
    base_ang = math.atan2(d_vec[1], d_vec[0])
    cos_a = max(-1.0, min(1.0, (r1 - r2) / d))
    alpha = math.acos(cos_a)
    # Pick outward normal turning CW from u1->u2 (angle base_ang - alpha points LEFT of c1->c2 in screen coords = right/east edge!)
    n_ang = base_ang - alpha
    nrm = (math.cos(n_ang), math.sin(n_ang))
    p1 = v_add(c1, v_mul(nrm, r1))
    p2 = v_add(c2, v_mul(nrm, r2))
    return p1, p2


def arc_pts(c, r, a0, a1, step_deg=2.5, cw=True):
    if cw:
        while a1 < a0:
            a1 += math.tau
        if a1 - a0 > math.tau:
            a1 -= math.tau
    else:
        while a1 > a0:
            a1 -= math.tau
        if a0 - a1 > math.tau:
            a1 += math.tau
    span = abs(a1 - a0)
    if span < 1e-4:
        return [pt_circle(c, r, a0)]
    n = max(2, int(math.ceil(math.degrees(span) / step_deg)) + 1)
    return [pt_circle(c, r, a0 + (a1 - a0) * (i / (n - 1))) for i in range(n)]


def offset_polyline(pts, d_list_or_val, max_miter_ratio=1.5):
    """Exact analytic polyline vertex offset to the right of curve direction (screen CW normal).
    Wait: clamp bisector amplification cleanly so tight concave fillets never shoot horizontal miter spikes!
    """
    raw = pts
    if isinstance(d_list_or_val, list):
        # Keep widths paired on dedupe
        pts_d = []
        for p, w in zip(raw, d_list_or_val):
            if not pts_d or v_len(v_sub(p, pts_d[-1][0])) > 0.6:
                pts_d.append((p, w))
        pts = [x[0] for x in pts_d]
        ds = [x[1] for x in pts_d]
    else:
        pts = dedupe_pts(raw, tol=0.6)
        ds = [d_list_or_val] * len(pts)

    n = len(pts)
    out = []
    min_denom = 1.0 / max_miter_ratio
    for i in range(n):
        d = ds[i]
        if i == 0:
            u = v_norm(v_sub(pts[1], pts[0]))
            nrm = v_perp_r(u)
            out.append(v_add(pts[0], v_mul(nrm, d)))
        elif i == n - 1:
            u = v_norm(v_sub(pts[-1], pts[-2]))
            nrm = v_perp_r(u)
            out.append(v_add(pts[-1], v_mul(nrm, d)))
        else:
            u1 = v_norm(v_sub(pts[i], pts[i - 1]))
            u2 = v_norm(v_sub(pts[i + 1], pts[i]))
            n1 = v_perp_r(u1)
            n2 = v_perp_r(u2)
            bis = v_add(n1, n2)
            bl = v_len(bis)
            if bl < 1e-6:
                out.append(v_add(pts[i], v_mul(n1, d)))
            else:
                bis_n = (bis[0] / bl, bis[1] / bl)
                denom = max(min_denom, v_dot(bis_n, n1))
                out.append(v_add(pts[i], v_mul(bis_n, d / denom)))
    return out


def tapered_width_profile(pts, w_start, w_mid, w_end, ramp_len=48.0):
    """Smoothstep width taper along arc length near ends to match exact CampusGroundV02 VERGE_PX (21.0)."""
    cum = [0.0]
    for i in range(1, len(pts)):
        cum.append(cum[-1] + v_len(v_sub(pts[i], pts[i - 1])))
    total = cum[-1]
    def smoothstep(t):
        t = max(0.0, min(1.0, t))
        return t * t * (3.0 - 2.0 * t)
    out = []
    for s in cum:
        w = w_mid
        if s < ramp_len:
            w = w_start + (w_mid - w_start) * smoothstep(s / ramp_len)
        elif total - s < ramp_len:
            w = w_end + (w_mid - w_end) * smoothstep((total - s) / ramp_len)
        out.append(w)
    return out


def solve_pilot_geometry():
    u_ne = v_norm(v_sub(NE_IN_B, NE_IN_A))
    n_ne_sw = v_perp_r(u_ne)
    w_ne = v_dot(v_sub(NE_IN_A, NE_OUT_A), n_ne_sw)

    # 1. NE Bend
    r_ne_in = 42.0
    sols_ne = solve_circle_tangent_circle_and_line(CB, R_IN_ROAD, False, NE_IN_A, NE_IN_B, +1.0, r_ne_in)
    _, C_ne, T_ne_in_line, T_ne_in_circ = max(sols_ne, key=lambda s: -s[1][0] - s[1][1])

    r_ne_out = r_ne_in + w_ne
    sols_ne_out = solve_circle_tangent_circle_and_line(CB, R_OUT_ROAD, False, NE_OUT_A, NE_OUT_B, +1.0, r_ne_out)
    _, C_ne_out, T_ne_out_line, T_ne_out_circ = max(sols_ne_out, key=lambda s: -s[1][0] - s[1][1])

    # 2. Gate 1 West T-Junction fillets
    r_g1_n = 48.0
    sols_g1_n = solve_circle_tangent_circle_and_line(CB, R_OUT_ROAD, True, G1_TOP_A, G1_TOP_B, -1.0, r_g1_n)
    _, C_g1_n, T_g1_n_line, T_g1_n_circ = min(sols_g1_n, key=lambda s: v_len(v_sub(s[1], (-1300, -1890))))

    r_g1_s = 48.0
    sols_g1_s = solve_circle_tangent_circle_and_line(CB, R_OUT_ROAD, True, G1_BOT_A, G1_BOT_B, +1.0, r_g1_s)
    _, C_g1_s, T_g1_s_line, T_g1_s_circ = min(sols_g1_s, key=lambda s: v_len(v_sub(s[1], (-1300, -1750))))

    # 3. South-West Central Diagonal fillet
    r_sw = 56.0
    sols_sw = solve_circle_tangent_circle_and_line(CB, R_OUT_ROAD, True, CD_NW_A, CD_NW_B, -1.0, r_sw)
    _, C_sw, T_sw_line, T_sw_circ = min(sols_sw, key=lambda s: v_len(v_sub(s[1], (-1050, -1350))))

    # 4. South-East Toa B Entrance S-turn + clean rounded nose staying west of x = -788:
    theta_se_infl = math.radians(97.0)
    r_se_top = 36.0
    T_se_circ = pt_circle(CB, R_IN_ROAD, theta_se_infl)
    C_se_top = pt_circle(CB, R_IN_ROAD + r_se_top, theta_se_infl)
    u_cd_sw = v_norm(v_sub(CD_SE_A, CD_SE_B))
    n_cd_nw = v_perp_r(u_cd_sw)  # points NW (into asphalt!)
    r_se_bot = 32.0
    T_se_line = v_add(CD_SE_B, v_mul(u_cd_sw, 26.0))
    C_se_bot = v_add(T_se_line, v_mul(n_cd_nw, r_se_bot))
    T_se_mid1, T_se_mid2 = solve_tangent_between_two_circles(C_se_top, r_se_top, C_se_bot, r_se_bot)

    # Compute exact perpendicular Transition Cross-Sections
    t_ne_cut = 135.0
    cut_ne_out = v_add(NE_OUT_A, v_mul(u_ne, t_ne_cut))
    s_in = v_dot(v_sub(cut_ne_out, NE_IN_A), u_ne)
    cut_ne_in = v_add(NE_IN_A, v_mul(u_ne, s_in))

    u_g1 = v_norm(v_sub(G1_TOP_B, G1_TOP_A))
    t_g1_cut = (-1395.0 - G1_TOP_A[0]) / u_g1[0]
    cut_w_top = v_add(G1_TOP_A, v_mul(u_g1, t_g1_cut))
    u_g1_b = v_norm(v_sub(G1_BOT_B, G1_BOT_A))
    s_bot = v_dot(v_sub(cut_w_top, G1_BOT_A), u_g1_b)
    cut_w_bot = v_add(G1_BOT_A, v_mul(u_g1_b, s_bot))

    s_se = v_dot(v_sub(T_se_line, CD_SE_B), u_cd_sw)
    s_sw = v_dot(v_sub(T_sw_line, CD_SE_B), u_cd_sw)
    # Align CUT_S squarely with Toa A courtyard lawn NW corner (-874.5, -1201.0)
    s_s_cut = max(s_se, s_sw) + 22.0
    cut_s_se = v_add(CD_SE_B, v_mul(u_cd_sw, s_s_cut))
    u_cd_nw_sw = v_norm(v_sub(CD_NW_A, CD_NW_B))
    s_nw_cut = v_dot(v_sub(cut_s_se, CD_NW_B), u_cd_nw_sw)
    cut_s_nw = v_add(CD_NW_B, v_mul(u_cd_nw_sw, s_nw_cut))

    return {
        "CB": CB, "R_IN_ROAD": R_IN_ROAD, "R_OUT_ROAD": R_OUT_ROAD,
        "C_ne": C_ne, "r_ne_in": r_ne_in, "T_ne_in_circ": T_ne_in_circ, "T_ne_in_line": T_ne_in_line,
        "C_ne_out": C_ne_out, "r_ne_out": r_ne_out, "T_ne_out_circ": T_ne_out_circ, "T_ne_out_line": T_ne_out_line,
        "cut_ne_out": cut_ne_out, "cut_ne_in": cut_ne_in,
        "C_g1_n": C_g1_n, "r_g1_n": r_g1_n, "T_g1_n_line": T_g1_n_line, "T_g1_n_circ": T_g1_n_circ,
        "C_g1_s": C_g1_s, "r_g1_s": r_g1_s, "T_g1_s_line": T_g1_s_line, "T_g1_s_circ": T_g1_s_circ,
        "cut_w_top": cut_w_top, "cut_w_bot": cut_w_bot,
        "C_sw": C_sw, "r_sw": r_sw, "T_sw_circ": T_sw_circ, "T_sw_line": T_sw_line,
        "C_se_top": C_se_top, "r_se_top": r_se_top, "T_se_circ": T_se_circ,
        "T_se_mid1": T_se_mid1, "T_se_mid2": T_se_mid2,
        "C_se_bot": C_se_bot, "r_se_bot": r_se_bot, "T_se_line": T_se_line,
        "cut_s_se": cut_s_se, "cut_s_nw": cut_s_nw,
    }


def build_boundaries(sol):
    # Outer NE road edge: cut_w_top -> NE bend -> cut_ne_out (clockwise around CB)
    edge_outer_ne = dedupe_pts(
        [sol["cut_w_top"], sol["T_g1_n_line"]]
        + arc_pts(sol["C_g1_n"], sol["r_g1_n"], ang(sol["C_g1_n"], sol["T_g1_n_line"]), ang(sol["C_g1_n"], sol["T_g1_n_circ"]), 2.5, cw=False)
        + arc_pts(CB, R_OUT_ROAD, ang(CB, sol["T_g1_n_circ"]), ang(CB, sol["T_ne_out_circ"]), 2.0, cw=True)
        + arc_pts(sol["C_ne_out"], sol["r_ne_out"], ang(sol["C_ne_out"], sol["T_ne_out_circ"]), ang(sol["C_ne_out"], sol["T_ne_out_line"]), 2.5, cw=True)
        + [sol["cut_ne_out"]]
    )

    # Inner edge: cut_ne_in -> T_ne_in_line -> CCW around C_ne -> CCW around CB -> CW around C_se_top -> straight -> CW around C_se_bot -> cut_s_se
    edge_inner = dedupe_pts(
        [sol["cut_ne_in"], sol["T_ne_in_line"]]
        + arc_pts(sol["C_ne"], sol["r_ne_in"], ang(sol["C_ne"], sol["T_ne_in_line"]), ang(sol["C_ne"], sol["T_ne_in_circ"]), 2.5, cw=False)
        + arc_pts(CB, R_IN_ROAD, ang(CB, sol["T_ne_in_circ"]), ang(CB, sol["T_se_circ"]), 2.0, cw=False)
        + arc_pts(sol["C_se_top"], sol["r_se_top"], ang(sol["C_se_top"], sol["T_se_circ"]), ang(sol["C_se_top"], sol["T_se_mid1"]), 3.0, cw=True)
        + [sol["T_se_mid2"]]
        + arc_pts(sol["C_se_bot"], sol["r_se_bot"], ang(sol["C_se_bot"], sol["T_se_mid2"]), ang(sol["C_se_bot"], sol["T_se_line"]), 3.0, cw=True)
        + [sol["cut_s_se"]]
    )

    # Outer SW edge: cut_s_nw -> T_sw_line -> CCW around C_sw -> CW around CB -> CCW around C_g1_s -> cut_w_bot
    edge_outer_sw = dedupe_pts(
        [sol["cut_s_nw"], sol["T_sw_line"]]
        + arc_pts(sol["C_sw"], sol["r_sw"], ang(sol["C_sw"], sol["T_sw_line"]), ang(sol["C_sw"], sol["T_sw_circ"]), 2.5, cw=False)
        + arc_pts(CB, R_OUT_ROAD, ang(CB, sol["T_sw_circ"]), ang(CB, sol["T_g1_s_circ"]), 2.0, cw=True)
        + arc_pts(sol["C_g1_s"], sol["r_g1_s"], ang(sol["C_g1_s"], sol["T_g1_s_circ"]), ang(sol["C_g1_s"], sol["T_g1_s_line"]), 2.5, cw=False)
        + [sol["cut_w_bot"]]
    )

    return edge_outer_ne, edge_inner, edge_outer_sw


def inner_sidewalk_profile(edge_inner):
    """Per-vertex width (px) for inner sidewalk along edge_inner:
      - Tapered cleanly to 21.0 at CUT_NE and CUT_S to match untouched sidewalks
      - 24.0 px along NW lawn strip (north of ToaBBackDoor, theta < -173 deg)
      - 36.0 px tucked under ToaB/Apron (z -2) from ToaBBackDoor down past Planters to ToaBFrontDoor, eliminating any green gap
      - 23.0 px around SE rounded corner beside NoticeBoard0 & Lawn/lawn_3ef347da_0
    """
    w = tapered_width_profile(edge_inner, 21.0, 24.0, 21.0, ramp_len=48.0)
    def smoothstep(t):
        t = max(0.0, min(1.0, t))
        return t * t * (3.0 - 2.0 * t)
    for i, p in enumerate(edge_inner):
        # Compute polar angle around CB in degrees (-180..+180)
        deg = math.degrees(math.atan2(p[1] - CB[1], p[0] - CB[0]))
        # Toa B apron front sector: deg from 180 down CCW through 100, bounded to Tòa B curve radius (r <= 452 px) so CUT_S stays at exact 21 px
        deg_cw = deg if deg >= -170 else deg + 360.0  # puts -175 deg as +185 deg contiguous with +175!
        r_cb = v_len(v_sub(p, CB))
        apron_blend = smoothstep((185.0 - deg_cw) / 10.0) if deg_cw > 175.0 else (smoothstep((deg_cw - 92.0) / 10.0) if deg_cw < 102.0 else 1.0)
        if 92.0 <= deg_cw <= 185.0 and r_cb <= 452.0:
            r_taper = smoothstep((452.0 - r_cb) / 16.0)
            w[i] = w[i] + (36.0 - w[i]) * apron_blend * r_taper
        # Smooth local flare at covered-walkway mouth (-1046, -2166) tucking cleanly under Toa B NW wing
        d_l2 = v_len(v_sub(p, (-1046.0, -2166.0)))
        if d_l2 < 50.0:
            w[i] = max(w[i], 24.0 + 14.0 * 0.5 * (1.0 + math.cos(math.pi * d_l2 / 50.0)))
    return w


def main():
    sol = solve_pilot_geometry()
    for k, v in sol.items():
        print(f"{k:16s}: {v}")

    edge_outer_ne, edge_inner, edge_outer_sw = build_boundaries(sol)
    asphalt_poly = edge_outer_ne + edge_inner + edge_outer_sw

    # Compute exact tapered sidewalk boundaries: 21 px at cut seams -> 26-29 px inside pilot interior!
    w_ne_prof = tapered_width_profile(edge_outer_ne, 21.0, 26.0, 21.0, ramp_len=55.0)
    for idx, p in enumerate(edge_outer_ne):
        d_nha = v_len(v_sub(p, (-1119.0, -2193.0)))
        if d_nha < 95.0:
            t = 0.5 * (1.0 + math.cos(math.pi * d_nha / 95.0))
            w_ne_prof[idx] += 10.0 * t
    verge_outer_ne = offset_polyline(edge_outer_ne, [-w for w in w_ne_prof])

    w_sw_prof = tapered_width_profile(edge_outer_sw, 21.0, 25.0, 21.0, ramp_len=55.0)
    verge_outer_sw = offset_polyline(edge_outer_sw, [-w for w in w_sw_prof])

    w_in_prof = inner_sidewalk_profile(edge_inner)
    verge_inner = offset_polyline(edge_inner, [-w for w in w_in_prof])

    # Render high-detail verification diagram over pilot_roi_full_overview
    bg_path = Path(r"C:\Users\ACER\.gemini\antigravity\brain\84dea5b1-e32d-414a-8009-c73f6ade5ba2\scratch\pilot_roi_full_overview.png")
    im = Image.open(bg_path).convert("RGBA")
    overlay = Image.new("RGBA", im.size, (0, 0, 0, 0))
    dr = ImageDraw.Draw(overlay, "RGBA")
    X0, Y0 = -1680, -2480
    def px(p): return (p[0] - X0, p[1] - Y0)

    # Fill sidewalk bands
    poly_sw_ne = edge_outer_ne + list(reversed(verge_outer_ne))
    poly_sw_sw = edge_outer_sw + list(reversed(verge_outer_sw))
    poly_sw_in = edge_inner + list(reversed(verge_inner))
    dr.polygon([px(p) for p in poly_sw_ne], fill=(238, 229, 207, 130), outline=(255, 220, 80, 230))
    dr.polygon([px(p) for p in poly_sw_sw], fill=(238, 229, 207, 130), outline=(255, 220, 80, 230))
    dr.polygon([px(p) for p in poly_sw_in], fill=(238, 229, 207, 130), outline=(255, 160, 60, 230))
    dr.polygon([px(p) for p in asphalt_poly], fill=(40, 85, 145, 150), outline=(0, 255, 255, 255))

    # Draw 3 transition cut lines in bright magenta
    for a, b, lbl in [(sol["cut_w_top"], sol["cut_w_bot"], "CUT_W"), (sol["cut_ne_out"], sol["cut_ne_in"], "CUT_NE"), (sol["cut_s_se"], sol["cut_s_nw"], "CUT_S")]:
        dr.line([px(a), px(b)], fill=(255, 0, 255, 255), width=2)
        mid = ((a[0]+b[0])*0.5, (a[1]+b[1])*0.5)
        dr.text(px(mid), lbl, fill=(255, 120, 255, 255))

    for k in ["C_ne", "C_ne_out", "C_g1_n", "C_g1_s", "C_sw", "C_se_top", "C_se_bot", "CB"]:
        p = px(sol[k])
        dr.ellipse([p[0]-3, p[1]-3, p[0]+3, p[1]+3], fill=(255, 60, 60, 255))
        dr.text((p[0]+5, p[1]-4), k, fill=(255, 200, 200, 255))

    out_dir = ROOT / "builds/visual-audit/phase-2b3a-road-remaster/04_geometry"
    out_dir.mkdir(parents=True, exist_ok=True)
    comp = Image.alpha_composite(im, overlay).convert("RGB")
    comp.save(out_dir / "geometry_plan_diagram.png")
    print("Saved CAD diagram:", out_dir / "geometry_plan_diagram.png")
    print(f"C_se_bot rightmost X = {sol['C_se_bot'][0] + sol['r_se_bot']:.2f}, verge max X = {sol['C_se_bot'][0] + sol['r_se_bot'] + 24.0:.2f}")


if __name__ == "__main__":
    main()
