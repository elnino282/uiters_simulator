"""Generate game/scenes/world/campus_road_remaster_ground.tscn for Phase 2B.3B.

Supports `--check` to verify the committed scene matches fresh CAD generation.
"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

from cad_common import (
    COL,
    ROOT,
    build_open_sidewalk_and_kerb,
    merge_multi_polys,
    merge_multi_polys_colored,
    point_in_poly,
    validate_simple_poly,
    v_sub,
    v_add,
    v_mul,
    v_norm,
    v_len,
)
from cad_common import pilot_build
from campus_cad import build_all_sector_geometries

SCENE_OUT = ROOT / "game" / "scenes" / "world" / "campus_road_remaster_ground.tscn"


def fmt_vec2_array(pts: list[tuple[float, float]]) -> str:
    return ", ".join(f"{x:.2f}, {y:.2f}" for x, y in pts)


def fmt_color_array(cols: list[tuple[float, float, float, float]]) -> str:
    return ", ".join(f"{r:.4f}, {g:.4f}, {b:.4f}, {a:.4f}" for r, g, b, a in cols)


def fmt_polygons(polys_idx: list[list[int]]) -> str:
    return "[" + ", ".join(f"PackedInt32Array({', '.join(map(str, p))})" for p in polys_idx) + "]"


def _poly2d_block(
    name: str,
    parent: str,
    polys: list[list[tuple[float, float]]],
    tex_id: str | None = None,
    col: tuple | None = None,
    z_index: int | None = None,
) -> list[str]:
    if not polys:
        return []
    verts, slices = merge_multi_polys(polys)
    if not verts or not slices:
        return []
    lines = [f'[node name="{name}" type="Polygon2D" parent="{parent}"]']
    if z_index is not None:
        lines.append(f"z_index = {z_index}")
    if tex_id is not None:
        lines.append("texture_repeat = 2")
        lines.append(f'texture = ExtResource("{tex_id}")')
    if col is not None:
        lines.append(f"color = Color({col[0]:.4f}, {col[1]:.4f}, {col[2]:.4f}, {col[3]:.4f})")
    lines.append(f"polygon = PackedVector2Array({fmt_vec2_array(verts)})")
    if len(slices) > 1:
        lines.append(f"polygons = {fmt_polygons(slices)}")
    lines.append("")
    return lines


def _colored_poly2d_block(name: str, parent: str, items: list[tuple[list[tuple[float, float]], tuple[float, float, float, float]]]) -> list[str]:
    if not items:
        return []
    verts, cols, slices = merge_multi_polys_colored(items)
    if not verts or not slices:
        return []
    lines = [
        f'[node name="{name}" type="Polygon2D" parent="{parent}"]',
        f"polygon = PackedVector2Array({fmt_vec2_array(verts)})",
        f"vertex_colors = PackedColorArray({fmt_color_array(cols)})",
    ]
    if len(slices) > 1:
        lines.append(f"polygons = {fmt_polygons(slices)}")
    lines.append("")
    return lines


def _bbox_of(pts: list[tuple[float, float]]) -> tuple[float, float, float, float]:
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    return (min(xs), min(ys), max(xs), max(ys))


def _filter_gb_outside_plazas(
    gb_items: list[tuple[list[tuple[float, float]], tuple[float, float, float, float]]],
    plaza_entries: list[tuple[tuple[float, float, float, float], list[tuple[float, float]]]],
    lawn_entries: list[tuple[tuple[float, float, float, float], list[tuple[float, float]]]],
) -> list[tuple[list[tuple[float, float]], tuple[float, float, float, float]]]:
    """Omit 1px GrassBorders strips wherever the outer sidewalk boundary abuts an exposed paved plaza."""
    def on_plaza(pt: tuple[float, float]) -> bool:
        x, y = pt
        for bb, poly in plaza_entries:
            if bb[0] <= x <= bb[2] and bb[1] <= y <= bb[3] and point_in_poly(pt, poly):
                in_lawn = any(lbb[0] <= x <= lbb[2] and lbb[1] <= y <= lbb[3] and point_in_poly(pt, lpoly) for lbb, lpoly in lawn_entries)
                if not in_lawn:
                    return True
        return False

    out: list[tuple[list[tuple[float, float]], tuple[float, float, float, float]]] = []
    for gp, col in gb_items:
        n = len(gp) // 2
        if n < 2:
            continue
        g_in_raw = gp[:n]
        g_out_raw = list(reversed(gp[n:]))
        # Subdivide >6 px straight segments so long borders clip cleanly at plaza corners
        g_in: list[tuple[float, float]] = [g_in_raw[0]]
        g_out: list[tuple[float, float]] = [g_out_raw[0]]
        for k in range(n - 1):
            dx_i = g_in_raw[k + 1][0] - g_in_raw[k][0]
            dy_i = g_in_raw[k + 1][1] - g_in_raw[k][1]
            dx_o = g_out_raw[k + 1][0] - g_out_raw[k][0]
            dy_o = g_out_raw[k + 1][1] - g_out_raw[k][1]
            seg_len = max((dx_i * dx_i + dy_i * dy_i) ** 0.5, (dx_o * dx_o + dy_o * dy_o) ** 0.5)
            sub = max(1, int(seg_len // 6.0) + (1 if seg_len > 6.0 else 0))
            for s in range(1, sub + 1):
                t = s / sub
                g_in.append((g_in_raw[k][0] + dx_i * t, g_in_raw[k][1] + dy_i * t))
                g_out.append((g_out_raw[k][0] + dx_o * t, g_out_raw[k][1] + dy_o * t))
        m = len(g_in)
        run_start: int | None = None
        for k in range(m - 1):
            mp_in = (0.5 * (g_in[k][0] + g_in[k + 1][0]), 0.5 * (g_in[k][1] + g_in[k + 1][1]))
            mp_out = (0.5 * (g_out[k][0] + g_out[k + 1][0]), 0.5 * (g_out[k][1] + g_out[k + 1][1]))
            mp_mid = (0.5 * (mp_in[0] + mp_out[0]), 0.5 * (mp_in[1] + mp_out[1]))
            hide = any(on_plaza(pt) or x_in_known_apron(pt) for pt in (mp_in, mp_mid, mp_out))
            if not hide:
                if run_start is None:
                    run_start = k
            else:
                if run_start is not None:
                    sub_poly = g_in[run_start:k + 1] + list(reversed(g_out[run_start:k + 1]))
                    out.append((sub_poly, col))
                    run_start = None
        if run_start is not None:
            sub_poly = g_in[run_start:m] + list(reversed(g_out[run_start:m]))
            out.append((sub_poly, col))
    return out


def x_in_known_apron(pt: tuple[float, float]) -> bool:
    """True if outer edge sits directly over hand-owned Plaza / Parking / Gate aprons."""
    x, y = pt
    # Gate A Driveway + Booth Apron + South Parking Apron
    if -95.0 <= x <= 72.0 and y >= -4.0:
        return True
    if -1955.0 <= x <= -1315.0 and 72.0 <= y <= 130.0:
        return True
    if -2090.0 <= x <= -1940.0 and -92.0 <= y <= 98.0:
        return True
    # Gate 1 Parking Shed / NorthLot & SanCo / ToaAForecourt
    if -1982.0 <= x <= -1825.0 and -1635.0 <= y <= -1330.0:
        return True
    if -225.0 <= x <= -135.0 and -1130.0 <= y <= -840.0:
        return True
    # WestBank & West Sports Apron
    if x <= -2155.0 and -1615.0 <= y <= -230.0:
        return True
    return False


def build_scene_text() -> str:
    data = build_all_sector_geometries()
    all_plaza_entries: list[tuple[tuple[float, float, float, float], list[tuple[float, float]]]] = []
    all_lawn_entries: list[tuple[tuple[float, float, float, float], list[tuple[float, float]]]] = []
    for sec in data["sectors"].values():
        for pp in sec["plazas"]:
            if len(pp) >= 3:
                all_plaza_entries.append((_bbox_of(pp), pp))
        for lp in sec["courtyard_lawns"]:
            if len(lp) >= 3:
                all_lawn_entries.append((_bbox_of(lp), lp))

    out: list[str] = [
        "[gd_scene format=3]",
        "",
        '[ext_resource type="Texture2D" path="res://assets/tiles/uit_grass_v02.png" id="1_grass"]',
        '[ext_resource type="Texture2D" path="res://assets/tiles/uit_paver_v03.png" id="2_paver"]',
        '[ext_resource type="Texture2D" path="res://assets/tiles/uit_asphalt_v03.png" id="3_asphalt"]',
        "",
        '[node name="CampusRoadRemasterGround" type="Node2D"]',
        "z_index = -48",
        "texture_filter = 1",
        'metadata/note = "Display only (PD-031, Phase 2B.3B): full-campus CAD road, 3/4 kerb, and paver v03 overlay in 4 spatial sectors. Built by game/art_source/uit_campus_road_v03/build_campus_road_scene.py."',
        "",
    ]

    for sec_name, sec in data["sectors"].items():
        out.append(f'[node name="{sec_name}" type="Node2D" parent="."]')
        out.append("")

        sidewalk_polys: list[list[tuple[float, float]]] = []
        grass_borders: list[tuple[list[tuple[float, float]], tuple[float, float, float, float]]] = []
        kerb_acc: dict[str, list] = {
            "shadow": [],
            "riser_mid": [],
            "riser_dark": [],
            "coping_sun": [],
            "coping_shade": [],
            "joints": [],
        }
        for r_idx, (edge_pts, d_sign, w_prof, _is_closed, mask_fn) in enumerate(sec["ribbons"]):
            sw_p, kb, gb = build_open_sidewalk_and_kerb(edge_pts, d_sign, w_prof, mask_skip_trim_fn=mask_fn)
            for sp in sw_p:
                errs = validate_simple_poly(sp, f"{sec_name}.sw[{r_idx}]")
                if errs:
                    raise ValueError(f"Sidewalk self-intersection: {errs}")
            sidewalk_polys.extend(sw_p)
            grass_borders.extend(_filter_gb_outside_plazas(gb, all_plaza_entries, all_lawn_entries))
            for k in kerb_acc:
                kerb_acc[k].extend(kb[k])

        for edge_pts, d_sign, w_prof in sec.get("kerb_only", []):
            _, kb, _ = build_open_sidewalk_and_kerb(edge_pts, d_sign, w_prof, omit_sidewalk=True)
            for k in kerb_acc:
                kerb_acc[k].extend(kb[k])

        out.extend(_poly2d_block("Plazas", sec_name, sec["plazas"], tex_id="2_paver", z_index=-1))
        out.extend(_poly2d_block("CourtyardLawns", sec_name, sec["courtyard_lawns"], tex_id="1_grass", z_index=-1))
        out.extend(_poly2d_block("Sidewalks", sec_name, sidewalk_polys, tex_id="2_paver"))
        out.extend(_poly2d_block("Asphalt", sec_name, sec["asphalts"], tex_id="3_asphalt"))
        out.extend(_colored_poly2d_block("GrassBorders", sec_name, grass_borders))
        out.extend(_poly2d_block("KerbShadow", sec_name, kerb_acc["shadow"], col=COL["ink"]))
        out.extend(_poly2d_block("KerbRiserMid", sec_name, kerb_acc["riser_mid"], col=COL["n2"]))
        out.extend(_poly2d_block("KerbRiserDark", sec_name, kerb_acc["riser_dark"], col=COL["n1"]))
        out.extend(_poly2d_block("KerbCopingSun", sec_name, kerb_acc["coping_sun"], col=COL["n4"]))
        out.extend(_poly2d_block("KerbCopingShade", sec_name, kerb_acc["coping_shade"], col=COL["n3"]))
        out.extend(_poly2d_block("KerbJoints", sec_name, kerb_acc["joints"], col=COL["n1"]))

    return "\n".join(out).rstrip() + "\n"


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true", help="Verify existing scene matches fresh generation")
    args = ap.parse_args()
    text = build_scene_text()
    if args.check:
        if not SCENE_OUT.exists():
            print(f"MISSING: {SCENE_OUT}")
            return 1
        cur = SCENE_OUT.read_text(encoding="utf-8")
        if cur != text:
            print(f"STALE: {SCENE_OUT} differs from generator output ({len(cur)} vs {len(text)} chars)")
            return 1
        print(f"FRESH: {SCENE_OUT} ({len(text)} chars)")
        return 0
    SCENE_OUT.write_text(text, encoding="utf-8")
    print(f"Wrote {SCENE_OUT} ({len(text)} chars)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
