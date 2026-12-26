"""The client export presets leave out what only the server may read (SEC-M5): the classroom questions with their answers
and the server's own scripts. Every preset leaves out what no pack uses: the campus builders and the art that a later
version replaced. A file left out must not be needed by one that ships, or the game would fail to load it."""
from __future__ import annotations

from fnmatch import fnmatchcase
from pathlib import Path, PurePosixPath
import re
import unittest

ROOT = Path(__file__).resolve().parents[1]
GAME = ROOT / "game"
SERVER_PRESET = "Linux Server"
QUESTIONS = "data/minigames/classroom/questions/*"
# Server-only files that no shipped file needs. ServerScores, ServerMatches, ServerLogin, ServerProgress, ServerDiscord,
# AccountStore and the files they type still ship: client scripts read their enums and constants.
SERVER_ONLY = (
    "scenes/net/server_main.tscn",
    "scripts/net/net_server.gd",
    "scripts/net/open_rooms.gd",
    "scripts/net/position_holds.gd",
    "scripts/net/moderation_cli.gd",
    "scripts/net/http_callback_server.gd",
    "scripts/net/server_badminton_matches.gd",
    "scripts/net/server_chat.gd",
    "scripts/net/server_classroom.gd",
    "scripts/net/server_cleanup.gd",
    "scripts/net/server_daily.gd",
    "scripts/net/server_drl.gd",
    "scripts/net/server_friends.gd",
    "scripts/net/server_maintenance.gd",
    "scripts/net/server_match_hub.gd",
    "scripts/net/server_meets.gd",
    "scripts/net/server_moderation.gd",
    "scripts/net/server_piano.gd",
    "scripts/net/server_piano_duet.gd",
    "scripts/net/server_piano_mail.gd",
    "scripts/net/server_match_lobbies.gd",
    "scripts/net/server_measure.gd",
    "scripts/net/server_court_pair.gd",
    "scripts/net/server_pool_matches.gd",
    "scripts/net/admin_http_server.gd",
    "scripts/net/admin_rules.gd",
    "scripts/net/server_admin.gd",
    "scripts/net/analytics_store.gd",
    "scripts/net/day_files.gd",
    "scripts/net/error_log.gd",
    "scripts/net/health_rules.gd",
    "scripts/net/measure_report.gd",
    "scripts/net/server_activity.gd",
    "scripts/net/server_analytics.gd",
    "scripts/net/server_health.gd",
    "scripts/net/server_content.gd",
    "scripts/net/deleted_accounts.gd",
    "scripts/net/net_movement_rules.gd",
    "scripts/net/server_discord_feed.gd",
    "scripts/minigames/pool/net/pool_server_match.gd",
)
# Filter entries of every preset. The offline builders with their inputs and review scenes: run and tested from the project.
BUILD_ONLY = (
    "scenes/campus/Campus2DPrototype.tscn",
    "scenes/campus/GatePixelArtDemo.tscn",
    "scripts/campus/CampusCoordinateConverter.gd",
    "scripts/campus/CampusLayoutImporter.gd",
    "scripts/campus/campus_2d_prototype.gd",
    "scripts/campus/campus_conversion_config.gd",
    "scripts/campus/campus_reimport.gd",
    "scripts/campus/gate_pixel_art_demo.gd",
    "scripts/campus/*_builder.gd",
    "scripts/campus/*_cli.gd",
    "scripts/campus/editor/*",
    "scripts/journal/album_sheet_cli.gd",
    "scripts/ui/title_backdrop_cli.gd",
    "data/campus_3d/*.tres",
    "data/campus/ground_v02_surfaces.json",
)
# Art and data that a later version replaced. The files stay in the repo, with their manifests and generators.
SUPERSEDED = (
    "assets/campus/buildings/uit_building_b_v02.png",
    "assets/campus/buildings/uit_building_toa_a_v01.png",
    "assets/campus/fence/*_v01.png",
    "assets/characters/char_paperdoll_v02/*",
    "assets/characters/char_paperdoll_v03/*",
    "assets/interiors/toa_b/toa_b_f1_ground_v01.png",
    "assets/minigames/basketball/athlete/*",
    "assets/minigames/basketball/athlete_chibi/*",
    "assets/minigames/basketball/side/*",
    "assets/minigames/basketball/versus/*",
    "data/minigames/basketball/athlete_chibi_frames.json",
    "data/minigames/basketball/athlete_frames.json",
    "data/minigames/basketball/side_court.json",
    "data/minigames/basketball/versus_art.json",
    "assets/npc/npc_*_v01.png",
    "assets/npc/npc_*_v01_frames.tres",
    "assets/ui/basketball/versus_touch_buttons_v01.png",
    "assets/ui/boot/ui_logo_uit_mark_v01.png",
    "assets/ui/boot/ui_logo_uit_pixel_v01.png",
    "assets/ui/emotes/ui_emote_icons_v01.png",
    "assets/ui/font/VT323-Regular.ttf",
    "assets/ui/icon/app_icon_uit_v01.png",
    "assets/ui/shirts/shirt_polo_uit_v01.png",
    "assets/ui/title/title_gate_a_v01.png",
    "assets/ui/wardrobe/icons/icon_bag_*",
    "assets/ui/wardrobe/icons/icon_bottom_*",
    "assets/ui/wardrobe/icons/icon_card_*",
    "assets/ui/wardrobe/icons/icon_hat_*",
    "assets/ui/wardrobe/icons/icon_held_*",
    "assets/ui/wardrobe/icons/icon_top_*",
    "assets/ui/wardrobe/icons_v02/icon_hair_*",
)
# The server plays no sound: the campus's music and ambience, which "Web Hosted" also leaves for its second pack (PD-121).
CAMPUS_AUDIO = ("assets/audio/campus/*", "data/audio/campus_audio.tres")
# The Phase 01 layout export (4.7 MB of JSON): read only by the campus builders and editor tools, so the packs leave
# it out (PERF-06); the game's map draws the baked CampusMapShapes. These are the files that may read it.
LAYOUT_JSON = "data/campus_3d/*.json"
LAYOUT_READERS = {
    "scripts/campus/CampusLayoutImporter.gd",
    "scripts/campus/campus_ground_v02_builder.gd",
    "scripts/campus/campus_ground_v02_cli.gd",
    "scripts/campus/campus_map_cli.gd",
    "scripts/campus/campus_pixel_builder.gd",
    "scripts/campus/campus_pixel_cli.gd",
    "scripts/campus/campus_placeholder.gd",
    "scripts/campus/campus_reimport.gd",
    "scripts/campus/campus_scene_builder.gd",
    "scripts/campus/gate_demo_builder.gd",
    "scripts/campus/gate_demo_cli.gd",
}
# Not shipped by any preset, or not game files.
SKIPPED = ("tests", "addons", "art_source", "references", ".godot")


def presets() -> dict[str, dict[str, str]]:
    """Preset name -> its keys (values without quotes)."""
    found: dict[str, dict[str, str]] = {}
    for block in re.split(r"^\[preset\.\d+\]$", (GAME / "export_presets.cfg").read_text(encoding="utf-8"), flags=re.M)[1:]:
        keys = dict(re.findall(r'^(\w+)="(.*)"$', block.split("\n[", 1)[0], re.M))
        found[keys["name"]] = keys
    return found


def excluded(preset: dict[str, str]) -> list[str]:
    return [entry.strip() for entry in preset.get("exclude_filter", "").split(",") if entry.strip()]


def game_files(suffixes: tuple[str, ...] = (".gd", ".tscn", ".tres")) -> list[Path]:
    return [p for p in GAME.rglob("*") if p.suffix in suffixes and p.relative_to(GAME).parts[0] not in SKIPPED]


def matches(name: str, filters: tuple[str, ...]) -> bool:
    """As the export matches a filter entry: `*` spans folders too, and case does not count."""
    return any(fnmatchcase(name.lower(), entry.lower()) for entry in filters)


def class_files(files: list[Path]) -> dict[str, str]:
    """class_name -> its script (relative path)."""
    classes = {}
    for p in files:
        match = re.search(r"^class_name\s+(\w+)", p.read_text(encoding="utf-8"), re.M) if p.suffix == ".gd" else None
        if match:
            classes[match.group(1)] = p.relative_to(GAME).as_posix()
    return classes


def uid_files(files: list[Path]) -> dict[str, str]:
    """uid -> the file it names (relative path): scripts and shaders, scenes and resources, imported assets."""
    uids = {}
    for p in GAME.rglob("*.uid"):
        if p.relative_to(GAME).parts[0] not in SKIPPED:
            uids[p.read_text(encoding="utf-8").strip()] = p.with_suffix("").relative_to(GAME).as_posix()
    for p in files:
        if p.suffix in (".tscn", ".tres"):
            match = re.search(r'uid="(uid://\w+)"', p.read_text(encoding="utf-8").split("\n", 1)[0])
            if match:
                uids[match.group(1)] = p.relative_to(GAME).as_posix()
    for p in game_files((".import",)):
        match = re.search(r'^uid="(uid://\w+)"', p.read_text(encoding="utf-8"), re.M)
        if match:
            uids[match.group(1)] = p.with_suffix("").relative_to(GAME).as_posix()
    return uids


def references(path: Path, classes: dict[str, str], uids: dict[str, str]) -> set[str]:
    """The game files (relative paths) `path` names: by class_name in code (comments left out), res:// path or uid."""
    text = path.read_text(encoding="utf-8")
    found = set()
    if path.suffix == ".gd":
        code = "\n".join(line.split("#", 1)[0] for line in text.splitlines())
        found |= {classes[name] for name in re.findall(r"\b([A-Z]\w+)\b", code) if name in classes}
    found |= set(re.findall(r'"res://([^"%]+)"', text))
    found |= {uids[uid] for uid in re.findall(r'"(uid://\w+)"', text) if uid in uids}
    return found


class ExportPresetTests(unittest.TestCase):
    def test_client_presets_leave_out_the_questions_and_the_server_scripts(self) -> None:
        found = presets()
        clients = [name for name in found if name != SERVER_PRESET]
        self.assertIn("Web Hosted", clients)
        self.assertIn("Android Hosted", clients)
        for name in clients:
            filters = excluded(found[name])
            for entry in (QUESTIONS, *SERVER_ONLY):
                self.assertIn(entry, filters, f"{name} leaves out {entry}")

    def test_presets_leave_out_the_layout_export(self) -> None:
        for name, preset in presets().items():
            if name == "Head Football Playtest":
                continue
            self.assertIn(LAYOUT_JSON, excluded(preset), f"{name} leaves out {LAYOUT_JSON}")
            self.assertNotIn(LAYOUT_JSON, preset.get("include_filter", ""), name)

    def test_only_builders_read_the_layout_export(self) -> None:
        readers = {
            p.relative_to(GAME).as_posix() for p in game_files()
            if re.search(r"CampusLayoutImporter|campus_3d/\w+\.json", p.read_text(encoding="utf-8"))
        }
        self.assertEqual(readers - LAYOUT_READERS, set(), "a shipped file reads the layout the packs leave out")
        self.assertTrue((GAME / "data/campus/campus_map_shapes.tres").is_file(), "the map's baked shapes exist")

    def test_the_server_preset_keeps_them(self) -> None:
        filters = excluded(presets()[SERVER_PRESET])
        for entry in (QUESTIONS, *SERVER_ONLY):
            self.assertNotIn(entry, filters)

    def test_the_filters_name_files_that_exist(self) -> None:
        questions = sorted(GAME.glob(QUESTIONS))
        self.assertTrue(questions, "the question files are where the filter says")
        self.assertTrue(all('"answer"' in q.read_text(encoding="utf-8") for q in questions if q.suffix == ".json"))
        for entry in SERVER_ONLY:
            self.assertTrue((GAME / entry).is_file(), entry)

    def test_no_shipped_file_needs_a_left_out_one(self) -> None:
        files = game_files()
        classes, uids = class_files(files), uid_files(files)
        left_out = set(SERVER_ONLY)
        for p in files:
            name = p.relative_to(GAME).as_posix()
            if name in left_out:
                continue
            needed = sorted(references(p, classes, uids) & left_out)
            self.assertEqual(needed, [], f"{name} ships in the client but needs {needed}")
        # project.godot names the server scene only for the dedicated_server feature, which no client preset has.
        for line in (GAME / "project.godot").read_text(encoding="utf-8").splitlines():
            for path in re.findall(r'"\*?res://([^"]+)"', line):
                if path in left_out:
                    self.assertTrue(line.startswith("run/main_scene.dedicated_server="), line)
        for name, preset in presets().items():
            if name != SERVER_PRESET:
                self.assertNotIn("dedicated_server", preset.get("custom_features", ""), name)
        self.assertEqual(PurePosixPath(SERVER_ONLY[0]).suffix, ".tscn")

    def test_every_preset_leaves_out_what_no_pack_uses(self) -> None:
        found = presets()
        for name, preset in found.items():
            filters = excluded(preset)
            for entry in (*BUILD_ONLY, *SUPERSEDED):
                self.assertIn(entry, filters, f"{name} leaves out {entry}")
        for entry in CAMPUS_AUDIO:
            self.assertIn(entry, excluded(found[SERVER_PRESET]))
            self.assertIn(entry, excluded(found["Web Hosted"]))
            self.assertNotIn(entry, excluded(found["Web Campus Audio"]))

    def test_no_shipped_file_names_what_no_pack_has(self) -> None:
        filters = (*BUILD_ONLY, *SUPERSEDED)
        everything = [p.relative_to(GAME).as_posix() for p in GAME.rglob("*")
                      if p.is_file() and p.suffix not in (".uid", ".import") and p.relative_to(GAME).parts[0] not in SKIPPED]
        left_out = {name for name in everything if matches(name, filters)}
        for entry in filters:
            self.assertTrue(any(matches(name, (entry,)) for name in left_out), f"{entry} matches no file")
        # Later versions, and what the campus scene itself runs, in the same folders.
        for name in ("scripts/campus/campus_pixel_map.gd", "scripts/campus/campus_placeholder.gd",
                     "assets/minigames/basketball/side_v02/athlete_v02_body.png", "assets/ui/wardrobe/icons/icon_title.png",
                     "data/minigames/basketball/side_court_v02.json", "data/minigames/basketball/athlete_v02_frames.json"):
            self.assertTrue((GAME / name).is_file(), name)
            self.assertNotIn(name, left_out)
        files = game_files()
        classes, uids = class_files(files), uid_files(files)
        left_out_folders = {f"{PurePosixPath(name).parent}/" for name in left_out if name.startswith("assets/")}
        left_out_folders -= {f"{PurePosixPath(name).parent}/" for name in everything if name not in left_out}
        # The art tables are JSON: they name their images too.
        for p in [*files, *game_files((".json",)), GAME / "project.godot"]:
            name = p.relative_to(GAME).as_posix()
            if name in left_out or matches(name, (LAYOUT_JSON,)):
                continue
            needed = references(p, classes, uids) & left_out
            text = p.read_text(encoding="utf-8")
            # Paths put together at runtime: "res://…/%s.png", or a folder that holds nothing else.
            for path in re.findall(r'"\*?res://([^"\n]+)"', text):
                pattern = re.sub(r"%\d*\w|\{\w*\}", "*", path)
                needed |= {entry for entry in left_out if "*" in pattern and fnmatchcase(entry, pattern)}
                needed |= {folder for folder in left_out_folders if path.rstrip("/") + "/" == folder}
            self.assertEqual(sorted(needed), [], f"{name} ships but names {sorted(needed)}")


if __name__ == "__main__":
    unittest.main()
