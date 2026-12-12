"""Failure-case tests use temporary images only; no game artwork is generated."""
from __future__ import annotations

import copy
import hashlib
import json
from pathlib import Path
import shutil
import sys
import tempfile
import unittest

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
from validate_repo import DIRECTORIES, LEGACY, REQUIRED, SQLITE_BIN, SQLITE_SUMS, checked_path, validate


class ValidationTests(unittest.TestCase):
    def setUp(self):
        # Keep transient fixtures inside the writable checkout (desktop sandboxes
        # may expose an OS temp directory without granting access to its children).
        self.temporary = tempfile.TemporaryDirectory(prefix=".asset_test_", dir=ROOT / "tests")
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        for name in DIRECTORIES:
            (self.root / name).mkdir(parents=True, exist_ok=True)
        for name in (*REQUIRED, *LEGACY):
            destination = self.root / name
            destination.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(ROOT / name, destination)
        self.manifest = json.loads((self.root / "docs/art/manifests/uit_gate.json").read_text())
        # A stand-in for the godot-sqlite binaries (one binary, one text file) and their checksum file.
        self.sqlite = self.root / SQLITE_BIN
        (self.sqlite / "lib.framework/Resources").mkdir(parents=True)
        lib, plist = b"\0lib\r\n", b"<plist>\n</plist>\n"
        (self.sqlite / "lib.so").write_bytes(lib)
        (self.sqlite / "lib.framework/Resources/Info.plist").write_bytes(plist)
        lib_sum, plist_sum = hashlib.sha256(lib).hexdigest(), hashlib.sha256(plist).hexdigest()
        (self.root / SQLITE_SUMS).write_text(f"# comment\n{lib_sum}  {SQLITE_BIN}/lib.so\n"
                                             f"{plist_sum}  {SQLITE_BIN}/lib.framework/Resources/Info.plist\n")

    def save(self, data=None):
        data = self.manifest if data is None else data
        (self.root / f"docs/art/manifests/{data['asset_id']}.json").write_text(json.dumps(data))

    def image_record(self, mode="RGBA", color=(0, 0, 0, 0)):
        path = self.root / "game/assets/uit_gate.png"
        Image.new(mode, (128, 96), color).save(path)
        self.manifest["files"] = [{
            "path": "game/assets/uit_gate.png", "role": "production",
            "dimensions": dict(self.manifest["target"]), "transparency": True,
        }]
        self.save()
        return path

    def assert_error(self, fragment):
        self.assertTrue(any(fragment in error for error in validate(self.root)),
                        f"Expected {fragment!r}, got {validate(self.root)}")

    def test_planned_asset_without_art_passes(self):
        self.assertEqual(validate(self.root), [])

    def test_approved_transparent_png_passes(self):
        self.image_record()
        self.manifest.update(status="approved", reviewer="Art reviewer", rights="Original test fixture")
        self.save()
        self.assertEqual(validate(self.root), [])

    def test_approval_requires_review_rights_and_art(self):
        self.manifest["status"] = "approved"
        self.save()
        self.assert_error("reviewer")
        self.assert_error("rights")
        self.assert_error("files")

    def test_schema_and_frame_dimensions(self):
        self.manifest["target"]["frame_width"] = 17
        self.save()
        self.assert_error("divisible")
        self.manifest["target"]["width"] = 0
        self.save()
        self.assert_error("minimum")

    def test_wrong_dimensions(self):
        path = self.image_record()
        Image.new("RGBA", (16, 16)).save(path)
        self.assert_error("differ from manifest")

    def test_alpha_missing_and_partial(self):
        self.image_record("RGB", (0, 0, 0))
        self.assert_error("expected alpha")
        self.image_record(color=(0, 0, 0, 128))
        self.assert_error("binary alpha")

    def test_opaque_contract(self):
        self.image_record()
        self.manifest["files"][0]["transparency"] = False
        self.save()
        self.assert_error("fully opaque")

    def test_corrupt_png(self):
        self.image_record().write_bytes(b"not a PNG")
        self.assert_error("cannot identify image")

    def test_missing_image_and_integration(self):
        self.image_record().unlink()
        self.manifest["integration"] = ["game/scenes/missing.tscn"]
        self.save()
        self.assert_error("missing file")

    def test_integration_file_checked(self):
        self.manifest["integration"] = ["game/scenes/missing.tscn"]
        self.save()
        self.assert_error("missing.tscn")

    def test_missing_dependency_and_cycle(self):
        self.manifest["depends_on"] = ["gate_sign"]
        self.save()
        self.assert_error("missing manifest dependency")
        second = copy.deepcopy(self.manifest)
        second.update(asset_id="gate_sign", depends_on=["uit_gate"])
        self.save(second)
        self.assert_error("dependency cycle")

    def test_unregistered_and_bad_filename(self):
        path = self.image_record()
        new_path = path.with_name("Bad-Name.png")
        path.rename(new_path)
        self.assert_error("unregistered runtime image")
        self.manifest["files"][0]["path"] = "game/assets/Bad-Name.png"
        self.save()
        self.assert_error("snake_case")

    def test_duplicate_registration(self):
        self.image_record()
        self.manifest["files"].append(copy.deepcopy(self.manifest["files"][0]))
        self.save()
        self.assert_error("duplicate file")

    def test_wrong_role_directory(self):
        self.image_record()
        self.manifest["files"][0]["role"] = "concept"
        self.save()
        self.assert_error("must be under game/art_source/")

    def test_escape_absolute_and_case_paths(self):
        for value in ("../README.md", "/README.md", "C:/README.md",
                      "game/../README.md", "game\\project.godot", "readme.md"):
            with self.subTest(value=value), self.assertRaises(ValueError):
                checked_path(self.root, value)

    def test_required_ignore_marker(self):
        (self.root / "game/art_source/.gdignore").unlink()
        self.assert_error(".gdignore")

    def test_web_presets_ship_the_same_licences(self):
        presets = self.root / "game/export_presets.cfg"
        text = presets.read_text(encoding="utf-8")
        hosted = text.index('name="Web Hosted"')
        start = text.index("include_filter=", hosted)
        line = text[start:text.index("\n", start)]
        self.assertIn("assets/ui/font/BE_VIETNAM_PRO_OFL.txt", line)
        presets.write_text(text[:start] + line.replace(",assets/ui/font/BE_VIETNAM_PRO_OFL.txt", "")
                           + text[start + len(line):], encoding="utf-8")
        self.assert_error("licence files differ between 'Web' and 'Web Hosted': assets/ui/font/BE_VIETNAM_PRO_OFL.txt")
        presets.write_text(text.replace('name="Web Hosted"', 'name="Web Elsewhere"'), encoding="utf-8")
        self.assert_error("missing export preset Web Hosted")


    def test_sqlite_binaries_match_their_checksums(self):
        (self.sqlite / "lib.so").write_bytes(b"\0changed")
        self.assert_error(f"{SQLITE_BIN}/lib.so: SHA-256 differs from {SQLITE_SUMS}")

    def test_sqlite_binaries_unlisted_or_missing(self):
        (self.sqlite / "extra.dll").write_bytes(b"\0")
        (self.sqlite / "lib.so").unlink()
        self.assert_error(f"{SQLITE_BIN}/extra.dll: not listed in {SQLITE_SUMS}")
        self.assert_error(f"{SQLITE_BIN}/lib.so: listed in {SQLITE_SUMS} but missing")

    def test_sqlite_checksums_of_text_files_ignore_crlf_and_bad_lines_fail(self):
        (self.sqlite / "lib.framework/Resources/Info.plist").write_bytes(b"<plist>\r\n</plist>\r\n")
        self.assertEqual(validate(self.root), [])
        sums = self.root / SQLITE_SUMS
        sums.write_text(sums.read_text() + "not a checksum line\n")
        self.assert_error(f"{SQLITE_SUMS}:4: expected")
        (self.root / SQLITE_SUMS).unlink()
        self.assert_error(f"missing file or wrong case: {SQLITE_SUMS}")

if __name__ == "__main__":
    unittest.main()
