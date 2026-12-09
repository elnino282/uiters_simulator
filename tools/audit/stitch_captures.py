"""Phase 2 map audit: build the overview and the 4x copies from capture_campus_audit.gd output.

    python tools/audit/stitch_captures.py [docs/campus/audit/captures]

Reads capture.json (and capture_collision.json when present), pastes the 640x360 tiles at their world
rectangles, crops to the campus area and writes overview_1x.png, overview_collision_1x.png, half-size
previews, a labelled index of the points of interest and nearest-neighbour 4x copies of every point of
interest. Adds the Git commit and file hashes to the metadata so a capture can be reproduced and compared.
"""
import hashlib
import json
import subprocess
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]


def stitch(out: Path, meta: dict, tile_dir: str) -> Image.Image:
    ax, ay, aw, ah = meta['area']
    sheet = Image.new('RGBA', (int(aw), int(ah)))
    for t in meta['tiles']:
        x, y, _, _ = t['world_rect']
        sheet.paste(Image.open(out / tile_dir / t['file']).convert('RGBA'), (int(x - ax), int(y - ay)))
    return sheet


def main() -> None:
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / 'docs/campus/audit/captures'
    meta = json.loads((out / 'capture.json').read_text(encoding='utf-8'))
    overview = stitch(out, meta, 'tiles')
    overview.save(out / 'overview_1x.png')
    overview.resize((overview.width // 2, overview.height // 2), Image.NEAREST).save(out / 'overview_half.png')
    written = ['overview_1x.png', 'overview_half.png']
    collision_json = out / 'capture_collision.json'
    if collision_json.is_file():
        cmeta = json.loads(collision_json.read_text(encoding='utf-8'))
        coll = stitch(out, cmeta, 'tiles_collision')
        coll.save(out / 'overview_collision_1x.png')
        written.append('overview_collision_1x.png')
    for p in meta['poi']:
        img = Image.open(out / 'poi' / p['file'])
        name = p['file'].replace('_1x.png', '_4x.png')
        img.resize((img.width * 4, img.height * 4), Image.NEAREST).save(out / 'poi' / name)
        p['file_4x'] = name
    commit = subprocess.run(['git', 'rev-parse', 'HEAD'], cwd=ROOT, capture_output=True, text=True).stdout.strip()
    dirty = bool(subprocess.run(['git', 'status', '--porcelain', '--', 'game'], cwd=ROOT, capture_output=True, text=True).stdout.strip())
    meta['git_commit'] = commit
    meta['game_tree_dirty'] = dirty
    meta['overview'] = {'file': 'overview_1x.png', 'world_rect': meta['area'], 'px_per_world_px': 1}
    meta['sha256'] = {n: hashlib.sha256((out / n).read_bytes()).hexdigest() for n in written}
    (out / 'capture.json').write_text(json.dumps(meta, indent=2) + '\n', encoding='utf-8')
    print(f'overview {overview.size}, {len(meta["poi"])} points of interest, commit {commit[:7]}, dirty={dirty}')


if __name__ == '__main__':
    main()
