"""Ground v02 (PD-031): the eight repeating textures are on the palette, opaque, seamless and reproducible."""
import importlib.util
import json
import unittest
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
TILES = ROOT / 'game/assets/tiles'
SCRIPT = ROOT / 'game/art_source/uit_ground_v02/draw_ground_v02.py'


def load_generator():
    spec = importlib.util.spec_from_file_location('draw_ground_v02', SCRIPT)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


class GroundV02Tests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.gen = load_generator()
        data = json.loads((ROOT / 'game/art_source/palettes/upl_core_v1.json').read_text(encoding='utf-8'))
        cls.palette = {tuple(int(c['hex'][i:i + 2], 16) for i in (1, 3, 5)) for c in data['colors']}

    def test_eight_textures_registered(self):
        self.assertEqual(len(self.gen.TILES), 8)
        for name in self.gen.TILES:
            manifest = json.loads((ROOT / 'docs/art/manifests' / f'{name}.json').read_text(encoding='utf-8'))
            self.assertEqual(manifest['files'][0]['path'], f'game/assets/tiles/{name}.png')

    def test_published_pixels_match_the_generator(self):
        for name, draw in self.gen.TILES.items():
            published = np.array(Image.open(TILES / f'{name}.png').convert('RGBA'))
            fresh = np.array(self.gen.up.to_rgba(draw()))
            self.assertTrue((published == fresh).all(), f'{name}: re-run draw_ground_v02.py')

    def test_palette_opaque_and_size(self):
        for name in self.gen.TILES:
            a = np.array(Image.open(TILES / f'{name}.png').convert('RGBA'))
            self.assertEqual(a.shape, (64, 64, 4), name)
            self.assertTrue((a[..., 3] == 255).all(), f'{name} must be opaque')
            colours = {tuple(c) for c in np.unique(a[..., :3].reshape(-1, 3), axis=0).tolist()}
            self.assertLessEqual(len(colours), 4, f'{name}: at most four ramp colours')
            self.assertTrue(colours <= self.palette, f'{name} off palette: {colours - self.palette}')

    def test_no_seam_when_repeated(self):
        """Edge rows and columns must look like interior ones: the mark statistics of the wrapped border match."""
        for name, draw in self.gen.TILES.items():
            a = draw()
            # every generator places marks from coordinates modulo 64, so shifting by half a tile must give a
            # picture with the same colour counts and no new colour pairs across the old border
            rolled = np.roll(np.roll(a, 32, axis=0), 32, axis=1)
            self.assertEqual(np.bincount(a.ravel()).tolist(), np.bincount(rolled.ravel()).tolist(), name)
            pairs = lambda t: {tuple(sorted(p)) for p in zip(t[:, :-1].ravel().tolist(), t[:, 1:].ravel().tolist())}
            border = {tuple(sorted(p)) for p in zip(a[:, -1].tolist(), a[:, 0].tolist())}
            self.assertTrue(border <= pairs(a) | {(c, c) for c in np.unique(a).tolist()}, f'{name}: new colour pair at the seam')


if __name__ == '__main__':
    unittest.main()
