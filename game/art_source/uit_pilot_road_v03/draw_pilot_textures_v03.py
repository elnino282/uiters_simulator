"""Generate Phase 2B.3A remastered Pilot Route ground tiles strictly in upl_core_v1.

Outputs:
  - game/assets/tiles/uit_asphalt_v03.png (128x128 seamless matte blue-slate tarmac)
  - game/assets/tiles/uit_paver_v03.png   (64x64 seamless warm stone running-bond pavers)
  - builds/visual-audit/phase-2b3a-road-remaster/04_geometry/textures_v03_review_{1x,4x}.png
"""

from __future__ import annotations

import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "game/art_source/_building_kit/codeart"))
from building_kit import upl_pixel  # noqa: E402


def build_asphalt_v03() -> np.ndarray:
    """128x128 calm blue-slate matte tarmac (upl_core_v1: ~93% ink2, restrained ink micro-pits & rare paired n1 aggregate)."""
    w, h = 128, 128
    a = upl_pixel.canvas(w, h)
    a[:, :] = upl_pixel.P["ink2"]

    rng = np.random.default_rng(20260303)

    # 1. Subtle low-frequency dark weathered grain in ink (#222034) - sparse 1-2 px organic micro-pits (~4% total),
    # spaced so no dense worm-rings or blotches form.
    pits = []
    for _ in range(380):
        px = int(rng.integers(0, w))
        py = int(rng.integers(0, h))
        if any(min(abs(px - ox), w - abs(px - ox)) ** 2 + min(abs(py - oy), h - abs(py - oy)) ** 2 < 20 for ox, oy in pits):
            continue
        pits.append((px, py))
        a[py, px] = upl_pixel.P["ink"]
        if rng.random() < 0.35:
            a[py, (px + 1) % w] = upl_pixel.P["ink"]

    # 2. Delicate sunlit quartz/stone aggregate flecks (1 px n1 always immediately UL of 1 px ink shadow),
    # blue-noise toroidal spacing >= 16 px apart so surface reads as calm fine-grain tarmac at 1x without glare.
    flecks = []
    for _ in range(220):
        fx = int(rng.integers(0, w))
        fy = int(rng.integers(0, h))
        if any(min(abs(fx - ox), w - abs(fx - ox)) ** 2 + min(abs(fy - oy), h - abs(fy - oy)) ** 2 < 225 for ox, oy in flecks):
            continue
        flecks.append((fx, fy))
        a[fy, fx] = upl_pixel.P["n1"]
        a[(fy + 1) % h, (fx + 1) % w] = upl_pixel.P["ink"]

    # Keep dark charcoal-slate cohesion (no cyan spots that read as glowing pixels at 1x).
    return a


def build_paver_v03() -> np.ndarray:
    """64x64 seamless architectural warm-stone running-bond pavers (16x16 staggered by 8 px; clean n2 grout, calm n3 face, tight UL n4 catchlights)."""
    w, h = 64, 64
    a = upl_pixel.canvas(w, h)
    a[:, :] = upl_pixel.P["n3"]

    n2 = upl_pixel.P["n2"]
    n3 = upl_pixel.P["n3"]
    n4 = upl_pixel.P["n4"]

    for cy_idx in range(4):
        y0 = cy_idx * 16
        # Bottom mortar joint on row y0 + 15
        a[(y0 + 15) % h, :] = n2
        shift = 8 if (cy_idx % 2 == 1) else 0
        for cx_idx in range(4):
            sx = (cx_idx * 16 + shift) % w
            # Left vertical mortar joint on column sx
            a[y0 : y0 + 16, sx] = n2

            # Occasional 2 px chamfer-softened mortar gap (handcrafted stone edge wear, zero dashed pattern)
            if (cy_idx * 2 + cx_idx) % 4 == 2:
                a[(y0 + 15) % h, (sx + 7) % w] = n3

            # Tight continuous upper-left stone chamfer highlight (4 px top, 3 px left -> subtle 3D light catch without grid noise)
            top_len = 3 + ((cx_idx + cy_idx) % 3)  # 3..5 px continuous, no dashes!
            left_len = 2 + ((cx_idx * 2 + cy_idx) % 2)  # 2..3 px continuous
            for dx in range(1, 1 + top_len):
                a[(y0 + 1) % h, (sx + dx) % w] = n4
            for dy in range(1, 1 + left_len):
                a[(y0 + dy) % h, (sx + 1) % w] = n4

            # Subtle single stone surface nuance on selected slabs only (zero checkerboard!)
            hsh = (cy_idx * 7 + cx_idx * 11) % 6
            if hsh == 1:
                a[(y0 + 9) % h, (sx + 10) % w] = n2
                a[(y0 + 9) % h, (sx + 11) % w] = n2
            elif hsh == 4:
                a[(y0 + 10) % h, (sx + 6) % w] = n4

    return a


def main() -> None:
    tiles_dir = ROOT / "game/assets/tiles"
    asph_path = tiles_dir / "uit_asphalt_v03.png"
    paver_path = tiles_dir / "uit_paver_v03.png"

    a_arr = build_asphalt_v03()
    p_arr = build_paver_v03()

    asph_sz = upl_pixel.save(a_arr, asph_path)
    paver_sz = upl_pixel.save(p_arr, paver_path)
    print(f"Saved {asph_path.name}: {asph_sz}, upl_core_v1 exact")
    print(f"Saved {paver_path.name}: {paver_sz}, upl_core_v1 exact")

    asph_im = Image.open(asph_path).convert("RGB")
    paver_im = Image.open(paver_path).convert("RGB")
    grass_im = Image.open(tiles_dir / "uit_grass_v02.png").convert("RGB")
    asph_v02 = Image.open(tiles_dir / "uit_asphalt_v02.png").convert("RGB")
    paver_v02 = Image.open(tiles_dir / "uit_paver_v02.png").convert("RGB")

    sheet_1x = Image.new("RGB", (272, 160), (34, 32, 52))
    dr = ImageDraw.Draw(sheet_1x)
    for x0, is_new in [(0, False), (144, True)]:
        cur_p = paver_im if is_new else paver_v02
        cur_a = asph_im if is_new else asph_v02
        for ty in range(0, 160, 64):
            for tx in range(0, 128, 64):
                sheet_1x.paste(grass_im, (x0 + tx, ty))
        # sidewalk region y=40..88 (aligned to modulo 16 -> y=48 is clean course boundary!)
        for tx in range(0, 128, 64):
            sheet_1x.paste(cur_p.crop((0, 0, 64, 48)), (x0 + tx, 40))
        if is_new:
            sheet_1x.paste(cur_a.crop((0, 0, 128, 72)), (x0, 88))
        else:
            for tx in range(0, 128, 64):
                sheet_1x.paste(cur_a, (x0 + tx, 88))
                sheet_1x.paste(cur_a.crop((0, 0, 64, 8)), (x0 + tx, 152))

        if not is_new:
            dr.line([(x0, 40), (x0 + 127, 40)], fill=(34, 32, 52), width=1)
            dr.line([(x0, 84), (x0 + 127, 84)], fill=(34, 32, 52), width=2)
        else:
            dr.rectangle([x0, 39, x0 + 127, 40], fill=upl_pixel.RGB[upl_pixel.P["veg1"]])
            dr.rectangle([x0, 41, x0 + 127, 41], fill=upl_pixel.RGB[upl_pixel.P["n2"]])
            dr.rectangle([x0, 84, x0 + 127, 84], fill=upl_pixel.RGB[upl_pixel.P["n4"]])
            dr.rectangle([x0, 85, x0 + 127, 86], fill=upl_pixel.RGB[upl_pixel.P["n2"]])
            for jx in range(8, 128, 24):
                dr.line([(x0 + jx, 84), (x0 + jx, 86)], fill=upl_pixel.RGB[upl_pixel.P["n1"]], width=1)
            dr.rectangle([x0, 87, x0 + 127, 87], fill=upl_pixel.RGB[upl_pixel.P["ink"]])

    out_dir = ROOT / "builds/visual-audit/phase-2b3a-road-remaster/04_geometry"
    out_dir.mkdir(parents=True, exist_ok=True)
    sheet_1x.save(out_dir / "textures_v03_review_1x.png")
    sheet_4x = sheet_1x.resize((sheet_1x.width * 4, sheet_1x.height * 4), Image.NEAREST)
    sheet_4x.save(out_dir / "textures_v03_review_4x.png")
    print("Updated texture review plates in", out_dir)


if __name__ == "__main__":
    main()
