"""Code-drawn 3/4 building drafts for the full pixel-art campus (deterministic; no image model).

For each confirmed building in game/data/campus_3d/campus_layout.json:
  * the ground footprint is converted into the campus pixel frame (same conversion as
    game/data/campus_3d/gate_demo_conversion.tres: 256 px/unit, origin gate A, rotation -136.3398 deg),
  * floors = round(3D height / 0.1477 units), facade height H = floors x 32 px (STYLE_GUIDE "32 px per storey"),
  * roof = footprint shifted up by H, facade = footprint swept up 0..H minus the roof,
  * shading: light from the upper-left, floor slabs every 32 px, window bands, 1 px #222034 outline.

Outputs (all draft placeholders, upl_core_v1 only, binary alpha):
  game/assets/campus/buildings/<building_id>_draft_v01.png
  game/data/campus_3d/building_sprites.json   pivot (front-most footprint point) + texture offset per building
  docs/art/manifests/<building_id>_draft_v01.json (created if missing)

    python tools/art/render_building_drafts.py
"""
from __future__ import annotations

import json
import math
import re
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
LAYOUT = ROOT / 'game/data/campus_3d/campus_layout.json'
CONFIG = ROOT / 'game/data/campus_3d/gate_demo_conversion.tres'
OUT_DIR = ROOT / 'game/assets/campus/buildings'
SPRITES_JSON = ROOT / 'game/data/campus_3d/building_sprites.json'
MANIFESTS = ROOT / 'docs/art/manifests'
SCENE = 'game/scenes/campus/CampusPixelArt.tscn'

FLOOR_PX = 32
UNITS_PER_FLOOR = 0.1477   # Tòa E: 1.772 units / 12 floors (site content); matches B 9, A/C 3, Nhà ăn 2
MARGIN = 2

OUTLINE = (0x22, 0x20, 0x34)
ROOF_LIGHT, ROOF, ROOF_SHADE = (0xee, 0xe5, 0xcf), (0xc7, 0xc7, 0xb3), (0x9b, 0x9c, 0x91)
WALL_LIT, WALL_SHADE, SLAB, BASE = (0xc7, 0xc7, 0xb3), (0x9b, 0x9c, 0x91), (0x69, 0x6a, 0x6a), (0x3f, 0x3f, 0x55)
GLASS, GLASS_HI, GLASS_SHADE = (0x55, 0x89, 0x99), (0x8b, 0xbb, 0xc1), (0x35, 0x56, 0x6b)


def read_config() -> tuple[float, float, float, float]:
    text = CONFIG.read_text(encoding='utf-8')
    ppu = float(re.search(r'pixels_per_unit = ([-\d.]+)', text).group(1))
    ox, oz = (float(v) for v in re.search(r'custom_origin_xz = Vector2\(([-\d.]+), ([-\d.]+)\)', text).groups())
    rot = math.radians(float(re.search(r'rotation_degrees = ([-\d.]+)', text).group(1)))
    return ppu, ox, oz, rot


def converter():
    ppu, ox, oz, rot = read_config()
    c, s = math.cos(rot), math.sin(rot)

    def to2d(x: float, z: float) -> tuple[float, float]:
        px, py = (x - ox) * ppu, (z - oz) * ppu
        return (px * c - py * s, px * s + py * c)
    return to2d


def render(rec: dict, to2d) -> tuple[Image.Image, dict]:
    polys = [([to2d(*p) for p in poly['outer']], [[to2d(*p) for p in h] for h in poly['holes']]) for poly in rec['footprint']['polygons']]
    xs = [p[0] for outer, _ in polys for p in outer]
    ys = [p[1] for outer, _ in polys for p in outer]
    height = rec['worldBounds']['max'][1] - rec['worldBounds']['min'][1]
    floors = max(1, round(height / UNITS_PER_FLOOR))
    H = floors * FLOOR_PX
    x0 = math.floor(min(xs)) - MARGIN
    y0 = math.floor(min(ys)) - H - MARGIN
    w = math.ceil(max(xs)) + MARGIN - x0 + 1
    h = math.ceil(max(ys)) + MARGIN - y0 + 1
    mask = Image.new('1', (w, h), 0)
    draw = ImageDraw.Draw(mask)
    for outer, holes in polys:
        draw.polygon([(x - x0, y - y0) for x, y in outer], fill=1)
        for hole in holes:
            draw.polygon([(x - x0, y - y0) for x, y in hole], fill=0)
    F = np.array(mask, dtype=bool)
    # Sweep: S[y] = any(F[y .. y+H]) (footprint extruded upward by H); roof R[y] = F[y+H].
    c = np.vstack([np.zeros((1, w), int), np.cumsum(F, axis=0)])
    idx = np.arange(h)
    hi = np.minimum(idx + H, h - 1) + 1
    S = (c[hi] - c[idx]) > 0
    R = np.zeros_like(F)
    R[:h - H] = F[H:]
    facade = S & ~R
    img = np.zeros((h, w, 4), np.uint8)

    def paint(m, rgb):
        img[m, :3] = rgb
        img[m, 3] = 255
    # Facade: per column and per contiguous run, measure height above that run's ground line.
    for x in range(w):
        col = facade[:, x]
        y = 0
        while y < h:
            if not col[y]:
                y += 1
                continue
            start = y
            while y < h and col[y]:
                y += 1
            bottom = y - 1
            # Face orientation from the neighbouring columns' ground lines: rising to the right = lit.
            def ground(xx):
                if xx < 0 or xx >= w:
                    return bottom
                run = np.nonzero(facade[start:bottom + 3, xx])[0]
                return start + run[-1] if run.size else bottom
            slope = ground(x + 1) - ground(x - 1)
            lit = slope >= -1
            for yy in range(start, bottom + 1):
                level = bottom - yy
                ly = level % FLOOR_PX
                wall = WALL_LIT if lit else WALL_SHADE
                rgb = wall
                if level < 2:
                    rgb = BASE
                elif ly == FLOOR_PX - 1 or ly == 0:
                    rgb = SLAB
                elif 10 <= ly <= 22 and (x + x0) % 8 in (2, 3, 4, 5):
                    rgb = (GLASS_HI if ly == 22 else GLASS) if lit else GLASS_SHADE
                img[yy, x, :3] = rgb
                img[yy, x, 3] = 255
    # Roof with a 1 px rim: light on the top/left edge, shade on the bottom/right edge.
    paint(R, ROOF)
    up = np.zeros_like(R); up[1:] = R[:-1]
    left = np.zeros_like(R); left[:, 1:] = R[:, :-1]
    down = np.zeros_like(R); down[:-1] = R[1:]
    right = np.zeros_like(R); right[:, :-1] = R[:, 1:]
    paint(R & (~up | ~left), ROOF_LIGHT)
    paint(R & (~down | ~right), ROOF_SHADE)
    # Outline around the whole silhouette.
    solid = img[:, :, 3] == 255
    ring = np.zeros_like(solid)
    ring[1:] |= solid[:-1]; ring[:-1] |= solid[1:]; ring[:, 1:] |= solid[:, :-1]; ring[:, :-1] |= solid[:, 1:]
    ring &= ~solid
    img[ring, :3] = OUTLINE
    img[ring, 3] = 255
    pivot = (round((min(xs) + max(xs)) / 2), round(max(ys)))
    info = {
        'id': rec['id'], 'name': rec['name'], 'floors': floors, 'facade_px': H,
        'pivot': list(pivot), 'offset': [x0 - pivot[0], y0 - pivot[1]], 'size': [w, h],
        'texture': f'res://assets/campus/buildings/{rec["id"]}_draft_v01.png',
        'height_units': round(height, 4),
    }
    return Image.fromarray(img, 'RGBA'), info


def manifest(info: dict, png: Path) -> None:
    asset_id = f'{info["id"]}_draft_v01'
    path = MANIFESTS / f'{asset_id}.json'
    if path.exists():
        return
    w, h = info['size']
    data = {
        'schema_version': 1, 'asset_id': asset_id, 'kind': 'building', 'status': 'concept',
        'description': f'Code-drawn 3/4 draft of {info["name"]} from its Phase 01 ground footprint: {info["floors"]} floors x {FLOOR_PX} px facade. Generic facade, no real detail; replace with reviewed hand-made art.',
        'palette': 'upl_core_v1', 'tile_size': 16,
        'target': {'width': w, 'height': h, 'frame_width': w, 'frame_height': h},
        'campus_verified': False,
        'provenance': f'Code-drawn by tools/art/render_building_drafts.py (no image model), deterministic. Footprint from game/data/campus_3d/campus_layout.json ({info["id"]}); floors estimated from the 3D height ({info["height_units"]} units / {UNITS_PER_FLOOR}). Pivot (front-most footprint point) and offset in game/data/campus_3d/building_sprites.json.',
        'rights': 'Original code-drawn work created for this project (no third-party image input).',
        'reviewer': '',
        'files': [{'path': png.relative_to(ROOT).as_posix(), 'role': 'production', 'dimensions': {'width': w, 'height': h, 'frame_width': w, 'frame_height': h}, 'transparency': True}],
        'depends_on': [], 'integration': [SCENE],
    }
    path.write_text(json.dumps(data, indent=2, ensure_ascii=False) + '\n', encoding='utf-8', newline='\n')


def main() -> None:
    layout = json.loads(LAYOUT.read_text(encoding='utf-8'))
    to2d = converter()
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    sprites = []
    for rec in sorted((r for r in layout['records'] if r['category'] == 'building'), key=lambda r: r['id']):
        image, info = render(rec, to2d)
        png = OUT_DIR / f'{rec["id"]}_draft_v01.png'
        image.save(png, optimize=False)
        manifest(info, png)
        sprites.append(info)
        print(f'{rec["id"]}: {info["floors"]} floors, {info["size"][0]}x{info["size"][1]} px, pivot {info["pivot"]}')
    SPRITES_JSON.write_text(json.dumps({'generated_by': 'tools/art/render_building_drafts.py', 'floor_px': FLOOR_PX, 'units_per_floor': UNITS_PER_FLOOR, 'buildings': sprites}, indent=2, ensure_ascii=False) + '\n', encoding='utf-8', newline='\n')


if __name__ == '__main__':
    main()
