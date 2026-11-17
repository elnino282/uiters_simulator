"""G8R side-view basketball art: the code-drawn sheets and court are current with their scripts, and their JSON
matches the screen layout the game relies on."""
import json
import subprocess
import sys
import unittest
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SCRIPTS = [
    ROOT / "game/art_source/char_athlete_v02/make_athlete_chibi.py",
    ROOT / "game/art_source/bb_side_court_v01/make_side_court.py",
    ROOT / "game/art_source/bb_side_v02/court/make_side_court_v02.py",
]


class SideViewArtTests(unittest.TestCase):
    def test_scripts_rebuild_the_files_on_disk(self):
        for script in SCRIPTS:
            run = subprocess.run([sys.executable, str(script), "--check"], cwd=ROOT, capture_output=True, text=True)
            self.assertEqual(run.returncode, 0, f"{script.name}: {run.stderr or run.stdout}")

    def test_court_layout(self):
        court = json.loads((ROOT / "game/data/minigames/basketball/side_court.json").read_text(encoding="utf-8"))
        self.assertEqual(court["floor_y"], 300)
        self.assertEqual(court["court_x"], [20, 620])
        self.assertEqual(court["rim_centres"], [[50, 228], [590, 228]])
        self.assertEqual(court["three_point_distance"], 150)
        anchor = court["hoop_anchor"]
        self.assertEqual([anchor["left_position"][0] + anchor["rim_centre"][0],
                          anchor["left_position"][1] + anchor["rim_centre"][1]], court["rim_centres"][0])

    def test_court_v02_layout(self):
        court = json.loads((ROOT / "game/data/minigames/basketball/side_court_v02.json").read_text(encoding="utf-8"))
        self.assertEqual(court["floor_y"], 316)
        self.assertEqual(court["court_x"], [20, 620])
        self.assertEqual(court["rim_centres"], [[58, 166], [582, 166]])
        self.assertEqual(court["rim_height"], 150)
        self.assertEqual(court["rim_half_width"], 15)
        self.assertEqual(court["three_point_distance"], 190)
        for key in ("hoop_back", "hoop_front"):
            hoop = court[key]
            width = hoop.get("frame", hoop["size"])[0]
            rx, ry = hoop["rim_in_sprite"]
            self.assertEqual([hoop["left_position"][0] + rx, hoop["left_position"][1] + ry], court["rim_centres"][0])
            self.assertEqual([hoop["right_position"][0] + width - rx, hoop["right_position"][1] + ry],
                             court["rim_centres"][1])
        sprites = list(court["layers"]) + [value for value in court.values()
                                           if isinstance(value, dict) and "path" in value]
        for sprite in sprites:
            path = ROOT / "game" / sprite["path"].removeprefix("res://")
            with Image.open(path) as im:
                self.assertEqual(list(im.size), sprite["size"], path.name)
            if "frame" in sprite:
                self.assertEqual(sprite["frame"][0] * sprite["frames"], sprite["size"][0], path.name)

    def test_athlete_frames(self):
        frames = json.loads((ROOT / "game/data/minigames/basketball/athlete_chibi_frames.json").read_text(encoding="utf-8"))
        self.assertEqual(frames["frame"], [32, 48])
        self.assertEqual(frames["origin"], [16, 48])
        catalog = (ROOT / "game/data/avatar/avatar_catalog.tres").read_text(encoding="utf-8")
        for style in frames["hair_styles"]:
            self.assertIn(f'id = &"{style}"', catalog)
        for name, anim in frames["anims"].items():
            self.assertEqual(len(anim["hand"]), anim["count"], name)
            self.assertLessEqual(anim["count"], frames["columns"], name)


if __name__ == "__main__":
    unittest.main()
