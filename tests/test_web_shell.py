"""Static checks for the Web shell: rotation overlay, virtual keyboard preset, sign-in and the privacy page."""
from __future__ import annotations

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

    def test_privacy_page_is_linked_and_shipped(self) -> None:
        html = (ROOT / "game/web/shell.html").read_text(encoding="utf-8")
        self.assertIn('href="privacy.html"', html)
        page = (ROOT / "game/web/privacy.html").read_text(encoding="utf-8")
        self.assertIn('id="xoa-tai-khoan"', page)
        self.assertIn("privacy.html", (ROOT / "deploy/build.sh").read_text(encoding="utf-8"))

    def test_google_sign_in_takes_any_account(self) -> None:
        html = (ROOT / "game/web/shell.html").read_text(encoding="utf-8")
        self.assertNotIn("hd:", html)

    def test_web_export_enables_virtual_keyboard(self) -> None:
        presets = (ROOT / "game/export_presets.cfg").read_text(encoding="utf-8")
        self.assertGreaterEqual(presets.count("html/experimental_virtual_keyboard=true"), 2)
        self.assertNotIn("html/experimental_virtual_keyboard=false", presets)


if __name__ == "__main__":
    unittest.main()

