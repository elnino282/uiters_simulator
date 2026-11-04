"""Reject misleading/invalid geography and stale compiled deliverables."""
import copy
import importlib.util
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('campus_builder', ROOT/'tools/build_uit_campus.py')
builder = importlib.util.module_from_spec(spec)
spec.loader.exec_module(builder)


class CampusLayoutTests(unittest.TestCase):
    def setUp(self):
        self.data = json.loads(builder.SOURCE.read_text(encoding='utf-8'))

    def test_deliverables_match_canonical_data(self):
        builder.validate(self.data)
        for path, content in builder.outputs(self.data).items():
            if path.suffix == '.png':
                from PIL import Image
                with Image.open(path) as image:
                    self.assertEqual(image.size, (self.data['terrain']['size_cells'][0]*12+120, self.data['terrain']['size_cells'][1]*12+261))
                continue
            self.assertEqual(path.read_bytes(), content, str(path))

    def test_no_survey_scale_can_be_claimed(self):
        self.data['coordinate_system']['metres_per_tile'] = 1
        with self.assertRaises(AssertionError):
            builder.validate(self.data)

    def test_reject_duplicate_ids_or_unknown_evidence(self):
        self.data['landmarks'].append(copy.deepcopy(self.data['landmarks'][0]))
        with self.assertRaises(AssertionError):
            builder.validate(self.data)
        self.data['landmarks'].pop()
        self.data['landmarks'][0]['source_refs'] = ['unverified_source']
        with self.assertRaises(AssertionError):
            builder.validate(self.data)

    def test_reject_overlapping_structures(self):
        self.data['landmarks'][1]['footprint_cells'] = self.data['landmarks'][0]['footprint_cells'][:]
        with self.assertRaises(AssertionError):
            builder.validate(self.data)

    def test_reject_missing_landmark_or_out_of_bounds_paths(self):
        self.data['landmarks'] = [v for v in self.data['landmarks'] if v['id'] != 'uit_service']
        with self.assertRaises(AssertionError):
            builder.validate(self.data)
        self.setUp()
        self.data['terrain']['paths'].append([79, 55, 3, 3])
        with self.assertRaises(AssertionError):
            builder.validate(self.data)
