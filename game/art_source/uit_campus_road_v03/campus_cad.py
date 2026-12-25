"""Full-campus parametric CAD geometry for University Pixel Life (Phase 2B.3B).

Extends the approved Phase 2B.3A Revision Pilot route (`uit_pilot_road_v03`) cleanly
across all 14 UIT campus zones using four spatial sector subtrees:
  1. SectorSouthGateA
  2. SectorWestParkingSports
  3. SectorNorthToaCD
  4. SectorEastToaEAxis

All coordinates are exact world-space pixel coordinates (0,0 origin) with bit-identical
joins across Pilot ports and cross-sector cuts.
"""
from __future__ import annotations

import re
import math

from cad_common import (
    Pt,
    ROOT,
    v_sub,
    v_add,
    v_mul,
    v_norm,
    v_len,
    v_dot,
    dedupe_close,
    line_intersection,
    fillet_polyline,
    pilot_cad,
    tapered_width_profile,
    refine_pts_near,
    point_in_poly,
    validate_simple_poly,
    ensure_ccw,
)

def _ground_polygons():
    """Recover each named outline from the batched Polygon2D runs in draw order."""
    scene = (ROOT / "game/scenes/campus/CampusGroundV02.tscn").read_text(encoding="utf-8")
    grass_id = re.search(r'uit_grass_v02.png" id="([^"]+)"', scene)[1]
    for block in scene.split("\n[node ")[1:]:
        node = re.match(r'name="([^"]+)" type="Polygon2D" parent="(Pavement|Lawn)"', block)
        if not node or "visible = false" in block:
            continue
        coords = re.search(r"^polygon = PackedVector2Array\((.*)\)", block, re.M)[1]
        values = [float(x) for x in coords.split(",")]
        vertices = list(zip(values[::2], values[1::2]))
        names = re.findall(r'"([^"]+)"', re.search(r"^metadata/pieces = (.+)", block, re.M)[1])
        outlines = re.findall(r"PackedInt32Array\(([^)]+)\)", block)
        if not names or len(names) != len(outlines):
            raise ValueError(f"Invalid outline metadata for {node[2]}/{node[1]}")
        grass = f'ExtResource("{grass_id}")' in block
        for name, indices in zip(names, outlines):
            pts = [vertices[int(i)] for i in indices.split(",")]
            xs, ys = zip(*pts)
            yield node[2], name, pts, (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2, grass


def project_pt_on_line(p: Pt, a: Pt, b: Pt) -> Pt:
    ab = v_sub(b, a)
    l2 = ab[0] * ab[0] + ab[1] * ab[1]
    if l2 < 1e-9:
        return a
    t = v_dot(v_sub(p, a), ab) / l2
    return v_add(a, v_mul(ab, t))


def _load_pilot_ports() -> dict[str, Pt]:
    sol = pilot_cad.solve_pilot_geometry()
    b0, b1, b2 = pilot_cad.build_boundaries(sol)
    return {
        "G1_OUT": tuple(b0[0]),     # (-1395.0, -1829.62)
        "G1_IN": tuple(b2[-1]),     # (-1388.75, -1777.29)
        "NE_OUT": tuple(b0[-1]),    # (-625.93, -2210.70)
        "NE_IN": tuple(b1[0]),      # (-662.96, -2171.98)
        "CD_SE": tuple(b1[-1]),     # (-878.67, -1192.51)
        "CD_NW": tuple(b2[0]),      # (-973.19, -1282.69)
    }


def _compute_seams(ports: dict[str, Pt]) -> dict[str, Pt]:
    # 1. CUT_TOA_C_NE across Toa C NE diagonal road before East Curve
    p_tc_out_a = (184.0, -1976.0)
    p_tc_out_b = (613.0, -1566.5)
    p_tc_in_a = (-222.5, -2290.0)
    p_tc_in_b = (593.5, -1507.5)
    cut_tc_out = project_pt_on_line((455.0, -1718.0), p_tc_out_a, p_tc_out_b)
    u_tc = v_norm(v_sub(p_tc_out_b, p_tc_out_a))
    u_perp = (-u_tc[1], u_tc[0])
    cut_tc_in = line_intersection(cut_tc_out, u_perp, p_tc_in_a, v_sub(p_tc_in_b, p_tc_in_a))
    assert cut_tc_in is not None

    # 2. CUT_MAIN_N across Main Ave at y = -695.0
    y_main_seam = -695.0
    cut_main_e = line_intersection((0.0, y_main_seam), (1.0, 0.0), (50.5, -706.5), v_sub((67.0, -18.0), (50.5, -706.5)))
    cut_main_w = line_intersection((0.0, y_main_seam), (1.0, 0.0), (-78.0, -177.5), v_sub((-94.5, -798.0), (-78.0, -177.5)))
    assert cut_main_e is not None and cut_main_w is not None

    # 3. CUT_DIAG_SW across SW Diagonal Ave (keeps all SW Ave + Gate A in SectorSouthGateA)
    # Line perpendicular to +133.65 deg axis uses direction (+1.0, +1.0) through (-1400, -655)
    cd_se_a = ports["CD_SE"]
    cd_se_b = (-1886.0, -137.0)
    cd_nw_a = (-1269.5, -861.0)
    cd_nw_b = (-1949.5, -148.5)
    cut_diag_e = line_intersection((-1400.0, -655.0), (1.0, 1.0), cd_se_a, v_sub(cd_se_b, cd_se_a))
    cut_diag_w = line_intersection((-1400.0, -655.0), (1.0, 1.0), cd_nw_a, v_sub(cd_nw_b, cd_nw_a))
    assert cut_diag_e is not None and cut_diag_w is not None

    # 4. CUT_PARK_NORTH_HALL across Parking North channel at x = -1982.0
    x_park = -1982.0
    cut_pk_n = line_intersection((x_park, 0.0), (0.0, 1.0), (-1965.5, -137.0), v_sub((-2087.0, -130.5), (-1965.5, -137.0)))
    cut_pk_s = line_intersection((x_park, 0.0), (0.0, 1.0), (-1952.0, -83.0), v_sub((-2086.0, -80.0), (-1952.0, -83.0)))
    assert cut_pk_n is not None and cut_pk_s is not None

    return {
        "CUT_TC_OUT": cut_tc_out,
        "CUT_TC_IN": cut_tc_in,
        "CUT_MAIN_E": cut_main_e,
        "CUT_MAIN_W": cut_main_w,
        "CUT_DIAG_E": cut_diag_e,
        "CUT_DIAG_W": cut_diag_w,
        "CUT_PK_N": cut_pk_n,
        "CUT_PK_S": cut_pk_s,
    }


def _widen_profile(edge_pts: list[Pt], base_w: float, bays: list[tuple[Pt, float, float, float]]) -> list[float]:
    """Build smooth cosine-tapered sidewalk width profile; bays = [(center_pt, extra_w, half_span, flat_half)]."""
    prof = [base_w] * len(edge_pts)
    if not bays:
        return prof
    cum = [0.0]
    for i in range(1, len(edge_pts)):
        cum.append(cum[-1] + v_len(v_sub(edge_pts[i], edge_pts[i - 1])))
    for cpt, extra_w, half_span, flat_half in bays:
        # Closest vertex index & arc coordinate
        best_i = min(range(len(edge_pts)), key=lambda k: v_len(v_sub(edge_pts[k], cpt)))
        if v_len(v_sub(edge_pts[best_i], cpt)) > 75.0:
            continue
        sc = cum[best_i]
        for k, s in enumerate(cum):
            ds = abs(s - sc)
            if ds >= half_span:
                continue
            if ds <= flat_half:
                w_add = extra_w
            else:
                t = (ds - flat_half) / max(1e-6, half_span - flat_half)
                w_add = extra_w * 0.5 * (1.0 + math.cos(math.pi * t))
            prof[k] = max(prof[k], base_w + w_add)
    return prof


def _match_port_width(edge_pts: list[Pt], w_prof: list[float], start_w: float | None = None, end_w: float | None = None, ramp_len: float = 42.0) -> list[float]:
    """Smoothly taper sidewalk width at open ribbon endpoints to match Pilot port widths within 0.01 px."""
    out = list(w_prof)
    n = len(edge_pts)
    if n < 2:
        return out
    cum = [0.0]
    for i in range(1, n):
        cum.append(cum[-1] + v_len(v_sub(edge_pts[i], edge_pts[i - 1])))
    total = cum[-1]
    if start_w is not None:
        w0 = start_w
        for i in range(n):
            s = cum[i]
            if s >= ramp_len:
                break
            t = 0.5 * (1.0 - math.cos(math.pi * s / ramp_len))
            out[i] = w0 * (1.0 - t) + out[i] * t
    if end_w is not None:
        w1 = end_w
        for i in range(n - 1, -1, -1):
            s = total - cum[i]
            if s >= ramp_len:
                break
            t = 0.5 * (1.0 - math.cos(math.pi * s / ramp_len))
            out[i] = w1 * (1.0 - t) + out[i] * t
    return out


def _verify_sector_orientations(sectors: dict) -> None:
    """Self-verify every open/closed ribbon's d_sign_to_road matches its sector's asphalt side."""
    from cad_common import v_perp_r
    for sec_name, sec in sectors.items():
        asphs = sec["asphalts"]
        for ei, (edge_pts, d_sign, _w_prof, _is_closed, _mask_fn) in enumerate(sec["ribbons"]):
            seg_cnt = len(edge_pts) - 1
            sids = sorted(set(min(seg_cnt - 1, max(0, int(f * seg_cnt))) for f in (0.15, 0.35, 0.5, 0.65, 0.85)))
            vp = vn = 0
            for s in sids:
                a, b = edge_pts[s], edge_pts[s + 1]
                if v_len(v_sub(b, a)) < 1e-4:
                    continue
                mid = (0.5 * (a[0] + b[0]), 0.5 * (a[1] + b[1]))
                pr = v_perp_r(v_norm(v_sub(b, a)))
                if any(point_in_poly(v_add(mid, v_mul(pr, 8.0)), ap) for ap in asphs):
                    vp += 1
                if any(point_in_poly(v_add(mid, v_mul(pr, -8.0)), ap) for ap in asphs):
                    vn += 1
            expected = +1.0 if vp >= vn else -1.0
            if expected != d_sign:
                raise AssertionError(f"{sec_name} ribbon[{ei}] d_sign={d_sign:+.1f} disagrees with asphalt (+1:{vp}, -1:{vn})")


def build_all_sector_geometries() -> dict:
    """Build CAD road boundaries, sidewalks, kerb chains, and upgraded courtyard plazas for all 4 sectors."""
    ports = _load_pilot_ports()
    seams = _compute_seams(ports)

    # =========================================================================
    # SECTOR 1: SectorNorthToaCD (Zones 08, 09, 11 + Toa C Front road)
    # =========================================================================
    # Outer boundary: NE_OUT -> Cafe Voi corner -> Gate B Spur -> Football West -> East Sports Spur -> CUT_TC_OUT
    n_cafe_corner = line_intersection(
        pilot_cad.NE_OUT_A, v_sub(pilot_cad.NE_OUT_B, pilot_cad.NE_OUT_A),
        (-573.5, -2161.0), v_sub((-160.0, -2594.5), (-573.5, -2161.0)),
    ) or (-573.5, -2161.0)
    n_gateb_turn = line_intersection(
        (-121.0, -2557.5), v_sub((-223.5, -2450.0), (-121.0, -2557.5)),
        (-185.5, -2328.5), v_sub((152.5, -2006.0), (-185.5, -2328.5)),
    ) or (-239.0, -2380.0)
    north_outer_raw = [
        ports["NE_OUT"],
        n_cafe_corner,
        (-72.0, -2687.0),
        (-78.0, -2761.0),
        (14.0, -2761.0),
        (5.0, -2690.0),
        n_gateb_turn,
        (152.5, -2006.0),
        (329.0, -2191.5),
        (360.5, -2161.5),
        (184.0, -1976.0),
        seams["CUT_TC_OUT"],
    ]
    north_outer_r = [0.0, 26.0, 48.0, 0.0, 0.0, 64.0, 74.0, 28.0, 20.0, 20.0, 28.0, 0.0]
    north_outer_edge = fillet_polyline(north_outer_raw, north_outer_r, step_deg=3.0)
    # Bays for Lamp_street_lamp_01 (-573,-2180), Lamp_street_lamp_17 (-107,-2536), Football Sign (-38,-2225)
    north_outer_w = _widen_profile(north_outer_edge, 24.5, [
        ((-573.0, -2180.0), 10.0, 52.0, 18.0),
        ((-107.0, -2536.0), 8.0, 56.0, 20.0),
        ((237.0, -1982.0), 5.0, 44.0, 14.0),
    ])
    north_outer_w = _match_port_width(north_outer_edge, north_outer_w, start_w=21.0, ramp_len=44.0)

    # Inner boundary (reversed in CCW SectorNorth polygon, so define forward from CUT_TC_IN -> Toa C NW Y-fork -> NE_IN)
    cafe_in_sw = line_intersection(
        pilot_cad.NE_IN_A, v_sub(pilot_cad.NE_IN_B, pilot_cad.NE_IN_A),
        (-572.0, -2085.0), v_sub((-303.0, -2366.5), (-572.0, -2085.0)),
    ) or (-572.0, -2085.0)
    north_inner_fwd_raw = [
        seams["CUT_TC_IN"],
        (-222.5, -2290.0),
        (-266.0, -2370.0),
        (-303.0, -2366.5),
        cafe_in_sw,
        ports["NE_IN"],
    ]
    north_inner_fwd_r = [0.0, 38.0, 18.0, 14.0, 26.0, 0.0]
    north_inner_fwd = fillet_polyline(north_inner_fwd_raw, north_inner_fwd_r, step_deg=3.0)
    north_inner_fwd = refine_pts_near(north_inner_fwd, [(-280.0, -2350.0)], 110.0, max_seg=6.0)
    # Walking CUT_TC_IN -> Toa C NW -> NE_IN, road asphalt is on the RIGHT (+v_perp_r), so dir_sign_to_road = +1.0!
    north_inner_w = _widen_profile(north_inner_fwd, 24.5, [
        ((-465.0, -2324.0), 5.0, 44.0, 14.0),
    ])
    north_inner_w = _match_port_width(north_inner_fwd, north_inner_w, end_w=21.0, ramp_len=44.0)
    north_asphalt = ensure_ccw(north_outer_edge + north_inner_fwd)

    # =========================================================================
    # SECTOR 2: SectorEastToaEAxis (Zones 04, 06-east, 07, 14-east)
    # =========================================================================
    # Part A: CUT_TC_OUT -> East Curve Outer -> Main Ave E down to CUT_MAIN_E
    east_turn_corner = line_intersection(
        (184.0, -1976.0), v_sub((613.0, -1566.5), (184.0, -1976.0)),
        (629.0, -1333.5), v_sub((64.5, -742.5), (629.0, -1333.5)),
    ) or (734.0, -1443.0)
    main_east_bend = line_intersection(
        (629.0, -1333.5), v_sub((64.5, -742.5), (629.0, -1333.5)),
        (50.5, -706.5), v_sub((67.0, -18.0), (50.5, -706.5)),
    ) or (50.0, -727.0)
    east_outer_raw = [
        seams["CUT_TC_OUT"],
        east_turn_corner,
        main_east_bend,
        seams["CUT_MAIN_E"],
    ]
    east_outer_edge = fillet_polyline(east_outer_raw, [0.0, 152.0, 56.0, 0.0], step_deg=2.5)
    east_outer_w = _widen_profile(east_outer_edge, 24.5, [])

    # Inner East boundary (from CUT_MAIN_W -> Tòa E South -> Spur -> Inner East Curve -> CUT_TC_IN)
    sanco_e_bend = line_intersection(
        (-78.0, -177.5), v_sub((-94.5, -798.0), (-78.0, -177.5)),
        (-94.5, -798.0), v_sub((25.5, -801.0), (-94.5, -798.0)),
    ) or (-94.5, -798.0)
    toa_e_s_bend = line_intersection(
        (-94.5, -798.0), v_sub((25.5, -801.0), (-94.5, -798.0)),
        (61.0, -816.5), v_sub((241.0, -1005.0), (61.0, -816.5)),
    ) or (46.0, -801.5)
    east_curve_in_corner = line_intersection(
        (278.0, -1044.0), v_sub((595.5, -1376.5), (278.0, -1044.0)),
        (-222.5, -2290.0), v_sub((593.5, -1507.5), (-222.5, -2290.0)),
    ) or (668.0, -1440.0)
    east_inner_fwd_raw = [
        seams["CUT_MAIN_W"],
        sanco_e_bend,
        toa_e_s_bend,
        (241.0, -1005.0),
        (278.0, -1044.0),
        east_curve_in_corner,
        seams["CUT_TC_IN"],
    ]
    east_inner_fwd_r = [0.0, 28.0, 34.0, 0.0, 0.0, 96.0, 0.0]
    east_inner_edge = fillet_polyline(east_inner_fwd_raw, east_inner_fwd_r, step_deg=2.5)
    # Lamp_street_lamp_07 sits at (223, -1003) -> widen sidewalk bay smoothly to ~30px!
    east_inner_w = _widen_profile(east_inner_edge, 24.5, [
        ((223.0, -1003.0), 10.0, 48.0, 16.0),
        ((521.0, -1691.0), 6.0, 44.0, 14.0),
    ])
    # In polygon east_outer_edge (ends CUT_MAIN_E) + east_inner_edge (CUT_MAIN_W -> CUT_TC_IN): closes cleanly!
    east_asphalt_main = ensure_ccw(east_outer_edge + east_inner_edge)

    # Part B inside SectorEastToaEAxis: NE half of Diagonal Ave from Pilot Port 3 (CD_SE/CD_NW) -> CUT_DIAG_SW
    diag_ne_se_edge = [ports["CD_SE"], seams["CUT_DIAG_E"]]  # dir_sign_to_road = +1.0 (road on right -> NW)
    diag_ne_nw_edge = fillet_polyline([
        ports["CD_NW"],
        (-1199.0, -1046.0),
        (-1219.0, -1010.5),
        (-1249.5, -896.5),
        (-1269.5, -861.0),
        seams["CUT_DIAG_W"],
    ], [0.0, 28.0, 32.0, 40.0, 28.0, 0.0], step_deg=3.0)
    # Note: moving NW->SW along diag_ne_nw_edge, road is on LEFT (-1.0)!
    diag_ne_se_w = _match_port_width(diag_ne_se_edge, _widen_profile(diag_ne_se_edge, 24.5, []), start_w=21.0, ramp_len=44.0)
    diag_ne_nw_w = _match_port_width(diag_ne_nw_edge, _widen_profile(diag_ne_nw_edge, 24.5, [
        ((-1382.0, -618.0), 4.0, 44.0, 12.0),
    ]), start_w=29.0, ramp_len=44.0)
    diag_ne_asphalt = ensure_ccw(diag_ne_se_edge + list(reversed(diag_ne_nw_edge)))

    # =========================================================================
    # SECTOR 3: SectorSouthGateA (Zones 01, 02, 03, 13, 14-sw)
    # =========================================================================
    # Right + Gate A + South side boundary: CUT_MAIN_E -> Gate A East -> Gate A Opening -> Gate A West -> South Ave -> Hall East -> Hall N -> CUT_PK_S
    south_outer_raw = [
        seams["CUT_MAIN_E"],
        (62.0, -220.0),
        (62.0, 2.0),
        (-83.5, 2.0),
        (-74.0, -33.5),
        (-77.5, -74.0),
        (-245.0, -70.5),
        (-365.0, 47.0),
        (-399.5, 63.5),
        (-1946.0, 96.0),
        (-1950.0, -82.5),
        seams["CUT_PK_S"],
    ]
    # Note: DO NOT fillet (62.0, 2.0) or (-83.5, 2.0) — crisp gate threshold under GateStreet!
    south_outer_r = [0.0, 48.0, 0.0, 0.0, 18.0, 18.0, 32.0, 32.0, 26.0, 10.0, 6.0, 0.0]
    south_outer_edge = fillet_polyline(south_outer_raw, south_outer_r, step_deg=3.0)
    south_outer_w = _widen_profile(south_outer_edge, 24.5, [
        ((87.0, -101.0), 8.0, 50.0, 18.0),
        ((-200.0, -48.0), 6.0, 44.0, 14.0),
    ])

    # Inner South-Central island edge: CUT_MAIN_W -> Main Ave West Corner -> Island South -> Diagonal SW bend -> CUT_DIAG_E
    sw_apex_corner = line_intersection(
        (-78.0, -177.5), v_sub((-1886.0, -137.0), (-78.0, -177.5)),
        seams["CUT_DIAG_E"], v_sub((-1886.0, -137.0), seams["CUT_DIAG_E"]),
    ) or (-1886.0, -137.0)
    south_inner_mid_raw = [
        seams["CUT_MAIN_W"],
        (-78.0, -177.5),
        sw_apex_corner,
        seams["CUT_DIAG_E"],
    ]
    south_inner_mid_edge = fillet_polyline(south_inner_mid_raw, [0.0, 32.0, 14.0, 0.0], step_deg=3.0)
    south_inner_mid_w = _widen_profile(south_inner_mid_edge, 24.5, [
        ((-118.0, -198.0), 12.0, 52.0, 18.0),
        ((-1844.0, -152.0), 8.0, 50.0, 18.0),
        ((-571.0, -191.0), 5.0, 40.0, 12.0),
    ])

    # SW Diagonal NW-Parking corner edge: CUT_DIAG_W -> (-1949.5,-148.5) -> CUT_PK_N
    south_nw_bend_edge = fillet_polyline([
        seams["CUT_DIAG_W"],
        (-1949.5, -148.5),
        seams["CUT_PK_N"],
    ], [0.0, 28.0, 0.0], step_deg=3.0)
    south_nw_bend_w = _widen_profile(south_nw_bend_edge, 24.5, [
        ((-1844.0, -152.0), 6.0, 45.0, 15.0),
    ])

    # SectorSouth Asphalt closes smoothly along: south_outer_edge -> CUT_PK_N -> reversed(south_nw_bend_edge) -> CUT_DIAG_E -> reversed(south_inner_mid_edge) -> CUT_MAIN_E
    south_asphalt = ensure_ccw(
        south_outer_edge
        + list(reversed(south_nw_bend_edge))
        + list(reversed(south_inner_mid_edge))
    )

    # =========================================================================
    # SECTOR 4: SectorWestParkingSports (Zones 10, 12 + G1 West Connector)
    # =========================================================================
    # West outer chain: CUT_PK_S -> Parking Hall N -> GateStreet SW -> West Spine -> NW Curve -> NW Sports Spur -> G1_OUT
    nw_sports_in_corner = line_intersection(
        pilot_cad.G1_TOP_A, v_sub(ports["G1_OUT"], pilot_cad.G1_TOP_A),
        (-1713.0, -1804.5), v_sub((-2102.0, -2172.5), (-1713.0, -1804.5)),
    ) or (-1713.0, -1804.5)
    nw_sports_out_corner = line_intersection(
        (-2067.5, -1751.0), v_sub((-1818.0, -1780.0), (-2067.5, -1751.0)),
        (-1807.0, -1816.5), v_sub((-2139.0, -2133.5), (-1807.0, -1816.5)),
    ) or (-1804.0, -1801.0)
    west_nw_corner = line_intersection(
        (-2135.0, 301.5), v_sub((-2178.5, -1643.5), (-2135.0, 301.5)),
        (-2067.5, -1751.0), v_sub((-1818.0, -1780.0), (-2067.5, -1751.0)),
    ) or (-2181.0, -1738.0)

    west_outer_raw = [
        seams["CUT_PK_S"],
        (-2088.0, -78.0),
        (-2079.0, 295.0),
        (-2135.0, 301.5),
        west_nw_corner,
        nw_sports_out_corner,
        (-2139.0, -2133.5),
        (-2102.0, -2172.5),
        nw_sports_in_corner,
        ports["G1_OUT"],
    ]
    # Keep the bend radius above the 24.5 px offset so the two sidewalk edges stay paired.
    west_outer_r = [0.0, 30.0, 0.0, 0.0, 108.0, 32.0, 12.0, 12.0, 32.0, 0.0]
    west_outer_edge = fillet_polyline(west_outer_raw, west_outer_r, step_deg=3.0)
    hall_bend = (-2087.0, -37.0)
    west_outer_edge = refine_pts_near(west_outer_edge, [hall_bend], 50.0, max_seg=6.0)
    west_outer_w = _widen_profile(west_outer_edge, 24.5, [
        (hall_bend, 1.5, 50.0, 16.0),
        ((-1908.0, -1886.0), 8.0, 46.0, 18.0),
        ((-2051.0, -2163.0), 5.0, 40.0, 14.0),
        ((-2166.0, -217.0), 6.0, 44.0, 16.0),
        ((-2193.0, -1366.0), 6.0, 44.0, 16.0),
    ])
    west_outer_w = _match_port_width(west_outer_edge, west_outer_w, end_w=28.0, ramp_len=44.0)

    # Inner Parking West boundary: G1_IN -> NW Inner Curve -> West Parking Triangle East (frames ALL TriangleCourt bikes!) -> CUT_PK_N
    west_in_nw_corner = line_intersection(
        pilot_cad.G1_BOT_B, v_sub(pilot_cad.G1_BOT_A, pilot_cad.G1_BOT_B),
        (-2126.0, -1650.5), v_sub((-2113.5, -1117.5), (-2126.0, -1650.5)),
    ) or (-2127.0, -1689.0)
    # Use actual outer edge of ParkingGround/TriangleAsphalt: (-2113.5,-1117.5) -> (-2010,-1110) -> (-1848,-799) -> (-2097,-403) -> (-2092,-167) -> (-2087,-130.5)
    west_inner_raw = [
        ports["G1_IN"],
        west_in_nw_corner,
        (-2113.5, -1117.5),
        (-2010.0, -1110.0),
        (-1848.0, -799.0),
        (-2097.0, -403.0),
        (-2090.0, -131.5),
        seams["CUT_PK_N"],
    ]
    west_inner_r = [0.0, 56.0, 26.0, 28.0, 32.0, 34.0, 26.0, 0.0]
    west_inner_edge = fillet_polyline(west_inner_raw, west_inner_r, step_deg=3.0)
    west_inner_w = _widen_profile(west_inner_edge, 24.0, [
        ((-1920.0, -950.0), 12.0, 190.0, 140.0),
        ((-1920.0, -650.0), 12.0, 230.0, 170.0),
        ((-1548.0, -1758.0), 14.0, 54.0, 20.0),
    ])
    west_inner_w = _match_port_width(west_inner_edge, west_inner_w, start_w=26.5, ramp_len=44.0)
    west_asphalt = ensure_ccw(west_outer_edge + west_inner_edge)

    # =========================================================================
    # COURTYARD & INTERIOR PLAZAS (v03 upgrades extracted cleanly by sector)
    # =========================================================================
    # Verify non-overlapping, valid simple polygons for every asphalt corridor
    for nm, poly in [
        ("SectorNorthToaCD.Asphalt", north_asphalt),
        ("SectorEastToaEAxis.AsphaltMain", east_asphalt_main),
        ("SectorEastToaEAxis.AsphaltDiag", diag_ne_asphalt),
        ("SectorSouthGateA.Asphalt", south_asphalt),
        ("SectorWestParkingSports.Asphalt", west_asphalt),
    ]:
        errs = validate_simple_poly(poly, nm)
        if errs:
            raise ValueError(f"CAD geometry invalid {nm}: {errs}")

    # Load clean interior courtyard/plaza polygons + planter lawn holes from inventory
    plazas_by_sector, lawns_by_sector = _extract_sector_plazas_and_lawns()

    # Gate B joins the external lane. At the sports spur both sidewalks end
    # at the tangencies so there is no paved loop across the grass between courts.
    # The lane continues through the barrier, but the curb ends where the
    # two footpaths meet the existing checkpoint plaza and guard kiosks.
    gate_left = next(i for i, (_, y) in enumerate(north_outer_edge) if y <= -2690)
    gate_right = max(i for i, (_, y) in enumerate(north_outer_edge) if y <= -2685)
    cap = [i for i, (x, y) in enumerate(north_outer_edge) if x > 300 and y < -2100]
    north_runs = [slice(None, gate_left + 1), slice(gate_right, min(cap) + 1), slice(max(cap), None)]
    sports_end = slice(min(cap), max(cap) + 1)
    # The two Gate A sidewalks stop at opposite jambs. The driveway
    # between them belongs to the street, not to a pedestrian ribbon.
    gate_a = south_outer_edge.index((-83.5, 2.0))
    sectors = {
        "SectorNorthToaCD": {
            "asphalts": [north_asphalt],
            # Wrap the stone edge around the blind end, leaving the turf between the courts intact.
            "kerb_only": [(north_outer_edge[sports_end], 1.0, north_outer_w[sports_end])],
            "ribbons": [
                *((north_outer_edge[run], 1.0, north_outer_w[run], False, _north_outer_mask)
                  for run in north_runs),
                (north_inner_fwd, 1.0, north_inner_w, False, _north_inner_mask),
            ],
            "plazas": plazas_by_sector["SectorNorthToaCD"],
            "courtyard_lawns": lawns_by_sector["SectorNorthToaCD"],
        },
        "SectorEastToaEAxis": {
            "asphalts": [east_asphalt_main, diag_ne_asphalt],
            "ribbons": [
                (east_outer_edge, 1.0, east_outer_w, False, _east_outer_mask),
                (east_inner_edge, 1.0, east_inner_w, False, _east_inner_mask),
                (diag_ne_se_edge, 1.0, diag_ne_se_w, False, _diag_se_mask),
                (diag_ne_nw_edge, -1.0, diag_ne_nw_w, False, _diag_nw_mask),
            ],
            "plazas": plazas_by_sector["SectorEastToaEAxis"],
            "courtyard_lawns": lawns_by_sector["SectorEastToaEAxis"],
        },
        "SectorSouthGateA": {
            "asphalts": [south_asphalt],
            "ribbons": [
                (south_outer_edge[:gate_a], 1.0, south_outer_w[:gate_a], False, _south_outer_mask),
                (south_outer_edge[gate_a:], 1.0, south_outer_w[gate_a:], False, _south_outer_mask),
                (south_inner_mid_edge, -1.0, south_inner_mid_w, False, _south_inner_mid_mask),
                (south_nw_bend_edge, -1.0, south_nw_bend_w, False, _south_nw_bend_mask),
            ],
            "plazas": plazas_by_sector["SectorSouthGateA"],
            "courtyard_lawns": lawns_by_sector["SectorSouthGateA"],
        },
        "SectorWestParkingSports": {
            "asphalts": [west_asphalt],
            "ribbons": [
                (west_outer_edge, 1.0, west_outer_w, False, _west_outer_mask),
                (west_inner_edge, 1.0, west_inner_w, False, _west_inner_mask),
            ],
            "plazas": plazas_by_sector["SectorWestParkingSports"],
            "courtyard_lawns": lawns_by_sector["SectorWestParkingSports"],
        },
    }
    _verify_sector_orientations(sectors)
    return {
        "ports": ports,
        "seams": seams,
        "sectors": sectors,
    }


# ---------------------------------------------------------------------------
# Kerb suppression masks (prevent kerbs across road seams, Parking sheds/pads,
# GateStreet mouths, and WestBank wall). Note: returns True to SKIP kerb/trim!
# ---------------------------------------------------------------------------
def _north_outer_mask(pt: Pt) -> bool:
    return False


def _north_inner_mask(pt: Pt) -> bool:
    return False


def _east_outer_mask(pt: Pt) -> bool:
    return False


def _east_inner_mask(pt: Pt) -> bool:
    return False


def _diag_se_mask(pt: Pt) -> bool:
    return False


def _diag_nw_mask(pt: Pt) -> bool:
    return False


def _south_outer_mask(pt: Pt) -> bool:
    mx, my = pt
    # Gate A driveway opening into GateStreet (no stone kerb across vehicle gate!)
    if -90.0 <= mx <= 72.0 and my >= -4.0:
        return True
    # Hall East + Hall North-East covered directly by Parking/StripPad & HallApron (avoid kerb under bikes/hall!)
    if -1986.0 <= mx <= -1942.0 and -86.0 <= my <= 84.0:
        return True
    return False


def _south_inner_mid_mask(pt: Pt) -> bool:
    return False


def _south_nw_bend_mask(pt: Pt) -> bool:
    return False


def _west_outer_mask(pt: Pt) -> bool:
    mx, my = pt
    # Hall North under HallApron (-2090..-1946, y=-92..-42) -> no stone kerb cutting across hall apron!
    if -2090.0 <= mx <= -1962.0 and -86.0 <= my <= -74.0:
        return True
    # South gate exit mouth at (-2135, 301.5)..(-2079, 295) meeting GateStreet
    if my >= 292.0 and -2140.0 <= mx <= -2075.0:
        return True
    # West edge buried behind WestBank & NetMesh (-2204..-2150, -1615..-230)
    if mx <= -2155.0 and -1615.0 <= my <= -230.0:
        return True
    return False


def _west_inner_mask(pt: Pt) -> bool:
    mx, my = pt
    # Along West Parking L1 shed roof & bikes (-2130..-2110, y=-1585..-1112): no kerb cutting through parked motorbikes!
    if -2135.0 <= mx <= -2108.0 and -1585.0 <= my <= -1112.0:
        return True
    return False


def _assign_sector(cx: float, cy: float) -> str:
    if cx < -1500.0 and cy < -150.0:
        return "SectorWestParkingSports"
    if cy < -1450.0 and cx > -1080.0 and (cy < -1800.0 or cx + cy < -1450.0 or cx < 420.0):
        return "SectorNorthToaCD"
    if cy > -780.0 and (cx < -100.0 or cy > -400.0):
        return "SectorSouthGateA"
    return "SectorEastToaEAxis"


def _extract_sector_plazas_and_lawns() -> tuple[dict[str, list[list[Pt]]], dict[str, list[list[Pt]]]]:
    """Extract genuine non-roadway interior plazas, walkways, sports aprons, and courtyard grass holes per sector.

    Excludes the 3 giant campus-spanning raw paver masks (which relied on z=-49 Lawn masks), replacing them
    with explicit clean CAD interior plazas while faithfully preserving all local walkway_*, courtyard, and sports aprons.
    """
    ground = list(_ground_polygons())

    plazas: dict[str, list[list[Pt]]] = {
        "SectorNorthToaCD": [],
        "SectorEastToaEAxis": [],
        "SectorSouthGateA": [],
        "SectorWestParkingSports": [],
    }
    lawns: dict[str, list[list[Pt]]] = {
        "SectorNorthToaCD": [],
        "SectorEastToaEAxis": [],
        "SectorSouthGateA": [],
        "SectorWestParkingSports": [],
    }

    # 1. Explicit clean CAD Plazas replacing the non-roadway visible interiors of giant pavement_95957e27_0 / d535c37d_0 / 1db55909_0:
    # (A) Gate B + Toa D Plaza (matches Toa D slanted building apron & GateBApron cleanly with 0 outer bleed)
    plazas["SectorNorthToaCD"].append([
        (-140.0, -2775.0), (74.0, -2775.0), (96.0, -2700.0), (318.0, -2628.0),
        (250.0, -2431.0), (88.0, -2485.0), (-121.0, -2557.5), (-165.0, -2602.0)
    ])
    # (B) Football Pitch outer Paver Apron (preserve NW Tòa D lawn edge exact, flush SW/SE edge cleanly to spur sidewalk)
    plazas["SectorNorthToaCD"].append([
        (-86.45, -2308.48), (68.2, -2470.53), (322.85, -2227.52),
        (352.0, -2198.0), (168.0, -2008.0), (-124.0, -2276.0)
    ])
    # (B2) Zone 11 East Basketball Courts 1 & 2 Paver Aprons (flush into SW road sidewalk!)
    plazas["SectorNorthToaCD"].append([
        (190.0, -1974.0), (358.5, -2146.0), (436.0, -2071.0), (267.0, -1899.0)
    ])
    plazas["SectorNorthToaCD"].append([
        (342.0, -1823.0), (512.5, -1999.0), (590.0, -1924.0), (418.5, -1748.0)
    ])
    # (C) Toa C Plaza & Cafe Voi Diagonal Courtyard (bounded cleanly NW to -645, -2140 and SE along Tòa C east apron (546.5,-1522)->(408.5,-1377.5)):
    plazas["SectorNorthToaCD"].append([
        (-635.0, -2145.0), (-290.0, -2375.0), (515.0, -1575.0), (558.0, -1534.0),
        (546.5, -1522.0), (408.5, -1377.5), (380.0, -1340.0), (240.0, -1195.0),
        (-45.0, -1465.0), (-360.0, -1780.0), (-635.0, -2045.0)
    ])
    # (D) San Co + Toa A East Wing & Forecourt & Central Axis A-E Plaza (strictly north of Main Ave/East Road asphalt y <= -804!)
    plazas["SectorSouthGateA"].append([
        (-305.0, -1245.0), (118.0, -1245.0), (118.0, -882.0), (65.0, -829.0), (50.0, -812.0), (24.0, -804.0),
        (-106.0, -804.0), (-106.0, -792.0), (-305.0, -792.0)
    ])
    # (D2) Central plaza bridging StageCourt / Toa A north wing / San Co / Tòa E SE skirt cleanly inside lawn_64e4f076_0!
    # Its south-east side follows PlazaEdge of toa_a_forecourt.tscn, where the lawn begins.
    plazas["SectorEastToaEAxis"].append([
        (-660.0, -1390.0), (-220.0, -1390.0), (35.0, -1185.0), (35.0, -805.0),
        (-220.0, -805.0), (-268.0, -792.0), (-276.0, -790.0), (-334.0, -715.0), (-780.0, -715.0), (-780.0, -1210.0), (-720.0, -1290.0)
    ])
    # (E) Toa A Forecourt South & East skirt + Tòa A West/SW Perimeter Sidewalk around hole0
    plazas["SectorSouthGateA"].append([
        (-790.0, -785.0), (-485.0, -785.0), (-485.0, -620.0), (-790.0, -620.0)
    ])
    plazas["SectorSouthGateA"].append([
        (-1243.0, -746.0), (-1241.0, -753.0), (-1141.0, -853.0), (-1095.0, -807.0),
        (-1095.0, -610.0), (-748.0, -625.0), (-748.0, -588.0), (-840.0, -586.0),
        (-911.0, -512.0), (-908.0, -466.5), (-922.0, -444.5), (-943.5, -433.5),
        (-1044.5, -431.0), (-1078.0, -452.0), (-1083.5, -468.0), (-1082.5, -506.0),
        (-1158.5, -578.5), (-1241.0, -736.0)
    ])
    # (F) Gate A East Guard Plaza (behind GuardBooth / StoneSign -> GateStreet; grass behind y=-62 stays green!)
    plazas["SectorSouthGateA"].append([
        (62.0, -65.0), (214.0, -65.0), (214.0, -6.0), (62.0, -6.0)
    ])
    # (G) Parking Hall South & West Paver Apron (exact pavement_1db55909 south end: x=-2086..-1318, y=80..245 -> GateStreet slope)
    plazas["SectorSouthGateA"].append([
        (-2086.0, 80.0), (-1318.0, 80.0), (-1318.0, 232.0), (-2086.0, 298.0)
    ])
    # (H) Zone 10 NW Sports Clean CAD Paver Walkways & Court Aprons (Band+border, Spine, NE Connectors):
    # (H1) Badminton 1 & 2 SW Apron (clipped smoothly between West road and grass north/west of Courts 1 & 2)
    plazas["SectorWestParkingSports"].append([
        (-2195.0, -2030.0), (-2122.0, -2105.0), (-1900.0, -1894.0), (-1974.0, -1819.0)
    ])
    # (H2) NE-SW Spine Walkway (Basketball 3 NW apron -> up-right to Auditorium Edge7) + exact NW court branches
    plazas["SectorWestParkingSports"].append([
        (-1954.5, -2032.5), (-1742.0, -2255.5), (-1698.5, -2235.5), (-1684.0, -2221.0), (-1920.0, -2001.0)
    ])
    # (H3) NW Branch 1 -> NorthwestCourtWest SE apron
    plazas["SectorWestParkingSports"].append([
        (-1850.0, -2142.0), (-1905.0, -2194.5), (-1885.5, -2215.0), (-1830.5, -2162.5)
    ])
    # (H4) NW Branch 2 -> NorthwestCourtEast SE apron
    plazas["SectorWestParkingSports"].append([
        (-1761.5, -2235.0), (-1816.5, -2287.5), (-1797.0, -2308.0), (-1742.0, -2255.5)
    ])
    # (H5) Basketball Court 3 clean solid Apron (replaces broken jagged BasketballWestApron + removes white slivers!)
    plazas["SectorWestParkingSports"].append([
        (-1890.0, -2078.0), (-1806.0, -2165.0), (-1594.0, -1962.0), (-1678.0, -1875.0)
    ])
    # West court forecourt follows the outside of the parking bend.
    plazas["SectorWestParkingSports"].append([
        (-2200, -2026), (-2122, -2105), (-1847, -1843), (-1814, -1811),
         (-1834, -1786), (-2102, -1752), (-2156, -1723), (-2198, -1640),
    ])
    # Two approaches from the diagonal road to Toa A, perpendicular to the curb.
    plazas["SectorEastToaEAxis"].extend([
        [(-908, -1217), (-812, -1313), (-701, -1202), (-797, -1106)],
        [(-1215, -894), (-1187, -922), (-1090, -825), (-1118, -797)],
    ])

    # 2. Import ONLY non-sliver interior Pavement subpolygons (skip tiny/thin strips & replaced fragmented strips)
    skip_giant_bases = {"pavement_95957e27_0", "pavement_d535c37d_0", "pavement_1db55909_0", "ground_surface_unidentified_64ac554e_0"}
    keep_holes = {f"pavement_95957e27_0_hole{i}" for i in [6, 7, 8, 9, 10, 12, 13, 14, 15, 22, 23, 24, 25, 26, 27, 28, 29]}
    for layer, name, pts, cx, cy, is_grass in ground:
        if layer != "Pavement":
            continue
        area = abs(0.5 * sum(pts[i][0] * pts[(i + 1) % len(pts)][1] - pts[(i + 1) % len(pts)][0] * pts[i][1] for i in range(len(pts))))
        perim = sum(v_len(v_sub(pts[(i + 1) % len(pts)], pts[i])) for i in range(len(pts)))
        ratio = area / max(perim, 1.0)
        if is_grass:
            if name in keep_holes:
                sec = _assign_sector(cx, cy)
                lawns[sec].append(ensure_ccw(pts))
            continue
        if name in skip_giant_bases or name.startswith(("walkway_b04c6b0e_", "walkway_c5e2a0fd_", "walkway_dda4b6c9_", "walkway_d88ad6ef_", "walkway_fb132e77_", "ground_surface_unidentified_")):
            continue
        if area < 250.0 or ratio < 3.0:
            continue
        if cx > 200.0 and cy > -200.0:
            continue
        # Strip the 5 px east lawn perimeter sliver loop (verts 58..69) from walkway_773fd6da_0 that sliced across Tòa C east lawn
        if name == "walkway_773fd6da_0" and len(pts) == 216 and pts[58][0] > 570.0 and pts[64][0] > 490.0:
            pts = pts[:55] + pts[73:]  # omit the narrow spur through the Toa E lawn
        sec = _assign_sector(cx, cy)
        plazas[sec].append(ensure_ccw(pts))

    # Include ONLY the 3 verified interior green garden cutouts that draw cleanly on top of Plazas (excluding outer field lawns!)
    keep_explicit_lawns = {"lawn_36c788bf_0", "lawn_e6b95e15_0", "lawn_64e4f076_0"}
    for layer, name, pts, cx, cy, _ in ground:
        if layer != "Lawn" or name not in keep_explicit_lawns:
            continue
        # Sectors draw in order: this lawn reaches over plaza D2 of the next sector, so it draws there.
        sec = "SectorEastToaEAxis" if name == "lawn_36c788bf_0" else _assign_sector(cx, cy)
        lawns[sec].append(ensure_ccw(pts))

    return plazas, lawns
