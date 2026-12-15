"""Static checks for the Web shell: rotation overlay, virtual keyboard preset, sign-in, the privacy and credits pages."""
from __future__ import annotations

import json
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]


class WebShellMobileTests(unittest.TestCase):
    def test_portrait_rotate_overlay_present(self) -> None:
        html = (ROOT / "game/web/shell.html").read_text(encoding="utf-8")
        self.assertIn('id="uiters-rotate"', html)
        self.assertIn("Xoay ngang điện thoại", html)
        self.assertIn("orientation: portrait", html)
        self.assertIn("touch-action: none", html)
        self.assertIn("fitButton", html)
        self.assertIn("box.style.overflow = 'hidden'", html)

    def test_page_and_game_fill_the_window(self) -> None:
        # PD-069: the game fills the window at the largest scale that fits and covers a window close to 16:9
        # (WindowFit); the page places the loading screen and Google's button by the same rule (window.uitersFit).
        html = (ROOT / "game/web/shell.html").read_text(encoding="utf-8")
        project = (ROOT / "game/project.godot").read_text(encoding="utf-8")
        self.assertIn('window/stretch/scale_mode="fractional"', project)
        self.assertNotIn("uitersPixelScale", html)
        self.assertNotIn("Math.floor(fit)", html)
        rule = (ROOT / "game/scripts/main/window_fit.gd").read_text(encoding="utf-8")
        self.assertIn("const STRETCH_TOLERANCE := 0.05", rule)
        self.assertIn("const STRETCH_TOLERANCE = 0.05;", html)
        self.assertIn("window.uitersFit(window.innerWidth, window.innerHeight, BASE_W, BASE_H)", html)
        self.assertIn("window.uitersFit(canvas.width, canvas.height, baseW, baseH)", html)

    def test_page_can_be_zoomed(self) -> None:
        # A11Y-07: the page allows pinch zoom; the game canvas keeps touch-action: none.
        html = (ROOT / "game/web/shell.html").read_text(encoding="utf-8")
        self.assertIn('content="width=device-width, initial-scale=1.0"', html)
        self.assertNotIn("user-scalable", html)
        self.assertNotIn("(640×360)", html)

    def test_privacy_page_is_linked_and_shipped(self) -> None:
        html = (ROOT / "game/web/shell.html").read_text(encoding="utf-8")
        self.assertIn('href="privacy.html"', html)
        page = (ROOT / "game/web/privacy.html").read_text(encoding="utf-8")
        self.assertIn('id="xoa-tai-khoan"', page)
        self.assertIn("privacy.html", (ROOT / "deploy/build.sh").read_text(encoding="utf-8"))

    def test_credits_page_is_linked_and_shipped(self) -> None:
        # Audit LEGAL-01: the Web build credits Godot, the fonts and the music it ships.
        html = (ROOT / "game/web/shell.html").read_text(encoding="utf-8")
        self.assertIn('href="credits.html"', html)
        self.assertIn('cp game/web/credits.html "$stage/web/credits.html"', (ROOT / "deploy/build.sh").read_text(encoding="utf-8"))
        self.assertIn('"https://uiters.vinci-048.tech/credits.html"',
                      (ROOT / "game/scripts/ui/credits_page.gd").read_text(encoding="utf-8"))
        page = (ROOT / "game/web/credits.html").read_text(encoding="utf-8")
        for name in ("Godot Engine contributors", "Juan Linietsky, Ariel Manzur", "Permission is hereby granted",
                     "Twemoji", "CC BY 4.0", "VT323", "Be Vietnam Pro", "SIL Open Font License 1.1"):
            self.assertIn(name, page)

    def test_credits_page_names_songs_not_in_the_public_domain(self) -> None:
        # A song under CC BY or used with permission needs its credit beside the game, not only in the piano's list.
        page = (ROOT / "game/web/credits.html").read_text(encoding="utf-8")
        songs = json.loads((ROOT / "game/art_source/piano_midi/songs.json").read_text(encoding="utf-8"))["songs"]
        free = {"Public Domain", "CC0 1.0", "Own transcription", "Own work"}
        for song in songs:
            if song["license"] not in free:
                with self.subTest(song=song["title"]):
                    self.assertIn(song["title"], page)

    def test_google_sign_in_takes_any_account(self) -> None:
        html = (ROOT / "game/web/shell.html").read_text(encoding="utf-8")
        self.assertNotIn("hd:", html)

    def test_web_export_enables_virtual_keyboard(self) -> None:
        presets = (ROOT / "game/export_presets.cfg").read_text(encoding="utf-8")
        self.assertGreaterEqual(presets.count("html/experimental_virtual_keyboard=true"), 2)
        self.assertNotIn("html/experimental_virtual_keyboard=false", presets)


if __name__ == "__main__":
    unittest.main()

