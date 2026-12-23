"""Tòa A v02: Phase 1C + Revision architectural remaster on the v01 base (CONFLICTS C-21), keeping exact 995x940
dimensions and binary silhouette (0 alpha diff).

    python game/art_source/uit_toa_a_v01/repaint_toa_a_v02.py

Repaints lit walls (n4 -> cool3), non-louvre shaded curved piers & horizontal bands (n3 -> cool2, n2 -> cool1),
preserves white slatted louvre panels via multi-row slat stack detection, removes NW green-roof wall bleed, calms
roof hatches, improves floor-band and window-frame continuity, and refines skylight and ground arcade glass glints.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
sys.path.insert(0, str(ROOT / "game/art_source/_building_kit/codeart"))
from building_kit import upl_pixel as up  # noqa: E402

SRC = ROOT / "game/assets/campus/buildings/uit_building_toa_a_v01.png"
DST = ROOT / "game/assets/campus/buildings/uit_building_toa_a_v02.png"
WALL, BAND, LOUVRE_LINE = "n4", "n3", "n1"
WALL_NEW, BAND_NEW = "cool3", "cool2"


def louvre_mask(a: np.ndarray) -> np.ndarray:
    """Detect genuine slatted louvre panels accurately without flooding into shaded curved piers or horizontal floor bands.
    A louvre interior pixel belongs to a vertical stack of n1 slats spaced 2-3 px vertically."""
    n1 = a == up.P[LOUVRE_LINE]
    slat_core = n1 & (np.roll(n1, 2, 0) | np.roll(n1, 3, 0) | np.roll(n1, -2, 0) | np.roll(n1, -3, 0))
    m = slat_core.copy()
    for dy in (-2, -1, 1, 2):
        m |= np.roll(slat_core, dy, 0)
    slatted_cols = m & ((a == up.P["n3"]) | (a == up.P["n2"]) | (a == up.P["n1"]))
    # Allow 1 px horizontal frame lip inside the louvre vertical span (never leaking past 1 px out into piers)
    grown = slatted_cols.copy()
    for _ in range(2):
        nxt = grown | (np.roll(grown, 1, 1) & m) | (np.roll(grown, -1, 1) & m)
        grown = nxt & ((a == up.P["n3"]) | (a == up.P["n2"]) | (a == up.P["n1"]))
    return grown


def _remaster_toa_a(orig_v01: np.ndarray, out: np.ndarray, louvres: np.ndarray) -> None:
    """Phase 1C + Revision remaster inside uit_building_toa_a_v02's exact 995x940 binary silhouette (0 alpha diff):
    1) Clean all NW green roof coping perimeter wall-bleed (including center-top notch & lower-left rim);
    2) Calm 1 px diagonal Moire roof hatches into crisp green terrace shading + refine circular skylights;
    3) Repaint non-louvre shaded curved piers (cool2) and shaded floor bands (cool1) cohesively without beige leaks;
    4) Repair broken floor bands, disconnected window-frame edge pixels, repeated heavy black interior outlines -> ink2,
       and clean ground-arcade glass reflections."""
    H, W = out.shape
    P = up.P
    yy, xx = np.mgrid[:H, :W]

    # Repaint non-louvre n2 on shaded facade curves (y >= 340, outside skylights) to cool1 so shaded bands match lit cool2 bands
    veg = (orig_v01 == P["veg2"]) | (orig_v01 == P["veg3"]) | (orig_v01 == P["veg4"])
    sky_mask = np.zeros((H, W), bool)
    for cx, cy in ((690.0, 285.0), (210.0, 675.0)):
        sky_mask |= (np.hypot(xx - cx, yy - cy) <= 66.0)
    facade_zone = (yy >= 340) & ~sky_mask & ~veg & ~louvres
    # Only convert n2 inside shaded facade regions that touch cool2/cool3/n3 wall faces (keeps stair treads/plaza sills untouched)
    n2_mask = (orig_v01 == P["n2"]) & facade_zone
    n2_adj_wall = np.zeros_like(n2_mask)
    w_touch = (out == P["cool2"]) | (out == P["cool3"])
    for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
        n2_adj_wall |= np.roll(np.roll(w_touch, dy, 0), dx, 1)
    # Grow across connected shaded horizontal band/pier n2 runs inside facade
    sh_band = n2_mask & n2_adj_wall
    for _ in range(12):
        nbr = np.roll(sh_band, 1, 1) | np.roll(sh_band, -1, 1) | np.roll(sh_band, 1, 0) | np.roll(sh_band, -1, 0)
        sh_band |= n2_mask & nbr
    # Keep bottom-most plaza contact plinth curb neutral if bottom row
    near_bottom = (orig_v01 == P["n2"]) & (np.roll(orig_v01, -1, 0) == 0)
    out[sh_band & ~near_bottom] = P["cool1"]

    # 1. Remove ALL stray cyan/white wall-bleed along NW perimeter of green terraced roof
    wall_or_band = (orig_v01 == P["n4"]) | (orig_v01 == P["n3"]) | (orig_v01 == P["n2"])
    up_or_left_empty = np.zeros_like(veg)
    dn_or_right_veg = np.zeros_like(veg)
    for d in range(1, 9):
        up_or_left_empty |= (np.roll(orig_v01, d, 0) == 0) | (np.roll(orig_v01, d, 1) == 0)
        dn_or_right_veg |= np.roll(veg, -d, 0) | np.roll(veg, -d, 1)
    near_win = np.zeros_like(veg)
    win_or_glass = louvres | (orig_v01 == P["n1"]) | (orig_v01 == P["ink"]) | (orig_v01 == P["ink2"])
    for dy in range(1, 14):
        near_win |= np.roll(win_or_glass & ~veg, -dy, 0)
    # Also exclude genuine facade walls on right/lower wings (only clean pixels bordering outer roof perimeter!)
    bleed = wall_or_band & ~louvres & up_or_left_empty & dn_or_right_veg & ~near_win & ~sky_mask
    # Catch center-top notch & lower-left green roof bleed rims explicitly where surrounded by empty on left/top & veg on right/bot
    roof_rim_bleed = wall_or_band & ~louvres & ~sky_mask & (yy <= 860) & (
        (np.roll(veg, -1, 1) | np.roll(veg, -2, 1) | np.roll(veg, -1, 0) | np.roll(veg, -2, 0))
        & ((np.roll(orig_v01, 1, 1) == 0) | (np.roll(orig_v01, 1, 0) == 0) | (np.roll(orig_v01, 2, 0) == 0))
    ) & (
        ~np.roll((orig_v01 == P["n4"]) | (orig_v01 == P["cool3"]), -4, 0)
    )
    bleed |= (roof_rim_bleed & (np.roll(veg, -3, 1) | np.roll(veg, -3, 0)) & ~near_win)
    # Clean explicit remaining NW perimeter roof notch bleed (x=275..320, y=410..495)
    nw_notch = (xx >= 275) & (xx <= 325) & (yy >= 410) & (yy <= 500) & wall_or_band & ~louvres
    bleed |= nw_notch
    for _ in range(4):
        adj_bleed = (
            np.roll(bleed, 1, 1) | np.roll(bleed, -1, 1) | np.roll(bleed, 1, 0) | np.roll(bleed, -1, 0)
        )
        bleed |= wall_or_band & ~louvres & ~sky_mask & adj_bleed & ~near_win & (
            np.roll(veg, -1, 0) | np.roll(veg, -2, 0) | np.roll(veg, 1, 1) | np.roll(veg, -1, 1)
        )
    outer_nw = (np.roll(orig_v01, 1, 0) == 0) | (np.roll(orig_v01, 1, 1) == 0)
    out[bleed & outer_nw] = P["veg4"]
    out[bleed & ~outer_nw] = P["veg3"]

    # 2. Calm harsh alternating 1 px veg2/veg3 diagonal Moire hatches across green terraced roof
    roof_v2 = (out == P["veg2"]) & ~bleed
    v3 = (out == P["veg3"])
    h_v3 = np.roll(v3, 1, 1) & np.roll(v3, -1, 1)
    v_v3 = np.roll(v3, 1, 0) & np.roll(v3, -1, 0)
    hatch_noise = roof_v2 & (h_v3 | v_v3)
    ys_h, xs_h = np.nonzero(hatch_noise)
    keep_seam = ((xs_h + ys_h) % 6 == 0)
    out[ys_h[~keep_seam], xs_h[~keep_seam]] = P["veg3"]

    v4 = (out == P["veg4"])
    dbl_v4 = v4 & np.roll(v4, 1, 0) & np.roll(veg, -1, 0)
    out[dbl_v4] = P["veg3"]

    # Refine both circular skylights (upper-left specular arc & crisp cool3 reflection on glass wedges)
    for cx, cy in ((690.0, 285.0), (210.0, 675.0)):
        dist = np.hypot(xx - cx, yy - cy)
        sky = ((out == P["cool2"]) | (out == P["cool3"])) & (dist <= 65.0)
        rim = sky & (dist >= 46.0) & (dist <= 53.0) & ((xx - cx) * 0.62 + (yy - cy) * 0.78 < -12.0)
        out[rim & (out == P["cool2"])] = P["cool3"]
        outer_ring = ((orig_v01 == P["n3"]) | (orig_v01 == P["n2"])) & (dist >= 54.0) & (dist <= 63.0)
        out[outer_ring & ((xx - cx) * 0.62 + (yy - cy) * 0.78 < -10.0)] = P["n4"]

    # 3. Clean facade continuity, repair fragmented horizontal floor bands & broken dark frame edges
    c2 = (out == P["cool2"])
    c3 = (out == P["cool3"])
    wall_blue = (out == P["cool1"]) | c2 | c3

    # Soften repeated heavy black interior outlines (ink) on upper facade window dividers -> ink2
    # while keeping outer building silhouette outline and lower ground-arcade glass voids intact!
    is_interior_facade = (
        (yy >= 340) & ~veg & ~sky_mask
        & (np.roll(orig_v01, 1, 0) > 0) & (np.roll(orig_v01, -1, 0) > 0)
        & (np.roll(orig_v01, 1, 1) > 0) & (np.roll(orig_v01, -1, 1) > 0)
    )
    not_glass_void = ~((np.roll(out, 1, 0) == P["ink"]) & (np.roll(out, -1, 0) == P["ink"]))
    out[(out == P["ink"]) & is_interior_facade & not_glass_void & (yy < 630)] = P["ink2"]

    # Repair accidental 1 px isolated ink/ink2 specks trapped inside cool2/cool3 horizontal bands or curved piers
    dark_px = (out == P["ink2"]) | (out == P["ink"])
    # 1 px dark speck surrounded horizontally by wall_blue AND vertically not part of a continuous vertical window mullion
    horiz_blue = np.roll(wall_blue, 1, 1) & np.roll(wall_blue, -1, 1)
    vert_blue = np.roll(wall_blue, 1, 0) & np.roll(wall_blue, -1, 0)
    isolated_dark_speck = dark_px & is_interior_facade & horiz_blue & vert_blue & ~(
        np.roll(dark_px, 1, 0) | np.roll(dark_px, -1, 0)
    )
    out[isolated_dark_speck] = P["cool2"]

    # Repair 1 px horizontal floor band breaks: if a cool3/n2 pixel sits horizontally between two cool2/cool1 band runs (2+ px wide on left & right)
    band_c2 = (out == P["cool2"])
    band_c1 = (out == P["cool1"])
    gap_in_c2 = is_interior_facade & ((out == P["cool3"]) | (out == P["ink2"])) & (
        np.roll(band_c2, 1, 1) & np.roll(band_c2, 2, 1) & np.roll(band_c2, -1, 1) & np.roll(band_c2, -2, 1)
    )
    out[gap_in_c2] = P["cool2"]
    gap_in_c1 = is_interior_facade & ((out == P["cool2"]) | (out == P["ink2"])) & (
        np.roll(band_c1, 1, 1) & np.roll(band_c1, 2, 1) & np.roll(band_c1, -1, 1) & np.roll(band_c1, -2, 1)
    )
    out[gap_in_c1] = P["cool1"]

    # Bridge accidental 1 px breaks in vertical ink2 window frames beside louvres
    f_ink = (out == P["ink2"]) & is_interior_facade
    v_frame_gap = (
        is_interior_facade & ((out == P["cool2"]) | (out == P["cool3"]))
        & np.roll(f_ink, 1, 0) & np.roll(f_ink, -1, 0)
        & (np.roll(louvres, 1, 1) | np.roll(louvres, -1, 1))
        & ~horiz_blue
    )
    out[v_frame_gap] = P["ink2"]

    # Cast 1 px cool1 overhang shadow beneath wide horizontal cool2 floor ledges onto cool3 walls
    c2_now = (out == P["cool2"])
    c3_now = (out == P["cool3"])
    wall_below = c3_now | c2_now | louvres
    c2_wide = c2_now & np.roll(c2_now, 1, 1) & np.roll(c2_now, -1, 1)
    out[c3_now & np.roll(c2_wide, 1, 0) & np.roll(wall_below, -1, 0)] = P["cool1"]

    # Clean ground-floor arcade glass glints (only inside wide dark glass panes >= 3 px wide & >= 5 px tall, zero 1 px mullion specks)
    glass_void = ((orig_v01 == P["ink2"]) | (orig_v01 == P["ink"])) & (yy >= 610) & (yy <= 900)
    # Also turn any isolated 1x1 bright pixel (cool1/cool2/cool3) completely surrounded on all 4 cardinal sides by ink/ink2 in arcade zone to ink2
    in_void_dot = ((out == P["cool1"]) | (out == P["cool2"]) | (out == P["cool3"])) & (yy >= 600) & (
        ((np.roll(out, 1, 1) == P["ink"]) | (np.roll(out, 1, 1) == P["ink2"]))
        & ((np.roll(out, -1, 1) == P["ink"]) | (np.roll(out, -1, 1) == P["ink2"]))
        & ((np.roll(out, 1, 0) == P["ink"]) | (np.roll(out, 1, 0) == P["ink2"]))
        & ((np.roll(out, -1, 0) == P["ink"]) | (np.roll(out, -1, 0) == P["ink2"]))
    )
    out[in_void_dot] = P["ink2"]
    g_int = (
        glass_void
        & np.roll(glass_void, 1, 1) & np.roll(glass_void, -1, 1)
        & np.roll(glass_void, 1, 0) & np.roll(glass_void, -1, 0)
        & np.roll(glass_void, -2, 0)
    )
    g_interior = g_int & np.roll(g_int, 1, 1) & np.roll(g_int, -1, 1)
    # Remove any isolated 1-2 px glint specks previously painted outside wide glass panes
    out[glass_void & ~g_interior & ((out == P["cool1"]) | (out == P["cool3"]))] = P["ink2"]
    diag_glint = g_interior & ((xx - yy) % 14 == 0)
    diag_glint &= (np.roll(diag_glint, 1, 0) | np.roll(diag_glint, -1, 0) | np.roll(diag_glint, 1, 1) | np.roll(diag_glint, -1, 1))
    out[diag_glint & (out == P["ink2"])] = P["cool1"]

    # Subtle Tòa A plaza main entrance doorway emphasis (x=485..518, y=640..676)
    ent_glint = g_int & (xx >= 488) & (xx <= 514) & (yy >= 648) & (yy <= 670) & ((xx - yy) % 7 == 0)
    out[ent_glint] = P["cool3"]
    # Louvre upper slat recessed shadow depth
    l_n3 = (out == P["n3"]) & louvres
    l_top_shadow = l_n3 & (np.roll(out, 1, 0) == P["ink2"]) & (np.roll(out, -1, 0) == P["n1"])
    out[l_top_shadow] = P["n2"]


def main() -> None:
    a = up.from_rgba(Image.open(SRC))
    out = a.copy()
    louvres = louvre_mask(a)
    out[a == up.P[WALL]] = up.P[WALL_NEW]
    out[(a == up.P[BAND]) & ~louvres] = up.P[BAND_NEW]
    _remaster_toa_a(a, out, louvres)
    assert np.array_equal(out > 0, a > 0), "Tòa A binary alpha silhouette changed!"
    size = up.save(out, DST)
    changed = int((out != a).sum())
    print(f"{DST.name} {size}: {changed} pixels repainted "
          f"({int((a == up.P[WALL]).sum())} wall, {int(((a == up.P[BAND]) & ~louvres).sum())} band, "
          f"{int(louvres.sum())} louvre kept)")
    # Review sheets: v01 and v02 side by side on the campus lawn colour.
    pad, gap = 8, 12
    one, two = Image.open(SRC).convert("RGBA"), Image.open(DST).convert("RGBA")
    sheet = Image.new("RGBA", (pad * 2 + gap + one.width + two.width, pad * 2 + one.height), (82, 122, 73, 255))
    sheet.alpha_composite(one, (pad, pad))
    sheet.alpha_composite(two, (pad + one.width + gap, pad))
    sheet.save(HERE / "toa_a_v02_review_1x.png")
    crop = (430, 520, 790, 760)
    det = Image.new("RGBA", (pad * 2 + gap + (crop[2] - crop[0]) * 2, pad * 2 + crop[3] - crop[1]), (82, 122, 73, 255))
    det.alpha_composite(one.crop(crop), (pad, pad))
    det.alpha_composite(two.crop(crop), (pad + crop[2] - crop[0] + gap, pad))
    det.resize((det.width * 4, det.height * 4), Image.NEAREST).save(HERE / "toa_a_v02_review_4x.png")


if __name__ == "__main__":
    main()
