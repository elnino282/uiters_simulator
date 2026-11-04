"""Phase 02: the copied Phase 01 export must stay byte-identical to its recorded provenance."""
import hashlib
import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / 'game/data/campus_3d'


class Campus3DDataTests(unittest.TestCase):
    def setUp(self):
        text = (DATA / 'PROVENANCE.md').read_text(encoding='utf-8')
        self.hashes = dict(re.findall(r'^\| (\S+\.(?:json|png)) \| ([0-9a-f]{64}) \|$', text, re.M))

    def test_files_match_provenance(self):
        self.assertEqual(len(self.hashes), 5)
        for name, digest in self.hashes.items():
            path = (DATA / name).resolve()
            self.assertTrue(path.is_file(), name)
            self.assertEqual(hashlib.sha256(path.read_bytes()).hexdigest(), digest, f'{name} changed; update PROVENANCE.md and re-import')

    def test_single_export_run_and_unverified_claims(self):
        docs = {n: json.loads((DATA / n).read_text(encoding='utf-8')) for n in ('campus_layout.json', 'campus_metadata.json', 'assets_manifest.json')}
        self.assertEqual({d['schemaVersion'] for d in docs.values()}, {'1.0.0'})
        self.assertEqual(len({d['exportedAt'] for d in docs.values()}), 1)
        meta = docs['campus_metadata.json']
        self.assertEqual(meta['units']['realWorldScale'], 'UNVERIFIED')
        self.assertEqual(meta['north']['status'], 'UNVERIFIED')
        ids = [r['id'] for r in docs['campus_layout.json']['records']]
        self.assertEqual(len(ids), len(set(ids)))

    def test_reference_images_are_not_runtime_assets(self):
        self.assertTrue((ROOT / 'game/references/.gdignore').is_file())
        self.assertFalse(list((ROOT / 'game/assets').rglob('campus_topdown*')))


if __name__ == '__main__':
    unittest.main()
