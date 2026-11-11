"""Render every Phase 03 code-drawn asset from its spec and publish the runtime PNGs (deterministic).

    python tools/art/render_phase03_art.py            # render + publish + building drafts + manifests + TileSet + index
    python tools/art/render_phase03_art.py --check    # fail if a re-render would change any published byte

Art source: Agent Sprite Forge codeart2d (code-drawn, no image model). Specs are the editable sources:
  game/art_source/codeart/uit_ground_v01/uit_ground_v01.material.json   (autotile_build.py, seam-proven)
  game/art_source/codeart/<asset_id>/<asset_id>.pixelspec.json          (render_pixelspec.py)
Build folders (QA envelopes, review sheets) are recreated under game/art_source/codeart/<id>/build/.
Runtime copies go to game/assets/tiles/ and game/assets/campus/gate_demo/. Hand-edited PNGs must use a new
file name (e.g. _v02): this script overwrites only the files it publishes.
Set CODEART2D_DIR if the skill is not at ~/.claude/plugins/marketplaces/agent-sprite-forge/skills/codeart2d.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import shutil
import subprocess
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / 'game/art_source/codeart'
TILES_OUT = ROOT / 'game/assets/tiles'
PROPS_OUT = ROOT / 'game/assets/campus/gate_demo'
MANIFESTS = ROOT / 'docs/art/manifests'
PALETTE_DIR = ROOT / 'game/art_source/palettes'
SKILL = Path(os.environ.get('CODEART2D_DIR', Path.home() / '.claude/plugins/marketplaces/agent-sprite-forge/skills/codeart2d'))

# upl_core_v1 exactly as listed in docs/art/STYLE_GUIDE.md (tests/test_phase03_art.py compares them).
UPL_CORE_V1 = [
    ('outline', '#222034'), ('deep_shade', '#3f3f55'),
    ('neutral_1', '#696a6a'), ('neutral_2', '#9b9c91'), ('neutral_3', '#c7c7b3'), ('neutral_4', '#eee5cf'),
    ('vegetation_1', '#365b3d'), ('vegetation_2', '#527a49'), ('vegetation_3', '#71936b'), ('vegetation_4', '#a4bb72'),
    ('earth_1', '#674c3b'), ('earth_2', '#987051'), ('earth_3', '#c49a6c'), ('earth_4', '#dfbf8a'),
    ('cool_1', '#35566b'), ('cool_2', '#558999'), ('cool_3', '#8bbbc1'),
    ('warm_1', '#914b4b'), ('warm_2', '#c46c56'), ('warm_3', '#e5ac69'),
    ('skin_1', '#70483f'), ('skin_2', '#ad7560'), ('skin_3', '#d7a17d'), ('skin_4', '#f1c9a0'),
    # UIT brand ramp, owner-approved 2026-11-11: only for UIT-branded items (polo, UIT mark, card desk).
    ('uit_blue_1', '#0f2c96'), ('uit_blue_2', '#0954d3'), ('uit_blue_3', '#7fa0e6'),
]

TILESET_SPEC = 'uit_ground_v01'
TILE_SETS = {  # set id -> manifest description
    'uit_ground_wang_v01': 'Three-material Wang corner tileset (asphalt, pavement, grass): 81 corner keys x 4 variants, 16 px.',
    'uit_concrete_flat_v01': 'Flat concrete fill, 4 variants, 16 px.',
}
SPRITES = {  # asset id -> (kind, description, scene)
    'uit_tree_round_v01': ('prop', 'Round-canopy tree, 3/4 view, ground pivot at the trunk base.', 'game/scenes/campus/gate_demo/props/uit_tree_round.tscn'),
    'uit_tree_tall_v01': ('prop', 'Taller-canopy tree variant, 3/4 view, ground pivot at the trunk base.', 'game/scenes/campus/gate_demo/props/uit_tree_tall.tscn'),
    'uit_bollard_v01': ('prop', 'Generic bollard (not verified at UIT).', 'game/scenes/campus/gate_demo/props/uit_bollard.tscn'),
    'uit_planter_v01': ('prop', 'Generic concrete planter with shrub (illustrative).', 'game/scenes/campus/gate_demo/props/uit_planter.tscn'),
    'uit_bin_v01': ('prop', 'Generic waste bin (illustrative).', 'game/scenes/campus/gate_demo/props/uit_bin.tscn'),
    'uit_street_lamp_v01': ('prop', 'Street lamp placed on Phase 01 street_lamp_09; lamp design generic.', 'game/scenes/campus/gate_demo/props/uit_street_lamp.tscn'),
    'uit_scale_test_16x24': ('character', 'Scale-test mannequin 16x24 (style-guide test only, not a character).', 'game/scenes/campus/GatePixelArtDemo.tscn'),
    'uit_scale_test_16x32': ('character', 'Scale-test mannequin 16x32 (style-guide test only, not a character).', 'game/scenes/campus/GatePixelArtDemo.tscn'),
}
DISCLOSURE = 'Code-drawn with Agent Sprite Forge codeart2d (no image model), deterministic from the spec. Draft placeholder for Phase 03; replace with reviewed hand-made art before production.'


def run(cmd: list[str]) -> dict:
    env = dict(os.environ, PYTHONUTF8='1')
    proc = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, env=env)
    if proc.returncode != 0:
        sys.exit(f'error: {" ".join(cmd[:3])} failed:\n{proc.stdout}\n{proc.stderr}')
    return json.loads(proc.stdout.strip().splitlines()[-1])


def rel(p: Path) -> str:
    return p.relative_to(ROOT).as_posix()


def write_palettes() -> None:
    PALETTE_DIR.mkdir(parents=True, exist_ok=True)
    gpl = ['GIMP Palette', 'Name: upl_core_v1', 'Columns: 4', '#']
    for name, hx in UPL_CORE_V1:
        r, g, b = (int(hx[i:i + 2], 16) for i in (1, 3, 5))
        gpl.append(f'{r:3d} {g:3d} {b:3d}\t{name} {hx}')
    (PALETTE_DIR / 'upl_core_v1.gpl').write_text('\n'.join(gpl) + '\n', encoding='utf-8', newline='\n')
    (PALETTE_DIR / 'upl_core_v1.hex').write_text('\n'.join(hx[1:] for _, hx in UPL_CORE_V1) + '\n', encoding='utf-8', newline='\n')
    (PALETTE_DIR / 'upl_core_v1.json').write_text(json.dumps({'name': 'upl_core_v1', 'colors': [{'name': n, 'hex': h} for n, h in UPL_CORE_V1]}, indent=2) + '\n', encoding='utf-8', newline='\n')


def fresh(path: Path) -> Path:
    if path.exists():
        shutil.rmtree(path)
    return path


def manifest(asset_id: str, kind: str, description: str, files: list[dict], integration: list[str], provenance: str) -> None:
    """Create the per-asset manifest if missing; otherwise refresh only file dimensions (status/reviewer stay curated)."""
    path = MANIFESTS / f'{asset_id}.json'
    if path.exists():
        data = json.loads(path.read_text(encoding='utf-8'))
        by_path = {f['path']: f for f in files}
        for f in data['files']:
            if f['path'] in by_path:
                f['dimensions'] = by_path[f['path']]['dimensions']
    else:
        width = files[-1]['dimensions']['width'] if files else 16
        height = files[-1]['dimensions']['height'] if files else 16
        frame = files[-1]['dimensions'] if files else {'frame_width': 16, 'frame_height': 16}
        data = {
            'schema_version': 1, 'asset_id': asset_id, 'kind': kind, 'status': 'concept', 'description': description,
            'palette': 'upl_core_v1', 'tile_size': 16,
            'target': {'width': width, 'height': height, 'frame_width': frame['frame_width'], 'frame_height': frame['frame_height']},
            'campus_verified': False, 'provenance': provenance,
            'rights': 'Original code-drawn work created for this project (no third-party image input).',
            'reviewer': '', 'files': files, 'depends_on': [], 'integration': integration,
        }
    path.write_text(json.dumps(data, indent=2, ensure_ascii=False) + '\n', encoding='utf-8', newline='\n')


def png_entry(path: Path, role: str, frame: tuple[int, int] | None = None) -> dict:
    with Image.open(path) as im:
        w, h = im.size
        alpha = im.convert('RGBA').getchannel('A').getextrema()[0]
    fw, fh = frame or (w, h)
    return {'path': rel(path), 'role': role, 'dimensions': {'width': w, 'height': h, 'frame_width': fw, 'frame_height': fh}, 'transparency': alpha < 255}


def render_tiles() -> list[str]:
    spec = SRC / TILESET_SPEC / f'{TILESET_SPEC}.material.json'
    build = fresh(SRC / TILESET_SPEC / 'build')
    result = run([sys.executable, str(SKILL / 'scripts/autotile_build.py'), '--material-spec', rel(spec), '--output-dir', rel(build), '--preview-map', '24x16', '--strict-qc'])
    if result.get('status') != 'pass' or result.get('failed_checks'):
        sys.exit(f'error: tileset QA {result.get("status")} {result.get("failed_checks")}')
    TILES_OUT.mkdir(parents=True, exist_ok=True)
    published = []
    for set_id, description in TILE_SETS.items():
        dst = TILES_OUT / f'{set_id}.png'
        shutil.copyfile(build / f'{set_id}.png', dst)
        published.append(rel(dst))
        review = SRC / TILESET_SPEC / f'{set_id}_review.png'      # snake_case copy of the codeart review sheet
        shutil.copyfile(build / f'review-{set_id}.png', review)
        files = [png_entry(review, 'concept'), png_entry(dst, 'production', (16, 16))]
        manifest(set_id, 'tileset', description, files, ['game/assets/tiles/uit_campus_tileset_v01.tres'],
                 f'{DISCLOSURE} Spec: {rel(spec)}; seam proof and QA: {rel(build)}/autotile-qa.json.')
    return published


def render_sprites() -> list[str]:
    PROPS_OUT.mkdir(parents=True, exist_ok=True)
    published = []
    for asset_id, (kind, description, scene) in SPRITES.items():
        spec = SRC / asset_id / f'{asset_id}.pixelspec.json'
        build = fresh(SRC / asset_id / 'build')
        run([sys.executable, str(SKILL / 'scripts/render_pixelspec.py'), '--spec', rel(spec), '--output-dir', rel(build), '--preview-scale', '4', '--strict-qc'])
        frame = build / 'base/frames' / f'{asset_id}.png'
        dst = PROPS_OUT / f'{asset_id}.png'
        shutil.copyfile(frame, dst)
        published.append(rel(dst))
        anchor = json.loads(spec.read_text(encoding='utf-8'))['anchor_px']
        preview = SRC / asset_id / f'{asset_id}_preview_x4.png'   # snake_case copy of the codeart preview
        shutil.copyfile(build / 'preview-x4.png', preview)
        files = [png_entry(preview, 'concept'), png_entry(dst, 'production')]
        manifest(asset_id, kind, description, files, [scene],
                 f'{DISCLOSURE} Spec: {rel(spec)}; QA envelope: {rel(build)}/codeart-meta.json. Ground anchor (pivot) at canvas pixel {anchor[0]},{anchor[1]} = node origin.')
    return published


def digest(paths: list[str]) -> dict[str, str]:
    return {p: hashlib.sha256((ROOT / p).read_bytes()).hexdigest() for p in paths if (ROOT / p).exists()}


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument('--check', action='store_true', help='re-render and fail if any published file changes')
    args = ap.parse_args()
    if not (SKILL / 'scripts/autotile_build.py').exists():
        sys.exit(f'error: codeart2d skill not found at {SKILL}; set CODEART2D_DIR')
    buildings = sorted(p.relative_to(ROOT).as_posix() for p in (ROOT / 'game/assets/campus/buildings').glob('*_draft_v01.png'))
    targets = [rel(TILES_OUT / f'{s}.png') for s in TILE_SETS] + [rel(PROPS_OUT / f'{a}.png') for a in SPRITES] + ['game/assets/tiles/uit_campus_tileset_v01.tres', 'game/data/campus_3d/building_sprites.json'] + buildings
    before = digest(targets)
    write_palettes()
    published = render_tiles() + render_sprites()
    subprocess.run([sys.executable, str(ROOT / 'tools/art/render_building_drafts.py')], cwd=ROOT, check=True)
    run_tileset = subprocess.run([sys.executable, str(ROOT / 'tools/art/build_campus_tileset.py')], cwd=ROOT)
    if run_tileset.returncode:
        return run_tileset.returncode
    subprocess.run([sys.executable, str(ROOT / 'tools/art/build_asset_index.py')], cwd=ROOT, check=True)
    after = digest(targets)
    changed = sorted(p for p in after if before.get(p) != after[p])
    print(json.dumps({'published': published, 'changed': changed}, indent=2))
    if args.check and changed:
        print('error: re-render changed published files (non-deterministic or edited by hand)', file=sys.stderr)
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
