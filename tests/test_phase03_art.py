"""Phase 03: code-drawn art stays on palette, seam-proven, current with its specs, and indexed."""
import hashlib
import importlib.util
import json
import re
import unittest
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('render_phase03_art', ROOT / 'tools/art/render_phase03_art.py')
render = importlib.util.module_from_spec(spec)
spec.loader.exec_module(render)
spec_index = importlib.util.spec_from_file_location('build_asset_index', ROOT / 'tools/art/build_asset_index.py')
index = importlib.util.module_from_spec(spec_index)
spec_index.loader.exec_module(index)

PALETTE = {h for _, h in render.UPL_CORE_V1}
BUILDINGS = sorted((ROOT / 'game/assets/campus/buildings').glob('*_draft_v01.png'))
PRODUCTION = [ROOT / f'game/assets/tiles/{s}.png' for s in render.TILE_SETS] + [ROOT / f'game/assets/campus/gate_demo/{a}.png' for a in render.SPRITES] + BUILDINGS


class Phase03ArtTests(unittest.TestCase):
    def test_palette_matches_style_guide(self):
        guide = (ROOT / 'docs/art/STYLE_GUIDE.md').read_text(encoding='utf-8')
        table = guide.split('## Shared palette: upl_core_v1', 1)[1].split('\n## ', 1)[0]
        self.assertEqual(set(re.findall(r'`(#[0-9a-f]{6})`', table)), PALETTE)
        gpl = (ROOT / 'game/art_source/palettes/upl_core_v1.gpl').read_text(encoding='utf-8')
        self.assertEqual(len(re.findall(r'^\s*\d+\s+\d+\s+\d+\t', gpl, re.M)), len(PALETTE))

    def test_production_pixels_use_palette_and_binary_alpha(self):
        for path in PRODUCTION:
            with Image.open(path) as image:
                rgba = image.convert('RGBA')
            alphas = {a for *_, a in rgba.getdata()}
            self.assertLessEqual(alphas, {0, 255}, path.name)
            colours = {'#%02x%02x%02x' % px[:3] for px in rgba.getdata() if px[3] == 255}
            self.assertLessEqual(colours, PALETTE, f'{path.name} has off-palette colours {sorted(colours - PALETTE)[:5]}')

    def test_tilesets_seam_proven_and_current(self):
        build = ROOT / 'game/art_source/codeart/uit_ground_v01/build'
        material = ROOT / 'game/art_source/codeart/uit_ground_v01/uit_ground_v01.material.json'
        for set_id in render.TILE_SETS:
            manifest = json.loads((build / f'{set_id}.tileset.json').read_text(encoding='utf-8'))
            self.assertTrue(manifest['seamless_verified'], set_id)
            self.assertEqual(manifest['seam_proof']['mismatches'], 0, set_id)
            self.assertEqual(manifest['art_source'], 'code')
            self.assertEqual(manifest['spec_sha256'], hashlib.sha256(material.read_bytes()).hexdigest(), f'{set_id}: build is stale; run tools/art/render_phase03_art.py')
            published = (ROOT / f'game/assets/tiles/{set_id}.png').read_bytes()
            self.assertEqual(hashlib.sha256(published).hexdigest(), manifest['sha256'], f'{set_id}: published atlas differs from the proven build')

    def test_sprites_current_with_specs(self):
        for asset_id in render.SPRITES:
            src = ROOT / f'game/art_source/codeart/{asset_id}'
            meta = json.loads((src / 'build/codeart-meta.json').read_text(encoding='utf-8'))
            self.assertEqual(meta.get('art_source'), 'code')
            spec_bytes = (src / f'{asset_id}.pixelspec.json').read_bytes()
            self.assertIn(hashlib.sha256(spec_bytes).hexdigest(), json.dumps(meta), f'{asset_id}: build is stale')
            built = (src / f'build/base/frames/{asset_id}.png').read_bytes()
            published = (ROOT / f'game/assets/campus/gate_demo/{asset_id}.png').read_bytes()
            self.assertEqual(built, published, f'{asset_id}: published PNG differs from the build')

    def test_asset_index_current_and_honest(self):
        self.assertEqual((ROOT / 'docs/art/ASSET_MANIFEST.json').read_text(encoding='utf-8'), index.build())
        doc = json.loads(index.build())
        by_id = {a['id']: a for a in doc['assets']}
        self.assertEqual(len(BUILDINGS), 7)
        for asset_id in list(render.SPRITES) + list(render.TILE_SETS) + [p.stem for p in BUILDINGS]:
            self.assertEqual(by_id[asset_id]['art_status'], 'draft', f'{asset_id} must stay draft until reviewed')
        for asset_id in ('uit_gate_post_left', 'uit_gate_post_right', 'uit_fence_diagonal_v01'):
            self.assertIn(by_id[asset_id]['art_status'], ('missing', 'reference_ready'))
            self.assertIsNone(by_id[asset_id]['exported_png'], f'{asset_id} must not claim an exported PNG')

    def test_tileset_resource_matches_manifest(self):
        tres = (ROOT / 'game/assets/tiles/uit_campus_tileset_v01.tres').read_text(encoding='utf-8')
        self.assertIn('terrain_set_0/mode = 1', tres)
        manifest = json.loads((ROOT / 'game/art_source/codeart/uit_ground_v01/build/uit_ground_wang_v01.tileset.json').read_text(encoding='utf-8'))
        self.assertEqual(tres.count('/0/terrain_set = 0'), manifest['tilecount'])
        self.assertNotIn('physics_layer_0/polygon', tres, 'ground tiles must not carry collision')

    def test_building_sprites_match_pngs(self):
        data = json.loads((ROOT / 'game/data/campus_3d/building_sprites.json').read_text(encoding='utf-8'))
        self.assertEqual(len(data['buildings']), 7)
        for b in data['buildings']:
            png = ROOT / 'game' / b['texture'].replace('res://', '')
            with Image.open(png) as image:
                self.assertEqual(list(image.size), b['size'], b['id'])
            self.assertEqual(b['facade_px'], b['floors'] * data['floor_px'])


if __name__ == '__main__':
    unittest.main()
