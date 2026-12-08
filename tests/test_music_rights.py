"""tools/music_rights.py: a piano song without verified rights cannot be published, at any of the three gates."""
from __future__ import annotations

import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))

import music_rights as gate  # noqa: E402

SONG = {"id": "song_x", "title": "X", "license": "Public Domain", "credit": "Phạm vi công cộng",
        "rights": {"status": "verified", "author": "A (1800–1850)", "died": 1850, "published": "1840", "basis": "Hết hạn",
                   "evidence": ["https://example.org/x"], "checked": "2026-12-08"}}


def song(**changes: object) -> dict:
    """SONG with other values; those of "rights" by their own name, None leaves one out."""
    keys = {key: value for key, value in changes.items() if key in ("license", "credit")}
    rights = SONG["rights"] | {key: value for key, value in changes.items() if key not in keys}
    return SONG | keys | {"rights": {key: value for key, value in rights.items() if value is not None}}


class RightsTest(unittest.TestCase):
    def test_every_song_of_the_game_may_be_published(self) -> None:
        self.assertEqual(gate.check(gate.load(), gate.CHART_DIR), [])
        self.assertEqual(gate.main(), 0)

    def test_what_may_be_published(self) -> None:
        for good in (song(), song(died=None, traditional=True), song(license="CC0 1.0"), song(license="Own transcription"),
                     song(license="CC BY 3.0", credit="Ai đó · CC BY 3.0"), song(license="Used with permission", died=None, evidence=None)):
            self.assertEqual(gate.problems(good), [], good)

    def test_what_may_not(self) -> None:
        for bad in (song(license="No permission (non-commercial)"), song(license=""), song(license="CC BY-SA 4.0", credit="CC BY-SA 4.0"),
                    song(license="CC BY-NC 4.0", credit="CC BY-NC 4.0"), song(license="CC BY 3.0"), song(status="unverified"), song(status=None),
                    song(author=" "), song(published=None), song(basis=None), song(checked="hôm qua"), song(evidence=[]), song(evidence=["sách"]),
                    song(died=None), song(died="1850"), song(died=True), song(died=1990), song(died=1956),
                    song(license="Used with permission", basis=""), SONG | {"rights": {}}, {key: SONG[key] for key in ("id", "title", "license", "credit")}):
            self.assertTrue(gate.problems(bad), bad)

    def test_a_chart_nobody_answers_for_is_found(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            (Path(folder) / "song_x.json").write_text(json.dumps({"license": "Public Domain"}), encoding="utf-8")
            self.assertEqual(gate.check({"songs": [SONG]}, Path(folder)), [])
            self.assertEqual(len(gate.check({"songs": [SONG], "blocked": [{"id": "song_x"}]}, Path(folder))), 1)
            self.assertEqual(len(gate.check({"songs": []}, Path(folder))), 1)
            self.assertEqual(len(gate.check({"songs": [song(license="CC0 1.0")]}, Path(folder))), 1)

    @unittest.skipIf(os.name == "nt", "deploy/build.sh runs on macOS and Linux")
    def test_no_release_is_built_with_a_song_that_is_not_verified(self) -> None:
        for songs, built in (([SONG], True), ([song(status="unverified")], False)):
            with tempfile.TemporaryDirectory() as folder:
                root = Path(folder)
                for name in ("deploy/build.sh", "tools/music_rights.py"):
                    (root / name).parent.mkdir(parents=True, exist_ok=True)
                    shutil.copyfile(ROOT / name, root / name)
                source = root / "game" / "art_source" / "piano_midi" / "songs.json"
                source.parent.mkdir(parents=True)
                source.write_text(json.dumps({"songs": songs}), encoding="utf-8")
                godot = root / "godot"
                godot.write_text(f'#!/bin/sh\ntouch "{root}/exported"\nexit 1\n', encoding="utf-8")
                godot.chmod(0o755)
                done = subprocess.run(["bash", str(root / "deploy" / "build.sh"), str(root / "stage"), "test"], env=os.environ | {"GODOT": str(godot)}, capture_output=True, text=True)
                self.assertNotEqual(done.returncode, 0)  # the stand-in Godot always fails
                self.assertEqual((root / "exported").exists(), built, done.stderr)


if __name__ == "__main__":
    unittest.main()
