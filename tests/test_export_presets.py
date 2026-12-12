"""The client export presets leave out what only the server may read (SEC-M5): the classroom questions with their answers
and the server's own scripts. A file left out must not be needed by one that ships, or the client would fail to load it."""
from __future__ import annotations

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
    "scripts/net/server_pool_matches.gd",
)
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


def game_files() -> list[Path]:
    return [p for p in GAME.rglob("*") if p.suffix in (".gd", ".tscn", ".tres") and p.relative_to(GAME).parts[0] not in SKIPPED]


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
        classes = {}
        for p in files:
            match = re.search(r"^class_name\s+(\w+)", p.read_text(encoding="utf-8"), re.M) if p.suffix == ".gd" else None
            if match:
                classes[match.group(1)] = p.relative_to(GAME).as_posix()
        uids = {}
        for p in GAME.rglob("*.uid"):
            if p.relative_to(GAME).parts[0] not in SKIPPED:
                uids[p.read_text(encoding="utf-8").strip()] = p.with_suffix("").relative_to(GAME).as_posix()
        for p in files:
            if p.suffix != ".gd":
                match = re.search(r'uid="(uid://\w+)"', p.read_text(encoding="utf-8").split("\n", 1)[0])
                if match:
                    uids[match.group(1)] = p.relative_to(GAME).as_posix()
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


if __name__ == "__main__":
    unittest.main()
