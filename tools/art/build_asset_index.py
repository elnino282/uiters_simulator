"""Generate docs/art/ASSET_MANIFEST.json, a read-only index of every art asset.

The per-asset manifests in docs/art/manifests/<asset_id>.json stay the validated source of truth
(tools/validate_repo.py). This index flattens them into the fields Phase 03 tracks and maps the pipeline
statuses onto the art statuses:

    planned -> missing     reference -> reference_ready     concept -> draft
    review  -> review      approved / integrated -> approved

Pivots are read from the smallest scene that uses the texture: the node origin is the ground pivot, so the
pivot in texture pixels is -Sprite2D.position / scale - Sprite2D.offset.

    python tools/art/build_asset_index.py           # write
    python tools/art/build_asset_index.py --check   # fail if the index is stale
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
MANIFESTS = ROOT / 'docs/art/manifests'
OUT = ROOT / 'docs/art/ASSET_MANIFEST.json'
ART_STATUS = {'planned': 'missing', 'reference': 'reference_ready', 'concept': 'draft', 'review': 'review', 'approved': 'approved', 'integrated': 'approved'}
REVIEW_STATUS = {'planned': 'not_started', 'reference': 'not_started', 'concept': 'not_reviewed', 'review': 'in_review', 'approved': 'approved', 'integrated': 'approved'}
CATEGORY = {'tileset': 'terrain', 'building': 'architecture', 'prop': 'prop', 'character': 'character', 'ui': 'ui', 'effect': 'effect'}


def pivot_from_scene(scene: str, texture: str | None) -> dict | None:
    path = ROOT / scene
    if not path.exists() or not texture:
        return None
    text = path.read_text(encoding='utf-8')
    res = texture.replace('game/', 'res://', 1)
    ext = re.search(r'\[ext_resource type="Texture2D"[^\]]*path="%s"[^\]]*id="([^"]+)"\]' % re.escape(res), text)
    if not ext:
        return None
    use = text.find(f'texture = ExtResource("{ext.group(1)}")')
    if use < 0:
        return None
    # The [node ...] block that uses the texture.
    start = text.rfind('[node', 0, use)
    end = text.find('\n[', use)
    seg = text[start:end if end >= 0 else len(text)]
    off = re.search(r'offset = Vector2\(([-\d.]+), ([-\d.]+)\)', seg)
    sc = re.search(r'scale = Vector2\(([-\d.]+), ([-\d.]+)\)', seg)
    if not off:
        return None
    # A sprite directly under the piece root may shift the pivot with `position` (fence_segment.tscn);
    # deeper sprites are placed inside a group, so their position is placement, not pivot.
    pos = re.search(r'(?m)^position = Vector2\(([-\d.]+), ([-\d.]+)\)', seg) if 'parent="."' in seg.split('\n', 1)[0] else None
    px, py = (float(pos.group(1)), float(pos.group(2))) if pos else (0.0, 0.0)
    sx, sy = (float(sc.group(1)), float(sc.group(2))) if sc else (1.0, 1.0)
    # Texture pixel under the node origin: origin = position + scale * (offset + pivot)  ->  pivot = -position/scale - offset
    return {'x': -px / sx - float(off.group(1)) + 0.0, 'y': -py / sy - float(off.group(2)) + 0.0, 'units': 'texture px', 'scene_scale': [sx, sy],
            'meaning': 'ground pivot = node origin (bottom centre); Y-sort uses this point'}


def entry(m: dict) -> dict:
    files = m['files']
    production = [f for f in files if f['role'] == 'production']
    concept = [f for f in files if f['role'] == 'concept']
    reference = [f for f in files if f['role'] == 'reference']
    spec = re.search(r'Spec: ([^;\s]+)', m['provenance'])
    source = spec.group(1) if spec else (concept[0]['path'] if concept else None)
    exported = production[0]['path'] if production else None
    pivot = None
    if exported:
        # Prefer the smallest scene that uses the texture (a single piece, not a composite assembly).
        res = exported.replace('game/', 'res://', 1)
        scenes = [s for s in (ROOT / 'game/scenes').rglob('*.tscn') if res in s.read_text(encoding='utf-8')]
        for scene in sorted(scenes, key=lambda s: (s.stat().st_size, s.as_posix())):
            pivot = pivot_from_scene(scene.relative_to(ROOT).as_posix(), exported)
            if pivot:
                pivot['scene'] = scene.relative_to(ROOT).as_posix()
                break
    if m['kind'] == 'tileset':
        pivot = {'x': 0, 'y': 0, 'units': 'tile', 'meaning': '16x16 grid cell; TileMapLayer places tiles by cell'}
    return {
        'id': m['asset_id'],
        'category': CATEGORY.get(m['kind'], m['kind']),
        'description': m['description'],
        'source_refs': {'depends_on': m['depends_on'], 'reference_files': [f['path'] for f in reference], 'provenance': m['provenance']},
        'editable_source': source,
        'exported_png': exported,
        'expected_size': {'width': m['target']['width'], 'height': m['target']['height'], 'frame_width': m['target']['frame_width'], 'frame_height': m['target']['frame_height']},
        'pivot': pivot,
        'godot_scenes': m['integration'],
        'art_status': ART_STATUS[m['status']],
        'review_status': REVIEW_STATUS[m['status']],
        'reviewer': m['reviewer'],
        'rights': m['rights'],
        'campus_verified': m['campus_verified'],
        'pipeline_status': m['status'],
        'manifest': f'docs/art/manifests/{m["asset_id"]}.json',
    }


def build() -> str:
    manifests = [json.loads(p.read_text(encoding='utf-8')) for p in sorted(MANIFESTS.glob('*.json'))]
    assets = [entry(m) for m in sorted(manifests, key=lambda m: m['asset_id'])]
    counts: dict[str, int] = {}
    for a in assets:
        counts[a['art_status']] = counts.get(a['art_status'], 0) + 1
    doc = {
        'schema': 'upl.asset_index.v1',
        'generated_by': 'tools/art/build_asset_index.py (do not edit; edit docs/art/manifests/*.json)',
        'statuses': {'art_status': ['missing', 'reference_ready', 'draft', 'review', 'approved'], 'mapping_from_pipeline': ART_STATUS},
        'counts': dict(sorted(counts.items())),
        'assets': assets,
    }
    return json.dumps(doc, indent=2, ensure_ascii=False) + '\n'


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument('--check', action='store_true')
    args = ap.parse_args()
    text = build()
    if args.check:
        if not OUT.exists() or OUT.read_text(encoding='utf-8') != text:
            print('error: docs/art/ASSET_MANIFEST.json is stale; run python tools/art/build_asset_index.py', file=sys.stderr)
            return 1
        print('ASSET_MANIFEST.json up to date')
        return 0
    OUT.write_text(text, encoding='utf-8', newline='\n')
    print('wrote', OUT.relative_to(ROOT).as_posix())
    return 0


if __name__ == '__main__':
    sys.exit(main())
