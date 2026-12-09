from pathlib import Path
import json
import shutil
import numpy as np
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
DEST = ROOT / 'game/art_source/uit_fence_review_v1/review'
DEST.mkdir(parents=True, exist_ok=True)
qa = {}
sprites = {}
for kind in ('pillar', 'fence'):
    filename = 'uit_fence_' + kind + '_v01.png'
    source = HERE / 'pixel_finished_v2' / filename
    target = DEST / filename
    shutil.copy2(source, target)
    im = Image.open(target).convert('RGBA')
    sprites[kind] = im
    a = np.array(im)
    qa[kind] = {'size': list(im.size), 'partial_alpha_pixels': int(((a[:,:,3]>0)&(a[:,:,3]<255)).sum()), 'transparent_pixels': int((a[:,:,3]==0).sum()), 'visible_colors': len(np.unique(a[a[:,:,3]>0,:3], axis=0))}
    if kind == 'fence':
        qa[kind]['boundary_mismatched_pixels'] = int(np.any(a[:,0]!=a[:,-1], axis=1).sum())
preview = Image.new('RGB', (960, 460), '#e9e2cf')
d = ImageDraw.Draw(preview)
d.text((20,14), 'REVIEW CANDIDATES | 3x nearest-neighbor | pillar + fence module', fill='#303340')
assembly = Image.new('RGBA', (432, 88))
assembly.alpha_composite(sprites['fence'], (24,16))
assembly.alpha_composite(sprites['fence'], (216,16))
for x in (0,192,384):
    assembly.alpha_composite(sprites['pillar'], (x,0))
# Show one pillar and a single repeat to fit the preview; lower row is bare seam.
row = Image.new('RGBA', (240,88))
row.alpha_composite(sprites['fence'], (24,16))
row.alpha_composite(sprites['pillar'], (0,0))
row.alpha_composite(sprites['pillar'], (208,0))
preview.paste(row.resize((720,264), Image.Resampling.NEAREST), (112,44), row.resize((720,264), Image.Resampling.NEAREST))
d.text((20,325), 'Direct fence-to-fence connection (2x). No pillar covers this seam.', fill='#303340')
repeat = Image.new('RGBA', (384,64))
repeat.alpha_composite(sprites['fence'], (0,0))
repeat.alpha_composite(sprites['fence'], (192,0))
preview.paste(repeat.resize((768,128), Image.Resampling.NEAREST), (96,330), repeat.resize((768,128), Image.Resampling.NEAREST))
preview.save(DEST / 'review_preview.png')
(HERE / 'sprite_qa.json').write_text(json.dumps(qa, indent=2), encoding='utf-8')
print(json.dumps(qa))
