"""Validate approved sprites and export deterministic half-size runtime copies.

No generation, drawing, recoloring or source-file mutation.
"""
from pathlib import Path
import hashlib
import json
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'game/art_source/uit_fence_review_v1/review'
DEST = ROOT / 'game/assets/campus/fence'
REPORT = ROOT / 'game/art_source/uit_fence_review_v1/integration_qa.json'


def inspect(path, expected):
    im = Image.open(path)
    assert im.mode == 'RGBA', f'{path}: RGBA required'
    assert im.size == expected, f'{path}: unexpected size {im.size}'
    a = np.array(im)
    assert set(np.unique(a[:,:,3])) == {0, 255}, f'{path}: binary transparency required'
    return im, {'size': list(im.size), 'sha256': hashlib.sha256(path.read_bytes()).hexdigest(),
                'partial_alpha_pixels': int(((a[:,:,3]>0)&(a[:,:,3]<255)).sum()),
                'transparent_pixels': int((a[:,:,3]==0).sum())}


def main():
    DEST.mkdir(parents=True, exist_ok=True)
    report = {'source': {}, 'runtime': {}, 'generation': False, 'runtime_scale': 1,
              'source_to_runtime': '1/2 nearest sampling, no dithering or recoloring'}
    for kind, dims in [('pillar', (32,80)), ('fence', (192,64))]:
        filename = f'uit_fence_{kind}_v01.png'
        im, source_report = inspect(SOURCE / filename, dims)
        report['source'][kind] = source_report
        if kind == 'fence':
            a = np.array(im)
            mismatch = int(np.any(a[:,0] != a[:,-1], axis=1).sum())
            assert mismatch == 0, 'Approved source fence boundary mismatch'
            source_report['boundary_mismatched_pixels'] = mismatch
        reduced = im.resize((dims[0]//2, dims[1]//2), Image.Resampling.NEAREST)
        a = np.array(reduced)
        if kind == 'fence':
            # Preserve the source's boundary contract after decimation.
            report['boundary_pixels_normalized'] = int(np.any(a[:,-1] != a[:,0], axis=1).sum())
            a[:,-1] = a[:,0]
        a[a[:,:,3] == 0] = 0
        path = DEST / filename
        Image.fromarray(a).save(path)
        _, result = inspect(path, reduced.size)
        if kind == 'fence':
            result['boundary_mismatched_pixels'] = int(np.any(a[:,0] != a[:,-1], axis=1).sum())
            assert result['boundary_mismatched_pixels'] == 0
        report['runtime'][kind] = result
    REPORT.write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
    print(json.dumps(report))


if __name__ == '__main__':
    main()
