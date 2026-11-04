"""Write the Phase 03 PixelSpec sources (code-drawn, deterministic; no image model).

Each sprite is drawn from simple shapes with fixed rules (light from the upper-left, upl_core_v1 colours)
and stored as an editable PixelSpec JSON in game/art_source/codeart/<asset_id>/. Edit the JSON rows by
hand, or change this script and re-run it; render with tools/art/render_phase03_art.py.
"""
from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'game/art_source/codeart'

# upl_core_v1 (docs/art/STYLE_GUIDE.md), one character per colour.
C = {
    'k': '#222034', 'K': '#3f3f55',
    'n': '#696a6a', 'N': '#9b9c91', 'p': '#c7c7b3', 'P': '#eee5cf',
    'd': '#365b3d', 'm': '#527a49', 'l': '#71936b', 'h': '#a4bb72',
    'e': '#674c3b', 'E': '#987051', 'f': '#c49a6c', 'F': '#dfbf8a',
    'c': '#35566b', 'C': '#558999', 'g': '#8bbbc1',
    'r': '#914b4b', 'R': '#c46c56', 'y': '#e5ac69',
    's': '#70483f', 'S': '#ad7560', 't': '#d7a17d', 'T': '#f1c9a0',
}


def grid(w: int, h: int) -> list[list[str]]:
    return [['.'] * w for _ in range(h)]


def rect(g: list[list[str]], x0: int, y0: int, x1: int, y1: int, ch: str) -> None:
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            g[y][x] = ch


def spec(name: str, canvas: tuple[int, int], anchor: tuple[int, int], g: list[list[str]], note: str) -> dict:
    used = sorted({ch for row in g for ch in row if ch != '.'} | {'k'})
    return {
        'schema': 'codeart2d.pixelspec.v1',
        'name': name,
        'canvas': list(canvas),
        'anchor_px': list(anchor),
        'palette': {k: C[k] for k in used},
        'outline': {'mode': 'solid', 'color': 'k'},
        'layers': [{'name': 'body', 'origin': [0, 0], 'rows': [''.join(r) for r in g]}],
        '_note': note,
    }


def tree(name: str, blobs: list[tuple[float, float, float]], trunk_top: int, w: int = 32, h: int = 48) -> dict:
    """Canopy = union of discs shaded by a light vector from the upper-left; trunk below."""
    g = grid(w, h)
    cx = w // 2
    rect(g, cx - 2, trunk_top, cx + 1, h - 2, 'E')   # trunk, lit left
    rect(g, cx, trunk_top, cx + 1, h - 2, 'e')       # shaded right
    rect(g, cx - 3, h - 2, cx + 2, h - 2, 'e')       # root flare on the ground line
    lx, ly = -0.62, -0.78
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            best = None
            for bx, by, br in blobs:
                dx, dy = (x + 0.5 - bx) / br, (y + 0.5 - by) / br
                if dx * dx + dy * dy <= 1.0:
                    shade = dx * lx + dy * ly
                    best = shade if best is None else max(best, shade)
            if best is None:
                continue
            v = best + ((x * 7 + y * 13) % 5 - 2) * 0.06   # deterministic leaf texture
            g[y][x] = 'h' if v > 0.55 else 'l' if v > 0.15 else 'm' if v > -0.45 else 'd'
    return spec(name, (w, h), (cx, h - 1), g,
                'Code-drawn tree. Placement near the gate is illustrative: there are no tree records near gate A.')


def bollard() -> dict:
    g = grid(8, 16)
    rect(g, 2, 3, 5, 14, 'N'); rect(g, 4, 3, 5, 14, 'n')
    rect(g, 2, 2, 5, 2, 'P'); rect(g, 2, 6, 5, 7, 'y'); rect(g, 4, 6, 5, 7, 'R')
    return spec('uit_bollard_v01', (8, 16), (4, 15), g, 'Generic concrete bollard; not verified at UIT.')


def planter() -> dict:
    g = grid(24, 18)
    for y in range(1, 9):                       # shrub mound
        for x in range(2, 22):
            dx, dy = (x + 0.5 - 12) / 10, (y + 0.5 - 9) / 8
            if dx * dx + dy * dy <= 1:
                v = -dx * 0.6 - dy * 0.8 + ((x * 5 + y * 3) % 4 - 1.5) * 0.08
                g[y][x] = 'h' if v > 0.6 else 'l' if v > 0.2 else 'm' if v > -0.3 else 'd'
    rect(g, 1, 9, 22, 10, 'P')                  # rim (top face)
    rect(g, 1, 11, 22, 16, 'p')                 # front face
    rect(g, 1, 16, 22, 16, 'N')
    for x in (6, 12, 18):
        g[13][x] = 'N'
    return spec('uit_planter_v01', (24, 18), (12, 17), g, 'Generic concrete planter with a shrub; illustrative dressing.')


def waste_bin() -> dict:
    g = grid(12, 16)
    rect(g, 2, 3, 9, 4, 'g')                    # lid
    rect(g, 2, 5, 9, 14, 'C'); rect(g, 7, 5, 9, 14, 'c')
    rect(g, 3, 7, 6, 7, 'g')
    return spec('uit_bin_v01', (12, 16), (6, 15), g, 'Generic waste bin; illustrative dressing.')


def street_lamp() -> dict:
    g = grid(16, 64)
    rect(g, 7, 8, 8, 61, 'n'); rect(g, 7, 8, 7, 61, 'N')          # pole
    rect(g, 5, 59, 10, 62, 'K'); rect(g, 5, 59, 7, 62, 'n')       # base
    rect(g, 3, 4, 12, 5, 'K')                                     # head housing
    rect(g, 4, 6, 11, 7, 'P'); rect(g, 4, 6, 6, 6, 'y')           # lens with warm glint
    return spec('uit_street_lamp_v01', (16, 64), (8, 63), g,
                'Street lamp. Position comes from Phase 01 street_lamp_09; the 3D lamp is 0.325 units tall '
                '(83 px at 256 px/unit), the sprite is 64 px (gameplay-scaled). Lamp design is generic.')


def figure(h: int) -> dict:
    """Neutral scale mannequin facing the camera, feet at the bottom centre."""
    w = 16
    g = grid(w, h)
    head = 7 if h == 24 else 9
    top = 1
    rect(g, 5, top, 10, top + head - 1, 't'); rect(g, 5, top, 10, top + 1, 's')        # head and hair
    rect(g, 9, top + 2, 10, top + head - 1, 'S')
    body_top = top + head
    legs = (h - 2 - body_top) // 2
    rect(g, 4, body_top, 11, body_top + legs, 'C'); rect(g, 9, body_top, 11, body_top + legs, 'c')   # torso
    rect(g, 5, body_top + legs + 1, 7, h - 2, 'K'); rect(g, 8, body_top + legs + 1, 10, h - 2, 'n')  # legs
    return spec(f'uit_scale_test_16x{h}', (w, h), (8, h - 1), g,
                f'Scale-test mannequin 16x{h} for the style guide; not a character asset.')


SPECS = {
    'uit_tree_round_v01': tree('uit_tree_round_v01', [(16, 15, 11), (9, 20, 7.5), (23, 20, 7.5), (16, 24, 8)], 30),
    'uit_tree_tall_v01': tree('uit_tree_tall_v01', [(16, 11, 8), (11, 18, 7), (21, 18, 7), (16, 23, 8)], 30),
    'uit_bollard_v01': bollard(),
    'uit_planter_v01': planter(),
    'uit_bin_v01': waste_bin(),
    'uit_street_lamp_v01': street_lamp(),
    'uit_scale_test_16x24': figure(24),
    'uit_scale_test_16x32': figure(32),
}


def main() -> None:
    for asset_id, data in SPECS.items():
        d = OUT / asset_id
        d.mkdir(parents=True, exist_ok=True)
        note = data.pop('_note')
        (d / f'{asset_id}.pixelspec.json').write_text(json.dumps(data, indent=2) + '\n', encoding='utf-8', newline='\n')
        (d / 'NOTE.md').write_text(f'# {asset_id}\n\nCode-drawn (codeart2d PixelSpec), no image model. Status: draft.\n\n{note}\n',
                                   encoding='utf-8', newline='\n')
        print('wrote', d.relative_to(ROOT) / f'{asset_id}.pixelspec.json')


if __name__ == '__main__':
    main()
