"""Static checks for native Android project settings and export preset configuration."""
from __future__ import annotations

from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[1]


def _read_android_preset_sections(text: str, index: int = 4) -> tuple[dict[str, str], dict[str, str]]:
    preset: dict[str, str] = {}
    options: dict[str, str] = {}
    section = ""
    for raw in text.splitlines():
        line = raw.strip()
        if not line or line.startswith(";"):
            continue
        if line.startswith("[") and line.endswith("]"):
            section = line[1:-1]
            continue
        if "=" not in line:
            continue
        key, value = line.split("=", 1)
        if section == f"preset.{index}":
            preset[key] = value
        elif section == f"preset.{index}.options":
            options[key] = value
    return preset, options


class AndroidExportTests(unittest.TestCase):
    def test_android_preset_configured_without_secrets(self) -> None:
        text = (ROOT / "game/export_presets.cfg").read_text(encoding="utf-8")
        preset, options = _read_android_preset_sections(text)
        self.assertEqual(preset.get("name"), '"Android"')
        self.assertEqual(preset.get("platform"), '"Android"')
        self.assertEqual(preset.get("script_export_mode"), "2")
        self.assertIn("addons/godot-sqlite/*", preset.get("exclude_filter", ""))
        self.assertIn("assets/ui/font/OFL.txt", preset.get("include_filter", ""))
        self.assertIn("assets/ui/font/BE_VIETNAM_PRO_OFL.txt", preset.get("include_filter", ""))
        # The layout export is for the campus builders only; the map reads the baked CampusMapShapes (PERF-06).
        self.assertNotIn("data/campus_3d/*.json", preset.get("include_filter", ""))
        self.assertIn("data/campus_3d/*.json", preset.get("exclude_filter", ""))
        self.assertIn("data/minigames/badminton/*.json", preset.get("include_filter", ""))

        self.assertEqual(options.get("permissions/internet"), "true")
        self.assertEqual(options.get("architectures/arm64-v8a"), "true")
        self.assertEqual(options.get("screen/immersive_mode"), "true")
        self.assertEqual(options.get("screen/background_color"), "Color(1, 1, 1, 1)")
        self.assertEqual(options.get("gradle_build/use_gradle_build"), "false")
        self.assertEqual(options.get("package/unique_name"), '"com.uiters.simulator"')

        for forbidden in (
            "keystore/debug",
            "keystore/debug_password",
            "keystore/release",
            "keystore/release_password",
        ):
            self.assertNotIn(forbidden, options)

    def test_hosted_preset_builds_the_sign_in_plugin_without_secrets(self) -> None:
        text = (ROOT / "game/export_presets.cfg").read_text(encoding="utf-8")
        preset, options = _read_android_preset_sections(text, 5)
        self.assertEqual(preset.get("name"), '"Android Hosted"')
        self.assertEqual(preset.get("platform"), '"Android"')
        self.assertEqual(preset.get("custom_features"), '"android_hosted"')
        self.assertIn("addons/godot-sqlite/*", preset.get("exclude_filter", ""))
        self.assertEqual(options.get("gradle_build/use_gradle_build"), "true")
        self.assertEqual(options.get("package/unique_name"), '"com.uiters.simulator"')
        self.assertEqual(options.get("permissions/internet"), "true")
        self.assertEqual(options.get("screen/background_color"), "Color(1, 1, 1, 1)")
        self.assertEqual(options.get("splash_screen/background_color"), "Color(1, 1, 1, 1)")
        self.assertEqual(options.get("splash_screen/disable_godot_boot_splash"), "true")
        # The saved session must not leave the phone in a backup.
        self.assertEqual(options.get("user_data_backup/allow"), "false")
        self.assertFalse([key for key in options if key.startswith("keystore/")])

    def test_plugin_library_versions_agree(self) -> None:
        coordinate = re.compile(r"""["']((?:androidx\.credentials|com\.google\.android)[\w.\-]*:[\w\-]+:[\w.\-]+)["']""")
        gradle = (ROOT / "android/uiters_signin/build.gradle").read_text(encoding="utf-8")
        addon = (ROOT / "game/addons/uiters_signin/plugin.gd").read_text(encoding="utf-8")
        self.assertEqual(len(coordinate.findall(gradle)), 3)
        self.assertEqual(sorted(coordinate.findall(gradle)), sorted(coordinate.findall(addon)))
        godot = (ROOT / "game/project.godot").read_text(encoding="utf-8")
        self.assertIn("res://addons/uiters_signin/plugin.cfg", godot)

    def test_project_godot_mobile_settings(self) -> None:
        godot = (ROOT / "game/project.godot").read_text(encoding="utf-8")
        self.assertIn("textures/vram_compression/import_etc2_astc=true", godot)
        self.assertIn("window/handheld/orientation=4", godot)
        self.assertIn("window/energy_saving/keep_screen_on.mobile=true", godot)
        self.assertIn('network/server_url="ws://127.0.0.1:9080"', godot)
        self.assertIn('network/server_url.android_hosted="wss://uiters.vinci-048.tech/ws"', godot)


if __name__ == "__main__":
    unittest.main()
