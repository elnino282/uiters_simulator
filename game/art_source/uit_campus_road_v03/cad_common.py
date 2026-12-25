"""Shared pure-Python CAD geometry and Phase 2B.3A kerb/sidewalk builders for UIT Campus."""
from __future__ import annotations

import math
import sys
from pathlib import Path
from typing import Callable

ROOT = Path(__file__).resolve().parents[3]
PILOT_DIR = ROOT / "game" / "art_source" / "uit_pilot_road_v03"
if str(PILOT_DIR) not in sys.path:
    sys.path.insert(0, str(PILOT_DIR))

import geometry_cad as pilot_cad  # noqa: E402
import build_pilot_road_scene as pilot_build  # noqa: E402

Pt = tuple[float, float]

COL = pilot_build.COL
SUN_DIR = pilot_build.SUN_DIR
STONE_BLOCK_LEN_PX = pilot_build.STONE_BLOCK_LEN_PX

v_sub = pilot_cad.v_sub
v_add = pilot_cad.v_add
v_mul = pilot_cad.v_mul
v_dot = pilot_cad.v_dot
v_norm = pilot_cad.v_norm
v_perp_r = pilot_cad.v_perp_r
v_len = pilot_cad.v_len
arc_pts = pilot_cad.arc_pts
offset_polyline = pilot_cad.offset_polyline
tapered_width_profile = pilot_cad.tapered_width_profile
refine_pts_near = pilot_cad.refine_pts_near
solve_circle_tangent_circle_and_line = pilot_cad.solve_circle_tangent_circle_and_line
solve_tangent_between_two_circles = pilot_cad.solve_tangent_between_two_circles

ensure_ccw = pilot_build.ensure_ccw
poly_area = pilot_build.poly_area
merge_multi_polys = pilot_build.merge_multi_polys
merge_multi_polys_colored = pilot_build.merge_multi_polys_colored
simplify_collinear_pair = pilot_build.simplify_collinear_pair
vertex_normals = pilot_build.vertex_normals
cumulative_dist = pilot_build.cumulative_dist
interpolate_at_s = pilot_build.interpolate_at_s
build_kerb_and_trim_buckets = pilot_build.build_kerb_and_trim_buckets
clean_pts = pilot_build.clean_pts


def dedupe_close(pts: list[Pt], min_dist: float = 0.25) -> list[Pt]:
    out: list[Pt] = []
    for p in pts:
        if not out or v_len(v_sub(p, out[-1])) >= min_dist:
            out.append((float(p[0]), float(p[1])))
    return out


def line_intersection(p1: Pt, u1: Pt, p2: Pt, u2: Pt) -> Pt | None:
    """Intersection of two infinite lines p1 + t*u1 and p2 + s*u2."""
    det = u1[0] * (-u2[1]) - u1[1] * (-u2[0])
    if abs(det) < 1e-9:
        return None
    dx = p2[0] - p1[0]
    dy = p2[1] - p1[1]
    t = (dx * (-u2[1]) - dy * (-u2[0])) / det
    return (p1[0] + t * u1[0], p1[1] + t * u1[1])


def fillet_corner(p_prev: Pt, corner: Pt, p_next: Pt, radius: float, step_deg: float = 3.0) -> list[Pt]:
    """Return points (T1, ...arc..., T2) along a tangent circular fillet of radius `radius` at `corner`."""
    if radius <= 0.5:
        return [corner]
    d1 = v_sub(p_prev, corner)
    d2 = v_sub(p_next, corner)
    L1 = v_len(d1)
    L2 = v_len(d2)
    if L1 < 1e-4 or L2 < 1e-4:
        return [corner]
    u1 = v_mul(d1, 1.0 / L1)  # points backward along incoming ray
    u2 = v_mul(d2, 1.0 / L2)  # points forward along outgoing ray
    dot = max(-0.999999, min(0.999999, v_dot(u1, u2)))
    theta = math.acos(dot)
    if theta < 1e-3 or abs(math.pi - theta) < 1e-3:
        return [corner]
    half_ang = 0.5 * theta
    tangent_dist = radius / math.tan(half_ang)
    max_allow = min(L1, L2) * 0.48
    if tangent_dist > max_allow:
        tangent_dist = max_allow
        radius = tangent_dist * math.tan(half_ang)
    if radius < 0.5:
        return [corner]
    t1 = v_add(corner, v_mul(u1, tangent_dist))
    t2 = v_add(corner, v_mul(u2, tangent_dist))
    # Bisector direction points toward center C
    bis = v_add(u1, u2)
    bl = v_len(bis)
    if bl < 1e-6:
        return [corner]
    bis_u = v_mul(bis, 1.0 / bl)
    center_dist = radius / math.sin(half_ang)
    center = v_add(corner, v_mul(bis_u, center_dist))
    a1 = math.atan2(t1[1] - center[1], t1[0] - center[0])
    a2 = math.atan2(t2[1] - center[1], t2[0] - center[0])
    cross = u1[0] * u2[1] - u1[1] * u2[0]
    # Moving from u1 toward u2 around corner: if cross < 0 (left turn on incoming dir? let's compute shortest arc!)
    da = (a2 - a1 + math.pi) % (2.0 * math.pi) - math.pi
    n_steps = max(2, int(math.ceil(abs(math.degrees(da)) / step_deg)))
    pts = [t1]
    for i in range(1, n_steps):
        f = i / n_steps
        ang = a1 + da * f
        pts.append((center[0] + radius * math.cos(ang), center[1] + radius * math.sin(ang)))
    pts.append(t2)
    return dedupe_close(pts, 0.25)


def fillet_polyline(vertices: list[Pt], radii: list[float], step_deg: float = 3.0) -> list[Pt]:
    """Fillet interior vertices (1..N-2) of an open polyline with per-vertex radii."""
    assert len(vertices) == len(radii)
    n = len(vertices)
    if n <= 2:
        return list(vertices)
    # Pre-check maximum tangent distance per vertex so neighbors don't overlap
    tan_dists = [0.0] * n
    eff_r = [0.0] * n
    for i in range(1, n - 1):
        r = radii[i]
        if r <= 0.5:
            continue
        u1 = v_norm(v_sub(vertices[i - 1], vertices[i]))
        u2 = v_norm(v_sub(vertices[i + 1], vertices[i]))
        dot = max(-0.999999, min(0.999999, v_dot(u1, u2)))
        half_ang = 0.5 * math.acos(dot)
        if abs(half_ang) < 1e-3 or abs(math.pi * 0.5 - half_ang) < 1e-3:
            continue
        tan_dists[i] = r / math.tan(half_ang)
        eff_r[i] = r
    # Scale down overlapping adjacent fillets proportionally on any shared segment
    for i in range(n - 1):
        seg_len = v_len(v_sub(vertices[i + 1], vertices[i]))
        need = tan_dists[i] + tan_dists[i + 1]
        if need > seg_len * 0.96 and need > 1e-6:
            scale = (seg_len * 0.94) / need
            tan_dists[i] *= scale
            eff_r[i] *= scale
            tan_dists[i + 1] *= scale
            eff_r[i + 1] *= scale

    out: list[Pt] = [vertices[0]]
    for i in range(1, n - 1):
        r = eff_r[i]
        if r <= 0.5:
            out.append(vertices[i])
        else:
            arc = fillet_corner(vertices[i - 1], vertices[i], vertices[i + 1], r, step_deg=step_deg)
            out.extend(arc)
    out.append(vertices[-1])
    return dedupe_close(out, 0.25)


def build_grass_border_polys(outer_pts: list[Pt], dir_sign_to_road: float, closed: bool = False) -> list[tuple[list[Pt], tuple[float, float, float, float]]]:
    """Generate clean 1px pixel grass edge bevels matching Phase 2B.3A GrassBorders."""
    pts = list(outer_pts)
    n = vertex_normals(pts, dir_sign_to_road)
    if closed and len(pts) >= 4:
        pad = min(4, len(pts) - 1)
        pts_w = pts[-pad:] + pts + pts[:pad]
        n_w = vertex_normals(pts_w, dir_sign_to_road)
        n = n_w[pad: pad + len(pts)]
    d_out = -1.0  # vertex_normals(..., dir_sign_to_road) points INTO road; -1.0 points into grass
    g_in = [v_add(pts[i], v_mul(n[i], d_out * -0.5)) for i in range(len(pts))]
    g_out = [v_add(pts[i], v_mul(n[i], d_out * 1.4)) for i in range(len(pts))]
    if closed and len(pts) >= 4:
        out: list[tuple[list[Pt], tuple[float, float, float, float]]] = []
        chunk = 20
        m = len(pts)
        for s in range(0, m, chunk):
            e = min(m, s + chunk)
            idxs = list(range(s, e)) + ([0] if e == m else [e])
            pin = [g_in[k] for k in idxs]
            pout = [g_out[k] for k in idxs]
            out.append((pin + list(reversed(pout)), (0.215, 0.355, 0.205, 0.90)))
        return out
    return [(g_in + list(reversed(g_out)), (0.215, 0.355, 0.205, 0.90))]


def build_closed_island_kerb_and_sidewalk(
    edge_pts: list[Pt],
    dir_sign_to_road: float,
    w_prof: list[float],
    mask_skip_trim_fn=None,
) -> tuple[list[list[Pt]], dict[str, list], list[tuple[list[Pt], tuple[float, float, float, float]]]]:
    """Build seamless 360-deg wrapped sidewalk strip chunks, kerb buckets, and grass borders for a closed island ring."""
    m = len(edge_pts)
    assert m >= 4 and len(w_prof) == m
    pad = min(6, m - 1)
    ext_pts = edge_pts[-pad:] + edge_pts + edge_pts[:pad]
    ext_w = w_prof[-pad:] + w_prof + w_prof[:pad]
    n_ext = vertex_normals(ext_pts, dir_sign_to_road)
    outer_ext = [v_add(ext_pts[i], v_mul(n_ext[i], -ext_w[i])) for i in range(len(ext_pts))]
    outer_pts = outer_ext[pad: pad + m]

    sidewalk_polys: list[list[Pt]] = []
    n_chunks = 4
    step = max(3, m // n_chunks)
    cuts = list(range(0, m, step))
    if cuts[-1] != m:
        cuts.append(m)
    if len(cuts) >= 2 and cuts[-1] - cuts[-2] < 3:
        cuts.pop(-2)
    for ci in range(len(cuts) - 1):
        a, b = cuts[ci], cuts[ci + 1]
        idxs = [k % m for k in range(a, b + 1)]
        in_sub = [edge_pts[k] for k in idxs]
        out_sub = [outer_pts[k] for k in idxs]
        sidewalk_polys.append(in_sub + list(reversed(out_sub)))

    wrap_pts = edge_pts + [edge_pts[0]]
    wrap_w = w_prof + [w_prof[0]]
    kb = build_kerb_and_trim_buckets(wrap_pts, wrap_w, dir_sign_to_road, mask_skip_trim_fn=mask_skip_trim_fn)
    gb = build_grass_border_polys(outer_pts, dir_sign_to_road, closed=True)
    return sidewalk_polys, kb, gb


def untangle_offset_polyline(pts: list[Pt], lookahead: int = 50) -> list[Pt]:
    """Resolve local concave offset bowties (r < w) by collapsing crossed spans to exact crossing points, preserving len(pts)."""
    out = [tuple(p) for p in pts]
    n = len(out)
    if n < 4:
        return out

    def seg_int(a: Pt, b: Pt, c: Pt, d: Pt) -> Pt | None:
        da = (b[0] - a[0], b[1] - a[1])
        dc = (d[0] - c[0], d[1] - c[1])
        denom = da[0] * dc[1] - da[1] * dc[0]
        if abs(denom) < 1e-8:
            return None
        ac = (c[0] - a[0], c[1] - a[1])
        t = (ac[0] * dc[1] - ac[1] * dc[0]) / denom
        u = (ac[0] * da[1] - ac[1] * da[0]) / denom
        if 0.0005 < t < 0.9995 and 0.0005 < u < 0.9995:
            return (a[0] + t * da[0], a[1] + t * da[1])
        return None

    for _pass in range(25):
        fixed = False
        for i in range(n - 3):
            a, b = out[i], out[i + 1]
            j_max = min(n - 1, i + 2 + lookahead)
            for j in range(j_max - 1, i + 1, -1):
                c, d = out[j], out[j + 1]
                xpt = seg_int(a, b, c, d)
                if xpt is not None:
                    # Distribute collapsed indices monotonically along a -> xpt -> d so index count stays exact!
                    cnt = j - i
                    half_c = cnt // 2
                    for k in range(1, cnt + 1):
                        if k <= half_c:
                            f = k / max(1, half_c + 1)
                            out[i + k] = (a[0] + (xpt[0] - a[0]) * f, a[1] + (xpt[1] - a[1]) * f)
                        elif k == half_c + 1:
                            out[i + k] = xpt
                        else:
                            m = k - (half_c + 1)
                            m_tot = cnt - (half_c + 1) + 1
                            f = m / max(1, m_tot)
                            out[i + k] = (xpt[0] + (d[0] - xpt[0]) * f, xpt[1] + (d[1] - xpt[1]) * f)
                    fixed = True
                    break
            if fixed:
                break
        if not fixed:
            break
    return out


def build_open_sidewalk_and_kerb(
    edge_pts: list[Pt],
    dir_sign_to_road: float,
    w_prof: list[float],
    mask_skip_trim_fn=None,
    omit_sidewalk: bool = False,
) -> tuple[list[list[Pt]], dict[str, list], list[tuple[list[Pt], tuple[float, float, float, float]]]]:
    """Build open continuous sidewalk strip, kerb buckets, and outer grass border."""
    signed_w = [-w * dir_sign_to_road for w in w_prof]
    outer_pts = untangle_offset_polyline(offset_polyline(edge_pts, signed_w, max_miter_ratio=1.35))
    in_s, out_s = simplify_collinear_pair(edge_pts, outer_pts)
    sw_polys: list[list[Pt]] = [] if omit_sidewalk else [in_s + list(reversed(out_s))]
    kb = build_kerb_and_trim_buckets(edge_pts, w_prof, dir_sign_to_road, mask_skip_trim_fn=mask_skip_trim_fn)
    gb = [] if omit_sidewalk else build_grass_border_polys(outer_pts, dir_sign_to_road, closed=False)
    return sw_polys, kb, gb


def point_in_poly(pt: Pt, poly: list[Pt]) -> bool:
    x, y = pt
    inside = False
    n = len(poly)
    for i in range(n):
        x1, y1 = poly[i]
        x2, y2 = poly[(i + 1) % n]
        if (y1 > y) != (y2 > y):
            x_int = (x2 - x1) * (y - y1) / (y2 - y1) + x1
            if x < x_int:
                inside = not inside
    return inside


def signed_area(poly: list[Pt]) -> float:
    return poly_area(poly)


def validate_simple_poly(poly: list[Pt], label: str = "poly") -> list[str]:
    """Quick self-intersection check on a simple polygon, ignoring collinear floating-point jitter."""
    errs: list[str] = []
    n = len(poly)
    if n < 3:
        return [f"{label}: <3 verts"]

    def cross(a: Pt, b: Pt, c: Pt) -> float:
        return (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])

    def proper_seg_int(a: Pt, b: Pt, c: Pt, d: Pt) -> bool:
        if max(a[0], b[0]) < min(c[0], d[0]) - 1e-4 or max(c[0], d[0]) < min(a[0], b[0]) - 1e-4:
            return False
        if max(a[1], b[1]) < min(c[1], d[1]) - 1e-4 or max(c[1], d[1]) < min(a[1], b[1]) - 1e-4:
            return False
        # Require non-trivial transverse offset (>1e-3) on both sides to reject collinear float noise
        c1 = cross(c, d, a)
        c2 = cross(c, d, b)
        c3 = cross(a, b, c)
        c4 = cross(a, b, d)
        lab = max(1e-6, math.hypot(b[0] - a[0], b[1] - a[1]))
        lcd = max(1e-6, math.hypot(d[0] - c[0], d[1] - c[1]))
        eps_ab = 1e-3 * lab
        eps_cd = 1e-3 * lcd
        return ((c1 > eps_cd and c2 < -eps_cd) or (c1 < -eps_cd and c2 > eps_cd)) and (
            (c3 > eps_ab and c4 < -eps_ab) or (c3 < -eps_ab and c4 > eps_ab)
        )

    for i in range(n):
        a, b = poly[i], poly[(i + 1) % n]
        for j in range(i + 2, n):
            if i == 0 and j == n - 1:
                continue
            c, d = poly[j], poly[(j + 1) % n]
            if proper_seg_int(a, b, c, d):
                errs.append(f"{label}: self-intersect e[{i}]x[{j}] near {a} vs {c}")
                if len(errs) >= 5:
                    return errs
    return errs
