"""Static checks for mobile-web portrait rotation overlay and virtual keyboard preset."""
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

    def test_web_export_enables_virtual_keyboard(self) -> None:
        presets = (ROOT / "game/export_presets.cfg").read_text(encoding="utf-8")
        self.assertGreaterEqual(presets.count("html/experimental_virtual_keyboard=true"), 2)
        self.assertNotIn("html/experimental_virtual_keyboard=false", presets)


if __name__ == "__main__":
    unittest.main()

