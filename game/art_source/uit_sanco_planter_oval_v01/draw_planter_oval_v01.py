"""Sân cờ oval planter v01: vertically elongated stone-rimmed oval planter with low shrubs and small flowers.

    python game/art_source/uit_sanco_planter_oval_v01/draw_planter_oval_v01.py

Writes game/assets/campus/landscape/uit_sanco_planter_oval_v01.png and review sheets (1x, 4x) next to this script.
Style and palette match the stone planters in front of Tòa C (upl_core_v1 only, binary alpha, 3/4 top-down,
light from upper-left, 1 px ink outline, raised stone wall with subtle contact shadow, dark soil, low rounded shrubs,
and restrained small flower clusters — no tall trees or palms).
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
sys.path.insert(0, str(ROOT / "game/art_source/_building_kit/codeart"))
from building_kit import upl_pixel as up  # noqa: E402

OUT = ROOT / "game/assets/campus/landscape"
NAME = "uit_sanco_planter_oval_v01"
P = up.P

# Geometry (all integer pixels, symmetric top & bottom semicircular caps)
BODY_W = 48            # outer stone rim width (excluding 1 px ink outline)
TOP_H = 224            # top oval rim height (radius = 24, straight middle = 176)
RIM_W = 4              # stone coping thickness
WALL_H = 9             # raised vertical front stone wall height
SHADOW_X = 2           # subtle right drop shadow
SHADOW_Y = 2           # subtle bottom drop shadow
PAD = 1                # 1 px margin for outer ink outline

CANVAS_W = BODY_W + PAD * 2 + SHADOW_X      # 52 px
CANVAS_H = TOP_H + WALL_H + PAD * 2 + SHADOW_Y  # 237 px


def stadium_sdf(x: np.ndarray, y: np.ndarray, cx: float, cy_top: float, cy_bot: float, r: float) -> np.ndarray:
    """Signed distance to a vertical stadium (capsule) shape: <= 0 inside, > 0 outside."""
    yc = np.clip(y, cy_top, cy_bot)
    return np.hypot(x - cx, y - yc) - r


def draw() -> np.ndarray:
    a = up.canvas(CANVAS_W, CANVAS_H)
    yy, xx = np.mgrid[0:CANVAS_H, 0:CANVAS_W]

    # Center coordinates in canvas space (1 px left/top margin for outline)
    cx = PAD + (BODY_W - 1) / 2.0            # 24.5
    r_out = BODY_W / 2.0 - 0.2               # 23.8 -> clean 48 px span
    cy_top = PAD + BODY_W / 2.0 - 0.5        # 24.5
    cy_bot = PAD + TOP_H - BODY_W / 2.0 - 0.5  # 200.5

    sdf_top = stadium_sdf(xx, yy, cx, cy_top, cy_bot, r_out)
    top_oval = sdf_top <= 0.0
    bed_mask = sdf_top <= -float(RIM_W)
    coping_mask = top_oval & ~bed_mask

    # Raised vertical stone wall extruded downward by WALL_H
    wall_union = np.zeros_like(top_oval)
    wall_depth = np.zeros((CANVAS_H, CANVAS_W), np.int16)
    for dy in range(1, WALL_H + 1):
        shifted = stadium_sdf(xx, yy - dy, cx, cy_top, cy_bot, r_out) <= 0.0
        newly = shifted & ~top_oval & ~wall_union
        wall_union |= shifted
        wall_depth[newly] = dy
    wall_face = wall_union & ~top_oval

    # Subtle ground drop shadow shifted (+2, +2) from the wall base
    shadow_src = top_oval | wall_face
    shadow_mask = np.zeros_like(top_oval)
    for sy_off, sx_off in [(1, 1), (2, 1), (2, 2), (1, 2)]:
        shifted = np.zeros_like(top_oval)
        shifted[sy_off:, sx_off:] = shadow_src[:-sy_off, :-sx_off]
        shadow_mask |= shifted
    shadow_mask &= ~shadow_src
    shadow_core = np.zeros_like(top_oval)
    shadow_core[1:, 1:] = shadow_src[:-1, :-1]
    shadow_core &= ~shadow_src

    # 1. Paint raised vertical stone wall face (upper-left lighting -> left bright, right shaded)
    nx = (xx - cx) / r_out  # -1 (left) .. +1 (right)
    a[wall_face] = P["n2"]
    a[wall_face & (nx < -0.32)] = P["n3"]
    a[wall_face & (nx > 0.28)] = P["n1"]
    # Crisp 1 px lip shadow directly under the stone coping overhang (matches Tòa C planters)
    a[wall_face & (wall_depth == 1)] = P["ink2"]
    a[wall_face & (wall_depth == 2)] = P["n1"]
    # Subtle stone block vertical joints on wall face (every 12 px, recessed 1 px)
    joint_x = (np.abs(xx - cx) % 12 == 6) & (wall_depth >= 3) & (wall_depth <= WALL_H - 1)
    a[wall_face & joint_x] = P["n1"]
    a[wall_face & joint_x & (nx > 0.25)] = P["ink2"]
    # Subtle bottom bevel shade on wall base
    a[wall_face & (wall_depth == WALL_H) & (nx > -0.2)] = P["n1"]

    # 2. Paint bright stone coping rim (Tòa C style: n4 top/left highlight, n3 mid, subtle joints)
    yc_clamped = np.clip(yy, cy_top, cy_bot)
    dir_x = (xx - cx) / np.maximum(1.0, np.hypot(xx - cx, yy - yc_clamped))
    dir_y = (yy - yc_clamped) / np.maximum(1.0, np.hypot(xx - cx, yy - yc_clamped))
    light = -(dir_x * 0.72 + dir_y * 0.69)

    a[coping_mask] = P["n3"]
    a[coping_mask & (light > -0.10)] = P["n4"]
    # Inner coping highlight lip on bottom/right edge
    inner_lip = coping_mask & (sdf_top <= -float(RIM_W) + 1.3)
    a[inner_lip & (light <= -0.10)] = P["n4"]
    # Subtle outer bevel on bottom/right coping edge
    outer_bevel = coping_mask & (sdf_top > -1.2) & (light < -0.25)
    a[outer_bevel] = P["n2"]
    # Restrained stone block joints along straight coping sides (every 20 px)
    straight_side = coping_mask & (yy >= cy_top + 4) & (yy <= cy_bot - 4)
    coping_joint = straight_side & (((yy - int(cy_top)) % 20) == 0) & (sdf_top > -float(RIM_W) + 0.8)
    a[coping_joint] = P["n2"]
    # Inner 1 px shadow line separating coping from recessed soil bed
    inner_edge = bed_mask & (sdf_top > -float(RIM_W) - 1.2)
    a[inner_edge] = P["n1"]
    a[inner_edge & (light > 0.0)] = P["ink2"]

    # 3. Paint dark earth soil + low ground-cover bed (matches Tòa C planter bed texture)
    soil = bed_mask & ~inner_edge
    a[soil] = P["earth1"]
    # Cohesive 2x2 earth & moss/groundcover clusters inside the bed (never single-pixel noise)
    bx = xx // 2
    by = yy // 2
    h_bed = up.hash01(bx, by, 31)
    h_bed2 = up.hash01(bx, by, 37)
    # Subtle soil variation
    a[soil & (h_bed < 0.22)] = P["earth2"]
    # Low ground-cover foliage peeking across the soil bed (inset 1 px from coping rim)
    inner_bed = sdf_top <= -float(RIM_W) - 1.8
    a[soil & inner_bed & (h_bed > 0.44)] = P["veg1"]
    a[soil & inner_bed & (h_bed > 0.58) & (h_bed2 > 0.35)] = P["veg2"]
    # Recessed coping shadow along top/left soil margin
    recess_shadow = soil & (
        ((xx - cx) < -r_out + RIM_W + 3.0) |
        (((yy - cy_top) < -r_out + RIM_W + 3.0) & (yy < cy_top))
    )
    a[recess_shadow & (a == P["veg2"])] = P["veg1"]
    a[recess_shadow & (a == P["earth2"])] = P["earth1"]

    # 4. Paint balanced, manicured low ornamental shrubs along the full oval (no gaps, no tall trees)
    mounds: list[tuple[float, float, float, float]] = [
        # North rounded cap (balanced symmetrical pair + crown)
        (cx,       cy_top - 6.0,  11.5, 9.0),
        (cx - 7.0, cy_top + 4.0,   9.5, 8.0),
        (cx + 7.0, cy_top + 5.0,   9.5, 8.0),
    ]
    # Evenly spaced paired + central low shrubs down the straight body (y = 42..184)
    y_rows = [42.0, 56.0, 71.0, 86.0, 101.0, 116.0, 131.0, 146.0, 161.0, 176.0]
    for i, ym in enumerate(y_rows):
        if i % 2 == 0:
            # Left + right low rounded bushes
            mounds.append((cx - 6.5, ym,       10.0, 8.5))
            mounds.append((cx + 6.5, ym + 2.0, 10.0, 8.5))
        else:
            # Full central plump bush bridging both sides smoothly
            shift = -1.5 if (i % 4 == 1) else 1.5
            mounds.append((cx + shift, ym,     13.5, 9.2))
            # Small edge tuft on the opposite side for fullness
            mounds.append((cx - shift * 4.5, ym + 3.5, 8.0, 7.0))

    # South rounded cap (smoothly meets last row with zero gap!)
    mounds.extend([
        (cx - 6.5, cy_bot - 10.0, 10.0, 8.5),
        (cx + 6.5, cy_bot - 8.5,  10.0, 8.5),
        (cx,       cy_bot + 3.0,  12.0, 9.5),
    ])

    # Sort top-to-bottom for clean 3/4 overlapping depth
    mounds.sort(key=lambda m: m[1])

    foliage_clip = sdf_top <= -float(RIM_W) + 0.3
    foliage_mask = np.zeros_like(top_oval)

    for m_i, (mx, my, mrx, mry) in enumerate(mounds):
        dx = (xx - mx) / mrx
        dy = (yy - my) / mry
        ang = np.arctan2(dy, dx)
        wobble = 0.07 * np.sin(ang * 3.0 + m_i * 1.9) + 0.04 * np.cos(ang * 5.0 - m_i)
        dist = np.hypot(dx, dy) + wobble
        in_mound = (dist <= 1.0) & foliage_clip
        if not np.any(in_mound):
            continue

        # Subtle contact shadow cast by each shrub onto soil/lower foliage
        sh = (np.hypot((xx - (mx + 1.0)) / (mrx + 0.8), (yy - (my + 1.6)) / (mry + 0.5)) <= 1.0) & foliage_clip & ~in_mound
        a[sh & soil & ~foliage_mask] = P["ink2"]
        a[sh & foliage_mask] = P["veg1"]

        # Upper-left 3/4 shading
        shade_val = -(dx * 0.65 + dy * 0.75)
        a[in_mound] = P["veg2"]
        a[in_mound & ((shade_val < -0.18) | ((dist > 0.80) & (dy > 0.12)))] = P["veg1"]
        a[in_mound & (shade_val > 0.16) & (dist < 0.85)] = P["veg3"]
        # Clean leaf highlight cluster on upper-left crown
        hl = in_mound & (shade_val > 0.46) & (dist < 0.64)
        hl_cluster = ((xx // 1 + yy) % 2 == 0) | (shade_val > 0.60)
        a[hl & hl_cluster] = P["veg4"]
        foliage_mask |= in_mound

    # 5. Restrained small flower clusters on lit shrub crowns (readable at 1x, never noisy)
    # Each tuple: (offset_x_from_cx, y_pos, petal_main, petal_hi)
    flowers = [
        (-2, cy_top - 7,  "warm3", "n4"),
        (7,  cy_top + 4,  "n4",    "earth4"),
        (-7, 41,          "warm2", "warm3"),
        (2,  55,          "warm3", "n4"),
        (7,  72,          "n4",    "earth4"),
        (-2, 85,          "warm2", "warm3"),
        (-7, 100,         "warm3", "n4"),
        (4,  115,         "n4",    "earth4"),
        (7,  132,         "warm2", "warm3"),
        (-2, 145,         "warm3", "n4"),
        (-7, 160,         "n4",    "earth4"),
        (6,  176,         "warm2", "warm3"),
        (-6, cy_bot - 11, "warm3", "n4"),
        (1,  cy_bot + 2,  "n4",    "earth4"),
    ]
    for fx_off, fy_f, c_main, c_hi in flowers:
        fx = int(round(cx + fx_off))
        fy = int(round(fy_f))
        if 3 <= fy < CANVAS_H - 3 and 3 <= fx < CANVAS_W - 3 and foliage_mask[fy, fx]:
            # Subtle dark green leaf cradle beneath bloom
            for ox, oy in [(-1, 1), (0, 1), (1, 1)]:
                if foliage_mask[fy + oy, fx + ox]:
                    up.px(a, fx + ox, fy + oy, "veg1")
            # Clean 4-pixel small flower cluster (diamond/blossom shape)
            up.px(a, fx,     fy,     c_hi)
            up.px(a, fx + 1, fy,     c_main)
            up.px(a, fx - 1, fy,     c_main)
            up.px(a, fx,     fy - 1, c_main)

    # 6. Apply 1 px dark ink outline around the entire stone planter silhouette
    a = up.outline(a, "ink")

    # 7. Apply subtle ground contact shadow outside the ink outline (on bottom/right)
    a[shadow_mask & (a == 0)] = P["n2"]
    a[shadow_core & (a == P["n2"])] = P["n1"]

    return a


def main() -> None:
    a = draw()
    size = up.save(a, OUT / f"{NAME}.png")

    # Render review sheets on campus paver tone (n3)
    pave = up.RGB[P["n3"]]
    im = Image.new("RGBA", (size[0] + 24, size[1] + 24), pave + (255,))
    im.alpha_composite(up.to_rgba(a), (12, 12))
    im.save(HERE / "review_1x.png")
    im.resize((im.width * 4, im.height * 4), Image.NEAREST).save(HERE / "review_4x.png")

    meta = {
        "size": list(size),
        "body_w": BODY_W,
        "top_h": TOP_H,
        "wall_h": WALL_H,
        "offset": [-(BODY_W // 2 + PAD), -(TOP_H // 2 + PAD)],
        "capsule_radius": BODY_W // 2,
        "capsule_height": TOP_H + WALL_H,
    }
    (HERE / "planter_oval_v01_meta.json").write_text(json.dumps(meta, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(meta))


if __name__ == "__main__":
    main()
