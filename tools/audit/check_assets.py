"""Phase 2 map audit: palette, alpha, size and import checks for every campus runtime image.

    python tools/audit/check_assets.py [--json docs/campus/audit/data/asset_checks.json]

For each PNG under game/assets/campus and game/assets/tiles: size, whether every opaque pixel is an
upl_core_v1 colour, whether alpha is binary (0 or 255), and whether the .import file keeps lossless
compression and no mipmaps. Also reports which images are referenced by the main scene tree. Read-only
apart from the optional JSON report; exits 0 always (it is an audit, not a gate).
"""
import json
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
ASSETS = [ROOT / 'game/assets/campus', ROOT / 'game/assets/tiles']
SCENES = ['game/scenes/main/main.tscn', 'game/scenes/campus/CampusPixelArt.tscn', 'game/scenes/world', 'game/scenes/campus/gate_demo', 'game/scenes/props']


def palette() -> np.ndarray:
    data = json.loads((ROOT / 'game/art_source/palettes/upl_core_v1.json').read_text(encoding='utf-8'))
    return np.array([[int(c['hex'][i:i + 2], 16) for i in (1, 3, 5)] for c in data['colors']], dtype=np.uint8)


def referenced() -> set:
    text = ''
    for s in SCENES:
        p = ROOT / s
        files = [p] if p.is_file() else sorted(p.rglob('*.tscn')) + sorted(p.rglob('*.tres')) if p.exists() else []
        text += ''.join(f.read_text(encoding='utf-8', errors='replace') for f in files)
    text += (ROOT / 'game/assets/tiles/uit_campus_tileset_v01.tres').read_text(encoding='utf-8', errors='replace')
    return set(re.findall(r'res://(assets/[^"]+\.png)', text))


def main() -> None:
    pal = palette()
    keys = {tuple(c) for c in pal.tolist()}
    used = referenced()
    rows = []
    for base in ASSETS:
        for png in sorted(base.rglob('*.png')):
            rel = png.relative_to(ROOT / 'game').as_posix()
            a = np.array(Image.open(png).convert('RGBA'))
            alpha = a[..., 3]
            soft = int(((alpha > 0) & (alpha < 255)).sum())
            opaque = a[alpha == 255][:, :3]
            colours = {tuple(c) for c in np.unique(opaque, axis=0).tolist()} if opaque.size else set()
            off = colours - keys
            off_px = int(sum((opaque == np.array(c, dtype=np.uint8)).all(axis=1).sum() for c in list(off)[:64])) if off else 0
            imp = png.with_suffix('.png.import')
            itext = imp.read_text(encoding='utf-8') if imp.is_file() else ''
            rows.append({
                'file': rel, 'size': [int(a.shape[1]), int(a.shape[0])], 'colours': len(colours),
                'off_palette_colours': len(off), 'off_palette_px': off_px, 'soft_alpha_px': soft,
                'opaque_px': int((alpha == 255).sum()),
                'import_lossless_no_mipmaps': ('compress/mode=0' in itext and 'mipmaps/generate=false' in itext) if itext else None,
                'used_in_scenes': rel in used,
            })
    bad_pal = [r for r in rows if r['off_palette_colours']]
    bad_alpha = [r for r in rows if r['soft_alpha_px']]
    bad_imp = [r for r in rows if r['import_lossless_no_mipmaps'] is False]
    unused = [r for r in rows if not r['used_in_scenes']]
    print(f'{len(rows)} images; off-palette {len(bad_pal)}; soft alpha {len(bad_alpha)}; import issues {len(bad_imp)}; not referenced by scenes {len(unused)}')
    for title, group, key in (('OFF PALETTE', bad_pal, 'off_palette_colours'), ('SOFT ALPHA', bad_alpha, 'soft_alpha_px')):
        for r in group:
            print(f'  {title}: {r["file"]} {r["size"]} {key}={r[key]} off_px={r["off_palette_px"]} used={r["used_in_scenes"]}')
    for r in bad_imp:
        print(f'  IMPORT: {r["file"]}')
    for r in unused:
        print(f'  UNUSED: {r["file"]}')
    if '--json' in sys.argv:
        out = ROOT / sys.argv[sys.argv.index('--json') + 1]
        out.parent.mkdir(parents=True, exist_ok=True)
        out.write_text(json.dumps(rows, indent=1) + '\n', encoding='utf-8')


if __name__ == '__main__':
    main()
