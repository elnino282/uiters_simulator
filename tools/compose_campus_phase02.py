"""Compose Phase 02 comparison images: Phase 01 top-down render vs the Godot 2D prototype capture.

Run after `godot --path game --script res://tests/tools/capture_campus_prototype.gd`.
Both images cover the same world rectangle (the Phase 01 image frame), so they align pixel-for-pixel
after scaling; no manual alignment is applied.
"""
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'docs/campus/phase02'
REFERENCE = ROOT / 'game/references/campus_3d/campus_topdown.png'
PROTOTYPE = OUT / 'prototype_full.png'


def main() -> None:
    proto = Image.open(PROTOTYPE).convert('RGBA')
    ref = Image.open(REFERENCE).convert('RGBA').resize(proto.size, Image.LANCZOS)
    backdrop = Image.new('RGBA', proto.size, (74, 74, 74, 255))
    ref_flat = Image.alpha_composite(backdrop, ref)
    w, h = proto.size
    side = Image.new('RGBA', (w * 2, h + 40), (24, 24, 24, 255))
    side.paste(ref_flat, (0, 40))
    side.paste(proto, (w, 40))
    draw = ImageDraw.Draw(side)
    draw.text((12, 12), 'Phase 01: campus_topdown.png (3D orthographic render)', fill='white')
    draw.text((w + 12, 12), 'Phase 02: Campus2DPrototype.tscn (Godot, same frame)', fill='white')
    side.convert('RGB').save(OUT / 'comparison_side_by_side.png', optimize=True)
    Image.blend(ref_flat, proto, 0.5).convert('RGB').save(OUT / 'comparison_blend.png', optimize=True)
    print('wrote', OUT / 'comparison_side_by_side.png', OUT / 'comparison_blend.png')


if __name__ == '__main__':
    main()
