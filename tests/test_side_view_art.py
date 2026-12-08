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
    ROOT / "game/art_source/bb_side_v02/athlete/make_athlete_v02.py",
    ROOT / "game/art_source/football_side_v01/athlete/make_athlete_fb.py",
    ROOT / "game/art_source/bd_side_v01/court/make_bd_side_v01.py",
    ROOT / "game/art_source/bd_side_v01/athlete/make_athlete_bd.py",
    ROOT / "game/art_source/athlete_outfit_v01/make_athlete_outfit_v01.py",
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

    def test_athlete_football_moves(self):
        """PD-066: the head-football moves share the v02 frame, origin and layers, one row per move."""
        frames = json.loads((ROOT / "game/data/minigames/head_football/athlete_fb_frames.json").read_text(encoding="utf-8"))
        basketball = json.loads((ROOT / "game/data/minigames/basketball/athlete_v02_frames.json").read_text(encoding="utf-8"))
        for key in ("frame", "origin", "columns", "hair_styles", "skin_key", "hair_key"):
            self.assertEqual(frames[key], basketball[key], key)
        want = {"kick_drive": 4, "kick_chip": 4, "volley": 4, "header": 3, "trap_chest": 2, "trap_thigh": 2,
                "bicycle": 4, "run_ball": 6}
        self.assertEqual({name: anim["count"] for name, anim in frames["anims"].items()}, want)
        for path in [frames["layers"]["body"], *frames["layers"]["hair"].values()]:
            self.assertTrue(path.startswith("res://assets/minigames/head_football/athlete_fb_"), path)
            im = Image.open(ROOT / "game" / path.replace("res://", ""))
            self.assertEqual(list(im.size), frames["sheet"], path)

    def test_athlete_v02_frames(self):
        frames = json.loads((ROOT / "game/data/minigames/basketball/athlete_v02_frames.json").read_text(encoding="utf-8"))
        fw, fh = frames["frame"]
        self.assertEqual([fw, fh], [64, 96])
        self.assertEqual(frames["origin"], [32, 92])
        self.assertEqual(frames["sheet"], [fw * frames["columns"], fh * frames["rows"]])
        catalog = (ROOT / "game/data/avatar/avatar_catalog.tres").read_text(encoding="utf-8")
        for style in frames["hair_styles"]:
            self.assertIn(f'id = &"{style}"', catalog)
        want = {"idle": 4, "run": 6, "dribble": 6, "jump": 4, "shoot": 4, "fake": 3, "dunk": 4, "steal": 3,
                "block": 3, "dash": 3, "super": 4, "stun": 2, "celebrate": 4}
        self.assertEqual({name: anim["count"] for name, anim in frames["anims"].items()}, want)
        ox, oy = frames["origin"]
        for name, anim in frames["anims"].items():
            self.assertLess(anim["row"], frames["rows"], name)
            self.assertLessEqual(anim["start"] + anim["count"], frames["columns"], name)
            for key in ("hand", "palm", "head", "head_tilt", "airborne", "face"):
                self.assertEqual(len(anim[key]), anim["count"], f"{name} {key}")
            for key in ("hand", "palm", "head"):
                for x, y in anim[key]:
                    self.assertTrue(0 <= ox + x < fw and 0 <= oy + y < fh, f"{name} {key} ({x}, {y})")
        layers = frames["layers"]
        sheets = {"body": layers["body"], **{f"hair_{s}": p for s, p in layers["hair"].items()}}
        for team, sides in layers["jersey"].items():
            sheets[f"jersey_{team}"], sheets[f"jersey_{team}_mirror"] = sides["right"], sides["left"]
        outline = (0x22, 0x20, 0x34)
        keys = {"body": frames["skin_key"][1:3], "jersey_red": ["#c46c56"], "jersey_green": ["#527a49"]}
        for name, res in sheets.items():
            with Image.open(ROOT / "game" / res.removeprefix("res://")) as im:
                self.assertEqual(list(im.size), frames["sheet"], name)
                raw = im.convert("RGBA").tobytes()
                colours = {tuple(raw[i:i + 3]) for i in range(0, len(raw), 4) if raw[i + 3]}
            if not name.startswith("jersey"):
                self.assertIn(outline, colours, f"{name}: outline")
            base = name.removesuffix("_mirror")
            for c in keys.get(base, frames["hair_key"][1:3] if name.startswith("hair") else []):
                self.assertIn(tuple(int(c[i:i + 2], 16) for i in (1, 3, 5)), colours, f"{name}: key {c}")


    def test_badminton_court_layout(self):
        """PD-074: the badminton set keeps the match's geometry and its sheets match the table."""
        court = json.loads((ROOT / "game/data/minigames/badminton/side_court_v01.json").read_text(encoding="utf-8"))
        self.assertEqual(court["floor_y"], 316)
        self.assertEqual([court["net_x"], court["net_top"], court["net_depth"]], [320, 246, 34])
        self.assertEqual(court["back_lines"], [64, 576])
        self.assertEqual(court["service_line"], 76)
        for key in ("net_back", "net_front"):
            net = court[key]
            self.assertEqual(net["frames"], 4, key)
            self.assertLessEqual(net["position"][0], court["net_x"], key)
        self.assertEqual(court["net_back"]["position"][1] + court["net_back"]["tape_row"], court["net_top"])
        for key in ("racket", "shuttle"):
            self.assertEqual(court[key]["frames"], 16, key)
            self.assertEqual(court[key]["pivot"], [court[key]["frame"][0] // 2, court[key]["frame"][1] // 2], key)
        sprites = list(court["layers"]) + [value for value in court.values()
                                           if isinstance(value, dict) and "path" in value]
        for sprite in sprites:
            path = ROOT / "game" / sprite["path"].removeprefix("res://")
            with Image.open(path) as im:
                self.assertEqual(list(im.size), sprite["size"], path.name)
            if "frame" in sprite:
                self.assertEqual(sprite["frame"][0] * sprite["frames"], sprite["size"][0], path.name)

    def test_athlete_badminton_moves(self):
        """PD-074: the badminton moves share the v02 frame, origin and layers; every frame names its racket frame."""
        frames = json.loads((ROOT / "game/data/minigames/badminton/athlete_bd_frames.json").read_text(encoding="utf-8"))
        basketball = json.loads((ROOT / "game/data/minigames/basketball/athlete_v02_frames.json").read_text(encoding="utf-8"))
        for key in ("frame", "origin", "columns", "hair_styles", "skin_key", "hair_key"):
            self.assertEqual(frames[key], basketball[key], key)
        want = {"idle": 4, "run": 6, "jump": 4, "serve": 3, "over": 4, "smash": 3, "under": 3, "net": 2, "slide": 3,
                "stun": 2, "celebrate": 4}
        self.assertEqual({name: anim["count"] for name, anim in frames["anims"].items()}, want)
        for name, anim in frames["anims"].items():
            self.assertEqual(len(anim["racket"]), anim["count"], name)
            self.assertEqual(len(anim["hand"]), anim["count"], name)
            self.assertTrue(all(0 <= k < 16 for k in anim["racket"]), name)
        for path in [frames["layers"]["body"], *frames["layers"]["hair"].values(),
                     *[sheet for team in frames["layers"]["jersey"].values() for sheet in team.values()]]:
            self.assertTrue(path.startswith("res://assets/minigames/badminton/side_v01/athlete_bd_"), path)
            self.assertTrue((ROOT / "game" / path.removeprefix("res://")).is_file(), path)


if __name__ == "__main__":
    unittest.main()
