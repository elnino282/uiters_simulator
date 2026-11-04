"""Finish generated art; no drawing or image-generation API calls."""
from pathlib import Path
import json
import shutil
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[3]
HERE = Path(__file__).resolve().parent
GENERATED = Path('C:/Users/Admin/.codex/generated_images/01a1a61f-d5e2-7110-a60c-66ab0c5b523f')
INPUTS = HERE / 'finish_input'
INPUTS.mkdir(exist_ok=True)
sources = {'pillar': 'exec-8f978815-951f-425b-a975-4c436c52dc8a.png', 'fence': 'exec-fae84fbd-0eff-4a18-a89d-d757931aeb64.png'}
for name, filename in sources.items():
    shutil.copy2(GENERATED / filename, HERE / (name + '_generated.png'))
    im = Image.open(HERE / (name + '_generated.png')).convert('RGBA')
    a = np.array(im)
    # Ignore native-alpha haze for the architecture bounds.
    bounds = Image.fromarray(np.uint8(a[:, :, 3] >= 128) * 255).getbbox()
    if name == 'pillar':
        im = im.crop(bounds).resize((28, 76), Image.Resampling.BOX)
        canvas = Image.new('RGBA', (32, 80))
        canvas.paste(im, (2, 4))
    else:
        # Twenty picket periods, clipped halfway between pickets. Keep rails and
        # wall flush to both boundaries, with no transparent side gutters.
        im = im.crop((157, 157, 2027, 607)).resize((192, 56), Image.Resampling.BOX)
        canvas = Image.new('RGBA', (192, 64))
        canvas.paste(im, (0, 8))
    a = np.array(canvas)
    a[:, :, 3] = np.where(a[:, :, 3] >= 128, 255, 0)
    a[a[:, :, 3] == 0] = 0
    if name == 'fence':
        # Matching boundary colors/alpha, sampled from the original art.
        a[:, -1] = a[:, 0]
    Image.fromarray(a).save(INPUTS / ('uit_fence_' + name + '_v01.png'))
(HERE / 'finish_contract.json').write_text(json.dumps({
    'art_source': 'host_image', 'route': 'Codex built-in image_gen',
    'model_returned': None, 'estimateUsd': None,
    'reference': 'game/references/uit_fence_review_v1/user_fence_photo.png',
    'finish': 'pixel; BOX downsample, binary alpha, shared 20-color palette; no dithering',
    'pillar': {'canvas': [32,80], 'anchor': [16,80], 'visible_size': [28,76], 'note': 'Width normalized toward photo proportions after model produced an overly slender post.'},
    'fence': {'canvas': [192,64], 'anchor': [96,64], 'repeat_step': 192, 'periods': 20, 'visible_height': 56, 'note': 'Crop between pickets; last column matches first for exact boundary continuity.'},
    'rights': 'User-supplied reference; ownership/license not independently verified.',
    'review': 'awaiting user approval; no Godot integration',
    'palette': 'candidate custom pastel-yellow/white ramp; pending approval alongside upl_core_v1'
}, indent=2), encoding='utf-8')
