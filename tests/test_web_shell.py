"""Checks for the Web shell: rotation overlay, fullscreen, home screen, keyboard preset, sign-in, privacy and credits."""
from __future__ import annotations

import json
from pathlib import Path
import shutil
import struct
import subprocess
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

    def test_page_and_game_use_device_pixels(self) -> None:
        html = (ROOT / "game/web/shell.html").read_text(encoding="utf-8")
        project = (ROOT / "game/project.godot").read_text(encoding="utf-8")
        self.assertIn('window/stretch/scale_mode="integer"', project)
        self.assertIn("window.addEventListener('resize', checkStageSize)", html)
        self.assertIn("Math.max(1, Math.floor(fit))", html)
        self.assertIn("window.uitersFit(width, height, BASE_W, BASE_H)", html)
        self.assertIn("stage.style.width = view.width / ratio", html)
        self.assertIn("window.uitersFit(canvas.width, canvas.height, baseW, baseH)", html)

    def test_page_can_be_zoomed(self) -> None:
        # A11Y-07: the page allows pinch zoom; the game canvas keeps touch-action: none.
        html = (ROOT / "game/web/shell.html").read_text(encoding="utf-8")
        self.assertIn('content="width=device-width, initial-scale=1.0, viewport-fit=cover"', html)
        self.assertNotIn("user-scalable", html)
        self.assertNotIn("(640×360)", html)

    def test_browser_gestures_stay_off_the_game(self) -> None:
        # The page under the game does not scroll, bounce or pull to refresh, and a held finger is not a long press.
        html = (ROOT / "game/web/shell.html").read_text(encoding="utf-8")
        page, canvas = html.split("\n#canvas {")[0], html.split("\n#canvas {")[1].split("}")[0]
        self.assertIn("position: fixed", page)
        self.assertEqual(page.count("overscroll-behavior: none"), 2)
        for rule in ("-webkit-touch-callout: none", "user-select: none", "-webkit-tap-highlight-color: transparent"):
            self.assertIn(rule, canvas)

    def test_rotate_card_offers_a_way_out(self) -> None:
        # RESP-03: readable text, and a phone with its rotation locked is not stuck (window.uitersScreen shows one).
        html = (ROOT / "game/web/shell.html").read_text(encoding="utf-8")
        card = html.split('<div id="uiters-rotate"')[1].split("<script")[0]
        self.assertIn('<button id="uiters-rotate-fullscreen" type="button">Chơi toàn màn hình</button>', card)
        self.assertIn('id="uiters-rotate-locked"', card)
        style = html.split("\n#uiters-rotate {")[1].split("}")[0]
        self.assertNotIn("monospace", style)
        for name in ("uiters-rotate-fullscreen", "uiters-rotate-locked"):
            self.assertIn("display: none", html.split("\n#%s {" % name)[1].split("}")[0])

    @unittest.skipUnless(shutil.which("node"), "The page's script runs in Node.js")
    def test_screen_api(self) -> None:
        # Fullscreen with the landscape lock on the first touch, the screen kept on, iPhone and iPad, the gestures.
        result = subprocess.run(["node", str(ROOT / "tests/web_screen.mjs"), str(ROOT / "game/web/shell.html")],
                                capture_output=True, text=True, encoding="utf-8", timeout=20)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    @unittest.skipUnless(shutil.which("node"), "The page's script runs in Node.js")
    def test_canvas_start_and_failures(self) -> None:
        # The canvas in device pixels, a lost WebGL context, a crash, an engine that cannot start, the scissor answer.
        result = subprocess.run(["node", str(ROOT / "tests/web_page.mjs"), str(ROOT / "game/web/shell.html")],
                                capture_output=True, text=True, encoding="utf-8", timeout=20)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        # The page sizes the canvas, so the engine of the presets that use this page must not.
        presets = (ROOT / "game/export_presets.cfg").read_text(encoding="utf-8")
        for block in presets.split("\nname=")[1:]:
            if 'html/custom_html_shell="res://web/shell.html"' in block:
                self.assertIn("\nhtml/canvas_resize_policy=0\n", block)

    @unittest.skipUnless(shutil.which("node"), "The page's script runs in Node.js")
    def test_keyboard_api(self) -> None:
        # The height the phone's keyboard covers, kept by the page for MobilePlatform.virtual_keyboard_height_px.
        result = subprocess.run(["node", str(ROOT / "tests/web_keyboard.mjs"), str(ROOT / "game/web/shell.html")],
                                capture_output=True, text=True, encoding="utf-8", timeout=20)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        script = (ROOT / "game/scripts/ui/touch/mobile_platform.gd").read_text(encoding="utf-8")
        self.assertIn('"window.uitersKeyboard ? window.uitersKeyboard.height : 0"', script)

    def test_page_reports_the_display_cutouts(self) -> None:
        # The page is drawn under a notch (viewport-fit=cover) and tells the game where it is, since the engine
        # knows no cutout in a browser (MobilePlatform.safe_area_insets asks with this very expression).
        html = (ROOT / "game/web/shell.html").read_text(encoding="utf-8")
        self.assertIn("window.uitersSafeArea = (function () {", html)
        for side in ("top", "right", "bottom", "left"):
            self.assertIn(f"env(safe-area-inset-{side},0px)", html)
        platform = (ROOT / "game/scripts/ui/touch/mobile_platform.gd").read_text(encoding="utf-8")
        self.assertIn("window.uitersSafeArea ? window.uitersSafeArea() : ''", platform)

    def test_page_can_be_added_to_the_home_screen(self) -> None:
        html = (ROOT / "game/web/shell.html").read_text(encoding="utf-8")
        self.assertIn("<title>UITERS SIMULATOR</title>", html)
        for tag in ('<meta name="description" content="UITERS SIMULATOR', '<meta name="theme-color" content="#222034">',
                    '<meta name="mobile-web-app-capable" content="yes">',
                    '<meta name="apple-mobile-web-app-capable" content="yes">',
                    '<meta name="apple-mobile-web-app-title" content="UITERS">',
                    '<link rel="manifest" href="manifest.webmanifest">'):
            self.assertIn(tag, html)
        # The export adds the favicon and the apple-touch-icon (the project icon) where the page has $GODOT_HEAD_INCLUDE.
        presets = (ROOT / "game/export_presets.cfg").read_text(encoding="utf-8")
        self.assertEqual(presets.count("html/export_icon=true"), 2)
        self.assertIn("$GODOT_HEAD_INCLUDE", html)

        manifest = json.loads((ROOT / "game/web/manifest.webmanifest").read_text(encoding="utf-8"))
        self.assertEqual(manifest["name"], "UITERS SIMULATOR")
        self.assertEqual((manifest["display"], manifest["orientation"]), ("fullscreen", "landscape"))
        self.assertEqual((manifest["start_url"], manifest["scope"]), ("./", "./"))
        self.assertEqual(manifest["theme_color"], "#222034")
        build = (ROOT / "deploy/build.sh").read_text(encoding="utf-8")
        self.assertIn('cp game/web/manifest.webmanifest "$stage/web/manifest.webmanifest"', build)
        self.assertLess(build.index("manifest.webmanifest\""), build.index("== precompress"))
        shipped = {}
        for line in build.splitlines():
            if line.startswith("cp game/assets/ui/icon/"):
                source, target = line.split()[1:]
                shipped[target.strip('"').removeprefix("$stage/web/")] = ROOT / source
        self.assertEqual({icon["src"] for icon in manifest["icons"]}, set(shipped))
        for icon in manifest["icons"]:
            with self.subTest(icon=icon["src"]):
                header = shipped[icon["src"]].read_bytes()[:24]
                self.assertEqual(header[:8], b"\x89PNG\r\n\x1a\n")
                self.assertEqual("%dx%d" % struct.unpack(">II", header[16:24]), icon["sizes"])
                self.assertEqual(icon["type"], "image/png")
        # A launcher needs both sizes as they are, and one it may cut to its own shape.
        self.assertEqual(sorted((icon["sizes"], icon["purpose"]) for icon in manifest["icons"]),
                         [("192x192", "any"), ("512x512", "any"), ("512x512", "maskable")])
        # The page's files: deploy/build.sh copies them, so no pack carries them.
        self.assertEqual(presets.count(",assets/ui/icon/app_icon_uit_web_*\"\n"), presets.count("exclude_filter="))
        caddy = (ROOT / "deploy/Caddyfile").read_text(encoding="utf-8")
        self.assertIn('header @web_manifest Content-Type "application/manifest+json"', caddy)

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

